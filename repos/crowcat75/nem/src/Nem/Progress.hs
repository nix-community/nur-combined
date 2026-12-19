module Nem.Progress
  ( ProgressMode (..)
  , TraceState (..)
  , EvaluationStatus (..)
  , CallProgress
  , ProgressSnapshot (..)
  , newProgress
  , progressSnapshot
  , recordCall
  , finishProgress
  , observedRatio
  , activeCalls
  , evaluationStatus
  ) where

import Data.Ratio ((%))
import Data.Text (Text)
import Nem.EvaluationEvent (CallEvent (..))
import System.Exit (ExitCode (..))

data ProgressMode = Indeterminate | Dynamic deriving (Eq, Show)

data TraceState = TraceDisabled | TraceUnavailable | TraceCollecting | TraceInvalid
  deriving (Eq, Show)

data EvaluationStatus = Running | Succeeded | Failed !Int | Interrupted deriving (Eq, Show)

data ProgressSnapshot = ProgressSnapshot
  { traceState :: !TraceState
  , discoveredCalls :: !Int
  , exitedCalls :: !Int
  , parsedEvents :: !Int
  , traceBytes :: !Int
  , parseErrors :: !Int
  , sequenceErrors :: !Int
  , processState :: !EvaluationStatus
  } deriving (Eq, Show)

data CallProgress = CallProgress
  { progressSnapshot :: !ProgressSnapshot
  , openCalls :: ![Text]
  } deriving (Eq, Show)

newProgress :: TraceState -> CallProgress
newProgress source = CallProgress (ProgressSnapshot source 0 0 0 0 0 0 Running) []

activeCalls :: ProgressSnapshot -> Int
activeCalls snapshot = discoveredCalls snapshot - exitedCalls snapshot

observedRatio :: ProgressSnapshot -> Maybe Rational
observedRatio snapshot
  | traceState snapshot == TraceCollecting && discoveredCalls snapshot > 0 =
      Just (fromIntegral (exitedCalls snapshot) % fromIntegral (discoveredCalls snapshot))
  | otherwise = Nothing

evaluationStatus :: ExitCode -> EvaluationStatus
evaluationStatus ExitSuccess = Succeeded
evaluationStatus (ExitFailure code)
  | code == 130 || code == -2 = Interrupted
  | code < 0 = Failed (128 - code)
  | otherwise = Failed code

recordCall :: Int -> Maybe CallEvent -> CallProgress -> CallProgress
recordCall bytes event state@(CallProgress snapshot stack)
  | processState snapshot /= Running = state
  | traceState snapshot `elem` [TraceDisabled, TraceUnavailable] = state
  | otherwise =
      case event of
        Nothing -> invalidate counted { parseErrors = parseErrors counted + 1 }
        Just call
          | traceState counted == TraceInvalid -> CallProgress counted []
          | otherwise -> apply call
 where
  counted = snapshot
    { traceBytes = traceBytes snapshot + bytes
    , parsedEvents = parsedEvents snapshot + maybe 0 (const 1) event
    }

  apply (Entered site)
    | activeCalls counted >= 16384 = mismatch counted
    | otherwise =
        CallProgress counted { discoveredCalls = discoveredCalls counted + 1 } (site : stack)
  apply (Exited site) = case stack of
    current : rest | current == site ->
      CallProgress counted { exitedCalls = exitedCalls counted + 1 } rest
    _ -> mismatch counted

  mismatch progress = invalidate progress { sequenceErrors = sequenceErrors progress + 1 }

invalidate :: ProgressSnapshot -> CallProgress
invalidate snapshot = CallProgress snapshot { traceState = TraceInvalid } []

finishProgress :: EvaluationStatus -> CallProgress -> CallProgress
finishProgress status state@(CallProgress snapshot stack)
  | processState snapshot /= Running || status == Running = state
  | status == Succeeded && not (null stack) =
      invalidate finished { sequenceErrors = sequenceErrors finished + 1 }
  | otherwise = CallProgress finished []
 where
  finished = snapshot { processState = status }
