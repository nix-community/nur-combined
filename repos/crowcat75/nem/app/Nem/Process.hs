module Nem.Process (cancelEvaluation, awaitLogs) where

import Control.Concurrent.Async (Async, cancel, wait)
import Control.Monad (void, when)
import System.Exit (ExitCode (..))
import System.IO.Error (tryIOError)
import System.Posix.Signals (Signal, sigINT, sigKILL, sigTERM)
import System.Posix.Types (ProcessID)
import System.Process (ProcessHandle, getPid)
import System.Timeout (timeout)

-- Pure evaluator work can postpone Nix's interrupt checks. Give the target
-- time to exit before escalating, then reap it before restoring the terminal.
cancelEvaluation :: (Signal -> ProcessID -> IO ()) -> ProcessHandle -> Async ExitCode -> IO ExitCode
cancelEvaluation sendSignal child waiter = do
  signalChild sigINT
  interrupted <- timeout 2000000 (wait waiter)
  when (interrupted == Nothing) $ do
    signalChild sigTERM
    terminated <- timeout 1000000 (wait waiter)
    when (terminated == Nothing) (signalChild sigKILL >> void (wait waiter))
  pure (ExitFailure 130)
 where
  signalChild signal = getPid child >>= mapM_ (void . tryIOError . sendSignal signal)

-- A child of Nix may retain the diagnostics pipe even after the evaluator
-- exits. A cancelled run gets a short drain period before the reader stops.
awaitLogs :: ExitCode -> Async () -> IO ()
awaitLogs status reader
  | status == ExitFailure 130 || status == ExitFailure (-2) = do
      drained <- timeout 1000000 (wait reader)
      when (drained == Nothing) (cancel reader)
  | otherwise = wait reader
