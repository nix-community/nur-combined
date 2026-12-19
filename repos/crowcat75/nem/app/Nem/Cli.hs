{-# LANGUAGE OverloadedStrings #-}

module Nem.Cli (monitorCli) where

import Control.Applicative ((<|>))
import Control.Concurrent (threadDelay)
import Control.Concurrent.Async (link, wait, withAsync)
import Control.Concurrent.MVar
import Control.Exception (AsyncException (UserInterrupt), catch, finally, throwIO)
import Control.Monad (forM_, when)
import Data.ByteString qualified as BS
import Data.IORef (IORef, modifyIORef', newIORef, readIORef, writeIORef)
import Data.List (find)
import Data.Maybe (isJust, listToMaybe)
import Data.Text qualified as Text
import Data.Text.IO qualified as Text
import Data.Text.Encoding qualified as Text
import Data.Word (Word64)
import GHC.Clock (getMonotonicTimeNSec)
import Nem.Collect (collectLogs)
import Nem.Log (Entry (..), Level (Activity), cleanText)
import Nem.Process (awaitLogs, cancelEvaluation)
import Nem.Profile (GraphRow (..), Growth (..), derivationName, emptyProfile, finishProfile, graphGrowth, growthArrow, pollProfile, profileGraphRows, profileSamples)
import Nem.Progress (CallProgress, ProgressSnapshot (..), TraceState (..), activeCalls, evaluationStatus, finishProgress, progressSnapshot)
import Nem.View (formatDuration, frameLabel, graphBranch, outcomeText, printProgressSummary, progressIndicator)
import System.Directory (getCurrentDirectory)
import System.Environment (lookupEnv)
import System.Exit (ExitCode)
import System.FilePath (addTrailingPathSeparator)
import System.IO (hFlush, stderr)
import System.IO.Error (tryIOError)
import System.Posix.Signals (signalProcess)
import System.Process

data ProgressLine = ProgressLine
  { atLineStart :: !Bool
  , hasProgress :: !Bool
  , hasPreview :: !Bool
  }

monitorCli :: IORef CallProgress -> Maybe (IORef CallProgress) -> Maybe FilePath -> [String] -> StdStream -> IO ExitCode
monitorCli progressRef trace profilePath args out = do
  start <- getMonotonicTimeNSec
  line <- newMVar (ProgressLine True False False)
  sampled <- newIORef emptyProfile
  cwd <- either (const "") (Text.pack . addTrailingPathSeparator) <$> tryIOError getCurrentDirectory
  color <- maybe True null <$> lookupEnv "NO_COLOR"
  let clearProgress = withMVar line $ \state ->
        when (hasProgress state) (Text.hPutStr stderr "\r\ESC[2K" >> hFlush stderr)
      writeDiagnostics bytes =
        modifyMVarMasked_ line $ \state -> do
          when (hasProgress state) (Text.hPutStr stderr "\r\ESC[2K")
          BS.hPut stderr bytes
          hFlush stderr
          pure state { atLineStart = BS.last bytes == 10, hasProgress = False }
      nativeDiagnostics pipe = do
        bytes <- BS.hGetSome pipe (64 * 1024)
        when (not (BS.null bytes)) (writeDiagnostics bytes >> nativeDiagnostics pipe)
      diagnostics pipe = case trace of
        Nothing -> nativeDiagnostics pipe
        Just _ -> collectLogs trace pipe $ \entry ->
          when (level entry /= Activity) (writeDiagnostics (Text.encodeUtf8 (message entry <> "\n")))
      pulse previousBranch = do
        previous <- readIORef sampled
        seconds <- elapsedSince start
        calls <- progressSnapshot <$> readIORef progressRef
        current <- maybe (pure previous) (\path -> pollProfile path seconds previous) profilePath
        writeIORef sampled current
        let arrivals
              | profileSamples current == profileSamples previous = []
              | otherwise = filter ((== seconds) . rowFirstSeen) (profileGraphRows current)
            branch = case find (isJust . derivationName . rowFrame) arrivals of
              Just drv -> Just drv
              Nothing -> case find (isJust . rowCaller) arrivals of
                Just edge -> Just edge
                Nothing -> listToMaybe arrivals <|> previousBranch
            cells = if traceState calls == TraceDisabled then 18 else 12
            (caption, (before, active, after), counts) = progressIndicator cells seconds calls
            red = if traceState calls == TraceDisabled then "\ESC[31m" else "\ESC[38;2;240;84;76m"
            highlight = if color then red <> active <> "\ESC[0m" else active
            samples = case profilePath of
              Just _ -> " · " <> Text.pack (show (profileSamples current)) <> " samples"
              Nothing -> ""
        modifyMVarMasked_ line $ \state ->
          if atLineStart state
          then do
            Text.hPutStr stderr "\r\ESC[2K"
            let preview = if hasPreview state then [] else take 8 (profileGraphRows current)
            when (not (null preview)) $ do
              Text.hPutStrLn stderr ("Dependency Graph preview" <> samples)
              mapM_ (writeGraphRow cwd) preview
            let separator = if traceState calls == TraceDisabled then " " else " · "
                prefix = "[nem] " <> caption <> " [" <> before <> highlight <> after <> "]" <> counts <> separator <> formatDuration seconds
                room = if traceState calls == TraceDisabled then 34 else 79 - Text.length (cleanText prefix) - 3
                growing = maybe "" (showGrowingBranch color seconds room) branch
                activeText = " · active " <> Text.pack (show (activeCalls calls))
                details
                  | not (Text.null growing) = growing
                  | traceState calls == TraceUnavailable = " · call trace unavailable"
                  | traceState calls == TraceInvalid = " · invalid call trace"
                  | traceState calls == TraceCollecting && Text.null counts = " · awaiting call trace"
                  | traceState calls == TraceCollecting, Text.length activeText <= room + 3 = activeText
                  | otherwise = samples
            Text.hPutStr stderr (prefix <> details)
            hFlush stderr
            pure state { hasProgress = True, hasPreview = hasPreview state || not (null preview) }
          else pure state
        threadDelay 250000
        pulse branch
  let logArgs = if isJust trace then ["--log-format", "internal-json"] else []
  code <- flip finally clearProgress $
    withCreateProcess
      (proc "nix" ("eval" : logArgs <> args)) { std_out = out, std_err = CreatePipe } $
      \_ _ err child -> case err of
        Nothing -> ioError (userError "could not open a pipe for Nix diagnostics")
        Just pipe -> withAsync (diagnostics pipe) $ \logs ->
          withAsync (pulse Nothing) $ \bar ->
            withAsync (waitForProcess child) $ \waitChild -> do
              link logs
              link bar
              status <- wait waitChild `catch` \exception ->
                case exception of
                  UserInterrupt -> cancelEvaluation signalProcess child waitChild
                  other -> throwIO other
              awaitLogs status logs
              pure status
  forM_ profilePath $ \path -> do
    seconds <- elapsedSince start
    final <- readIORef sampled >>= finishProfile path seconds
    Text.hPutStrLn stderr $ "\nDependency Graph · " <> Text.pack (show (profileSamples final)) <> " stack samples"
    case profileGraphRows final of
      [] -> Text.hPutStrLn stderr "  No stack samples captured."
      rows -> mapM_ (writeGraphRow cwd) rows
  modifyIORef' progressRef (finishProgress (evaluationStatus code))
  calls <- progressSnapshot <$> readIORef progressRef
  when (traceState calls /= TraceDisabled) $ do
    Text.hPutStrLn stderr ("[nem] " <> outcomeText (processState calls))
    printProgressSummary calls
  pure code

elapsedSince :: Word64 -> IO Double
elapsedSince start = (/ 1e9) . fromIntegral . subtract start <$> getMonotonicTimeNSec

-- Leave the permanent tree in scrollback. The progress line animates a branch
-- from the current batch without moving the cursor over existing diagnostics.
showGrowingBranch :: Bool -> Double -> Int -> GraphRow -> Text.Text
showGrowingBranch color seconds room row =
  let stage = graphGrowth seconds row
      short frame = case derivationName frame of
        Just name -> cleanText name
        Nothing -> Text.takeWhileEnd (/= ':') (frameLabel "" frame)
      caller = maybe "" (\frame -> abbreviate 11 (short frame) <> " ") (rowCaller row)
      tag = if isJust (derivationName (rowFrame row)) then "[drv] " else ""
      budget = min 29 (room - 5) - Text.length caller - Text.length tag
      label = if stage `elem` [Reveal, Settled]
        then " " <> tag <> abbreviate budget (short (rowFrame row))
        else ""
      edge = growthArrow stage <> label
      ink = if color && stage /= Settled then (if stage == Arrow then "\ESC[31m" else "\ESC[2m") <> edge <> "\ESC[0m" else edge
  in if budget < 3 || stage == Waiting || seconds - rowFirstSeen row >= 2.25 then "" else " · " <> caller <> ink
 where
  abbreviate width label
    | Text.length label <= width = label
    | otherwise = Text.take (width - 1) label <> "…"

writeGraphRow :: Text.Text -> GraphRow -> IO ()
writeGraphRow cwd row =
  Text.hPutStrLn stderr $
    graphBranch row <> frameLabel cwd (rowFrame row) <> "  [" <> Text.pack (show (rowWeight row)) <> " samples]"
