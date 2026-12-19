{-# LANGUAGE OverloadedStrings #-}

module Nem.Run (runEvaluation, Mode (..)) where

import Brick.BChan (BChan, newBChan, writeBChan, writeBChanNonBlocking)
import Control.Concurrent (threadDelay)
import Control.Concurrent.Async (link, wait, withAsync)
import Control.Concurrent.STM (TVar, atomically, modifyTVar', newTVarIO, readTVarIO)
import Control.Exception (bracket, bracketOnError, finally, onException)
import Control.Monad (forM_, unless, void, when)
import Data.ByteString.Char8 qualified as BS
import Data.IORef (IORef, modifyIORef', newIORef, readIORef)
import Data.List (isPrefixOf)
import Data.Maybe (isJust, isNothing)
import Data.Sequence qualified as Seq
import Data.Text (Text)
import Data.Text qualified as Text
import Data.Text.IO qualified as Text
import Data.Time (ZonedTime, defaultTimeLocale, formatTime, getZonedTime)
import Data.Word (Word64)
import GHC.Clock (getMonotonicTimeNSec)
import Graphics.Vty qualified as Vty
import Graphics.Vty.Config (defaultConfig)
import Graphics.Vty.Platform.Unix (mkVtyWithSettings)
import Graphics.Vty.Platform.Unix.Settings (UnixSettings (settingOutputFd), defaultSettings)
import Nem.Cli (monitorCli)
import Nem.Collect (collectLogs)
import Nem.Log (Entry (..), Level (..))
import Nem.Progress
  ( CallProgress, ProgressMode (..), TraceState (..), evaluationStatus
  , finishProgress, newProgress, progressSnapshot
  )
import Nem.Process (awaitLogs, cancelEvaluation)
import Nem.Profile (emptyProfile, pollProfile)
import Nem.Resources (ProcSample (sampleRssKiB), cpuPercent, sampleProcess)
import Nem.View
import System.Directory (doesFileExist, doesPathExist, getCurrentDirectory, getTemporaryDirectory, removeFile, removePathForcibly)
import System.Environment (lookupEnv)
import System.Exit (ExitCode (..))
import System.FilePath ((</>), addTrailingPathSeparator)
import System.IO
import System.IO.Error (tryIOError)
import System.Posix.IO (OpenFileFlags (..), OpenMode (WriteOnly), closeFd, defaultFileFlags, fdToHandle, openFd, stdError)
import System.Posix.Signals (signalProcessGroup)
import System.Posix.Temp (mkdtemp)
import System.Posix.Types (ProcessID)
import System.Posix.Unistd (SysVar (ClockTick), getSysVar)
import System.Process
import Text.Read (readMaybe)

data Mode = CLI | TUI | Plain deriving (Eq)

runEvaluation :: Mode -> ProgressMode -> Bool -> Maybe FilePath -> [String] -> IO ExitCode
runEvaluation mode progressMode showGraph export args = do
  forM_ export $ \destination -> do
    exists <- doesPathExist destination
    when exists (ioError $ userError ("profile destination already exists: " <> destination))
  monitored <- useTerminal mode args
  version <- if monitored && (mode == TUI || (showGraph && isNothing export) || progressMode == Dynamic)
    then nixVersion
    else pure Nothing
  case (monitored, export) of
    (False, Nothing) -> normalize <$> rawSystem "nix" ("eval" : args)
    _ -> withScratch $ \scratch -> do
      vty <- if monitored && mode == TUI then makeTerminal else pure Nothing
      let cli = monitored && mode == CLI
          sampling = isJust export || (showGraph && version >= Just (2, 30) && (cli || isJust vty))
          source = case progressMode of
            Indeterminate -> TraceDisabled
            Dynamic | version >= Just (2, 4) -> TraceCollecting
            Dynamic -> TraceUnavailable
          profilePath = if sampling then Just (scratch </> "nix.profile") else Nothing
          graphPath = if showGraph then profilePath else Nothing
          profileArgs = maybe [] (\path -> ["--eval-profiler", "flamegraph", "--eval-profile-file", path]) profilePath
          traceArgs = if source == TraceCollecting then ["--option", "trace-function-calls", "true"] else []
          jsonArgs = if version >= Just (2, 4) then ["--log-format", "internal-json"] else []
          childArgs = traceArgs <> profileArgs <> args
      progressRef <- newIORef (newProgress source)
      let trace = if source == TraceCollecting then Just progressRef else Nothing
      status <- case vty of
        Nothing | cli -> withTerminalOutput scratch (monitorCli progressRef trace graphPath childArgs)
        Nothing -> rawSystem "nix" ("eval" : profileArgs <> args)
        Just terminal -> runWithTerminal terminal scratch progressRef trace graphPath (jsonArgs <> childArgs) args
      forM_ ((,) <$> profilePath <*> export) (uncurry exportProfile)
      pure (normalize status)

withScratch :: (FilePath -> IO a) -> IO a
withScratch action = do
  base <- getTemporaryDirectory
  bracket (mkdtemp (base </> "nem.")) removePathForcibly action

useTerminal :: Mode -> [String] -> IO Bool
useTerminal Plain _ = pure False
useTerminal mode args = do
  input <- if mode == TUI then hIsTerminalDevice stdin else pure True
  output <- hIsTerminalDevice stderr
  term <- lookupEnv "TERM"
  pure $ input && output && maybe False (\name -> not (null name) && name /= "dumb") term
    && not (needsNativeTerminal args)

nixVersion :: IO (Maybe (Int, Int))
nixVersion = do
  result <- tryIOError $ readProcess "nix" ["--version"] ""
  pure $ case result of
    Right output
      | "nix" : "(Nix)" : version : _ <- words output
      , major : minor : _ <- Text.splitOn "." (Text.pack version) ->
          (,) <$> readMaybe (Text.unpack major) <*> readMaybe (Text.unpack minor)
    _ -> Nothing

needsNativeTerminal :: [String] -> Bool
needsNativeTerminal ("--" : _) = False
needsNativeTerminal ("--option" : "debugger-on-error" : "true" : _) = True
needsNativeTerminal ("-f" : "-" : _) = True
needsNativeTerminal ("--file" : "-" : _) = True
needsNativeTerminal (arg : rest) =
  arg `elem` ["--help", "-h", "--version", "--debugger", "--debugger-on-error", "--log-format",
              "--eval-profiler", "--eval-profile-file", "--file=-", "-f-"]
    || any (`isPrefixOf` arg) ["--log-format=", "--eval-profiler=", "--eval-profile-file="]
    || needsNativeTerminal rest
needsNativeTerminal [] = False

makeTerminal :: IO (Maybe Vty.Vty)
makeTerminal = do
  result <- tryIOError $ do
    settings <- defaultSettings
    mkVtyWithSettings defaultConfig (settings { settingOutputFd = stdError })
  case result of
    Right terminal -> pure (Just terminal)
    Left err -> do
      hPutStrLn stderr ("nem: terminal unavailable, running nix directly: " <> show err)
      pure Nothing

runWithTerminal :: Vty.Vty -> FilePath -> IORef CallProgress -> Maybe (IORef CallProgress) -> Maybe FilePath -> [String] -> [String] -> IO ExitCode
runWithTerminal terminal scratch progressRef trace profilePath childArgs visibleArgs = do
  started <- getZonedTime
  start <- getMonotonicTimeNSec
  stdoutIsTerminal <- hIsTerminalDevice stdout
  let stdoutPath = scratch </> "stdout"
      logPath = scratch </> "diagnostics"
      withOutput action
        | stdoutIsTerminal = withBinaryFile stdoutPath WriteMode (action . UseHandle)
        | otherwise = action Inherit
  (status, summary) <- bracket (pure terminal) Vty.shutdown $ \vty ->
    withOutput $ \out ->
      withBinaryFile logPath WriteMode $ \diagnostics ->
        withCreateProcess
          (proc "nix" ("eval" : childArgs))
            { std_out = out
            , std_err = CreatePipe
            , create_group = True
            }
          $ \_ _ err child ->
            case err of
              Just pipe -> observe vty started start progressRef trace profilePath visibleArgs diagnostics pipe child
              Nothing -> ioError (userError "could not open a pipe for Nix diagnostics")
  when stdoutIsTerminal $ do
    withBinaryFile stdoutPath ReadMode (\handle -> copyBytes handle stdout)
    hFlush stdout
  withBinaryFile logPath ReadMode (\handle -> copyBytes handle stderr)
  end <- getZonedTime
  duration <- secondsSince start
  Text.hPutStrLn stderr $ "[nem] " <> outcomeText (evaluationStatus status) <> " · " <> formatDuration duration
    <> " · sampled peak RSS " <> formatRss (peakRss summary) <> " · ended " <> stamp end
  printProgressSummary (callProgress summary)
  pure status

-- On a terminal, keep evaluator output separate from redraws. Redirected
-- stdout goes directly to its destination, including pipelines.
withTerminalOutput :: FilePath -> (StdStream -> IO a) -> IO a
withTerminalOutput scratch action = do
  stdoutIsTerminal <- hIsTerminalDevice stdout
  if not stdoutIsTerminal then action Inherit else do
    let output = scratch </> "stdout"
    result <- withBinaryFile output WriteMode (action . UseHandle)
    withBinaryFile output ReadMode (\handle -> copyBytes handle stdout)
    hFlush stdout
    pure result

observe :: Vty.Vty -> ZonedTime -> Word64 -> IORef CallProgress -> Maybe (IORef CallProgress) -> Maybe FilePath -> [String] -> Handle -> Handle -> ProcessHandle -> IO (ExitCode, Snapshot)
observe terminal started start progressRef trace profilePath visibleArgs diagnostics pipe child = do
  initial <- progressSnapshot <$> readIORef progressRef
  let starting = emptySnapshot { profile = emptyProfile <$ profilePath, callProgress = initial }
  current <- newTVarIO starting
  events <- newBChan 2
  pid <- getPid child
  cwd <- either (const "") (Text.pack . addTrailingPathSeparator) <$> tryIOError getCurrentDirectory
  withAsync (collectLogs trace pipe (readDiagnostic diagnostics current)) $ \readLogs ->
    withAsync (waitForProcess child) $ \waitChild ->
      withAsync (wait waitChild >>= \code -> awaitLogs code readLogs >> writeBChan events (Finished code)) $ \notify ->
        withAsync (sampleLoop start pid progressRef profilePath current events) $ \sampler -> do
          link notify
          link sampler
          result <- monitor terminal events current (Text.pack (unwords ("nix" : "eval" : visibleArgs))) (stamp started) cwd
          status <- case result of
            Completed code -> pure (normalize code)
            Cancelled -> do
              code <- cancelEvaluation signalProcessGroup child waitChild
              awaitLogs code readLogs
              pure code
          modifyIORef' progressRef (finishProgress (evaluationStatus status))
          calls <- progressSnapshot <$> readIORef progressRef
          final <- readTVarIO current
          pure (status, final { callProgress = calls })

readDiagnostic :: Handle -> TVar Snapshot -> Entry -> IO ()
readDiagnostic diagnostics current entry = do
  when (level entry /= Activity) (Text.hPutStrLn diagnostics (message entry))
  let bounded = entry { message = Text.take 4000 (message entry) }
  atomically $ modifyTVar' current $ \state ->
    let logs = recent state Seq.|> bounded
    in state
      { errors = errors state + fromEnum (level entry == Error)
      , warnings = warnings state + fromEnum (level entry == Warning)
      , recent = Seq.drop (max 0 (Seq.length logs - 100)) logs
      }

sampleLoop :: Word64 -> Maybe ProcessID -> IORef CallProgress -> Maybe FilePath -> TVar Snapshot -> BChan Update -> IO ()
sampleLoop start pid progressRef profilePath current events = do
  hz <- getSysVar ClockTick
  update hz Nothing emptyProfile
 where
  update hz previous prevProfile = do
    sampled <- maybe (pure Nothing) sampleProcess pid
    now <- secondsSince start
    calls <- progressSnapshot <$> readIORef progressRef
    sampledProfile <- maybe (pure prevProfile) (\path -> pollProfile path now prevProfile) profilePath
    let cpuUsage = previous >>= (\before -> sampled >>= cpuPercent hz before)
        resident = sampled >>= sampleRssKiB
    atomically $ modifyTVar' current $ \state -> state
      { elapsed = now
      , cpu = cpuUsage
      , rss = resident
      , peakRss = max resident (peakRss state)
      , profile = sampledProfile <$ profilePath
      , callProgress = calls
      }
    void (writeBChanNonBlocking events Refresh)
    threadDelay 250000
    update hz sampled sampledProfile

stamp :: ZonedTime -> Text
stamp = Text.pack . formatTime defaultTimeLocale "%F %T %Z"

secondsSince :: Word64 -> IO Double
secondsSince start = (/ 1e9) . fromIntegral . subtract start <$> getMonotonicTimeNSec

exportProfile :: FilePath -> FilePath -> IO ()
exportProfile source destination = do
  exists <- doesFileExist source
  if not exists
    then hPutStrLn stderr "nem: Nix did not produce a profile"
    else do
      result <- tryIOError $
        withBinaryFile source ReadMode $ \input ->
          bracketOnError createOutput discardOutput $ \output -> do
            copyBytes input output
            hClose output
      case result of
        Right () -> hPutStrLn stderr ("[nem] profile saved to " <> destination)
        Left err -> hPutStrLn stderr ("nem: could not export profile: " <> show err)
 where
  createOutput = do
    fd <- openFd destination WriteOnly defaultFileFlags { creat = Just 0o600, exclusive = True }
    fdToHandle fd `onException` (closeFd fd `finally` removeFile destination)

  discardOutput handle = hClose handle `finally` removeFile destination

copyBytes :: Handle -> Handle -> IO ()
copyBytes input output = do
  bytes <- BS.hGetSome input (64 * 1024)
  unless (BS.null bytes) (BS.hPut output bytes >> copyBytes input output)

normalize :: ExitCode -> ExitCode
normalize (ExitFailure signal) | signal < 0 = ExitFailure (128 - signal)
normalize code = code
