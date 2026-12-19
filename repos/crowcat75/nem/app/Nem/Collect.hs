module Nem.Collect (collectLogs) where

import Control.Monad (forM_, unless)
import Data.ByteString.Char8 qualified as BS
import Data.IORef (IORef, modifyIORef')
import Nem.Log (Entry, LogRecord (..), decodeEvaluationLog, decodeLog)
import Nem.Progress (CallProgress, recordCall)
import System.IO (Handle, hIsEOF)

-- Keep the event stream on the reader thread. The UI reads strict snapshots at
-- its own cadence. Only diagnostics are forwarded to the existing log display.
collectLogs :: Maybe (IORef CallProgress) -> Handle -> (Entry -> IO ()) -> IO ()
collectLogs progress pipe diagnostic = loop
 where
  loop = do
    eof <- hIsEOF pipe
    unless eof $ do
      bytes <- BS.hGetLine pipe
      case progress of
        Nothing -> forM_ (decodeLog bytes) diagnostic
        Just ref -> case decodeEvaluationLog bytes of
          FunctionTrace call -> modifyIORef' ref (recordCall (BS.length bytes + 1) call)
          Diagnostic entry -> forM_ entry diagnostic
      loop
