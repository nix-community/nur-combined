{-# LANGUAGE OverloadedStrings #-}

module Nem.Resources (ProcSample (..), sampleProcess, procTicks, residentKiB, cpuPercent) where

import Data.ByteString.Char8 qualified as BS
import Data.List (find)
import Data.Word (Word64)
import GHC.Clock (getMonotonicTimeNSec)
import System.IO.Error (tryIOError)
import System.Posix.Types (ProcessID)

data ProcSample = ProcSample
  { sampleTime :: !Word64
  , sampleCpuTicks :: !Integer
  , sampleRssKiB :: !(Maybe Integer)
  } deriving (Eq, Show)

sampleProcess :: ProcessID -> IO (Maybe ProcSample)
sampleProcess pid = do
  stats <- readProc "stat"
  memory <- readProc "status"
  now <- getMonotonicTimeNSec
  pure $ ProcSample now <$> (stats >>= procTicks) <*> pure (memory >>= residentKiB)
 where
  readProc suffix =
    either (const Nothing) Just <$> tryIOError (BS.readFile ("/proc/" <> show pid <> "/" <> suffix))

procTicks :: BS.ByteString -> Maybe Integer
procTicks input =
  -- comm is enclosed in parentheses and may itself contain spaces and ')'.
  let (_, afterComm) = BS.breakEnd (== ')') input
  in case drop 11 (BS.words afterComm) of
      user : system : _ -> (+) <$> decimal user <*> decimal system
      _ -> Nothing

residentKiB :: BS.ByteString -> Maybe Integer
residentKiB = findField . BS.lines
 where
  findField lines' =
    case BS.words <$> find (BS.isPrefixOf "VmRSS:") lines' of
      Just [_, kib, "kB"] -> decimal kib
      _ -> Nothing

decimal :: BS.ByteString -> Maybe Integer
decimal bytes = case BS.readInteger bytes of
  Just (n, rest) | BS.null rest, n >= 0 -> Just n
  _ -> Nothing

cpuPercent :: Integer -> ProcSample -> ProcSample -> Maybe Double
cpuPercent hz previous current
  | hz > 0, sampleTime current > sampleTime previous, ticks >= 0 =
      let seconds = fromIntegral (sampleTime current - sampleTime previous) / 1e9
      in Just (100 * fromIntegral ticks / fromIntegral hz / seconds)
  | otherwise = Nothing
 where
  ticks = sampleCpuTicks current - sampleCpuTicks previous
