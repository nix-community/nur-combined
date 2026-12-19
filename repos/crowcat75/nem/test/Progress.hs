{-# LANGUAGE OverloadedStrings #-}

module Main (main) where

import Control.Monad (unless)
import Data.List qualified as List
import Data.Ratio ((%))
import Nem.EvaluationEvent
import Nem.Log
import Nem.Progress
import System.Exit (ExitCode (..))

main :: IO ()
main = do
  let start = newProgress TraceCollecting
      first = entered "same" start
      closed = exited "same" first
      recursive = entered "same" (entered "same" closed)
      partial = exited "same" recursive
      complete = exited "same" partial
      parsed = parseFunctionTrace "function-trace entered a path at a site.nix:1:2 at 1234"
  assert "initial ratio is unmeasured" (ratio start == Nothing)
  assert "discovery and start are the same event" (counts first == (1, 0, 1))
  assert "an exit advances the bar" (ratio first == Just 0 && ratio closed == Just 1)
  assert "100% can be reached while Nix is still running" (processState (progressSnapshot closed) == Running)
  assert "new calls make the ratio fall" (ratio recursive == Just (1 % 3))
  assert "repeated and recursive calls are independent" (counts partial == (3, 2, 1) && counts complete == (3, 3, 0))
  assert "sites containing the timestamp separator" (parsed == Just (Entered "a path at a site.nix:1:2"))
  assert "malformed timestamp" (parseFunctionTrace "function-trace exited site at 123x" == Nothing)
  assert "malformed event" (parseFunctionTrace "function-trace finished site at 123" == Nothing)
  case decodeEvaluationLog "@nix {\"action\":\"msg\",\"level\":3,\"msg\":\"function-trace entered undefined position at 42\"}" of
    FunctionTrace (Just (Entered "undefined position")) -> pure ()
    _ -> fail "Nix JSON call envelope"
  case decodeEvaluationLog "@nix {\"action\":\"msg\",\"level\":0,\"msg\":\"trace: function-trace exited site at 42\",\"raw_msg\":\"function-trace exited site at 42\"}" of
    Diagnostic (Just (Entry Message _)) -> pure ()
    _ -> fail "a Nix expression's trace message is a diagnostic"
  case decodeEvaluationLog "@nix {\"action\":\"msg\",\"msg\":\"function-trace exited" of
    FunctionTrace Nothing -> pure ()
    _ -> fail "malformed JSON call record"
  case decodeEvaluationLog "@nix {\"action\":\"result\",\"id\":1,\"type\":105,\"fields\":[1,2,0,0]}" of
    Diagnostic Nothing -> pure ()
    _ -> fail "store progress events do not affect call counts"

  let duplicateExit = exited "same" closed
      missingEntry = exited "site" start
      mismatch = exited "other" first
      invalid = recordCall 9 Nothing recursive
      withDroppedExit = finishProgress Succeeded first
      unavailable = newProgress TraceUnavailable
      repeated = List.foldl' (\state _ -> exited "same" (entered "same" state)) start [(1 :: Int)..200000]
  assert "duplicate or orphan exits invalidate the ratio" (all broken [duplicateExit, missingEntry])
  assert "a mismatched exit leaves the observed counts unchanged" (broken mismatch && counts mismatch == (1, 0, 1))
  assert "invalid streams freeze call counts but count later records"
    (let later = exited "same" (entered "another" invalid)
     in broken later && counts later == counts invalid
          && parsedEvents (progressSnapshot later) == parsedEvents (progressSnapshot invalid) + 2
          && parseErrors (progressSnapshot later) == 1)
  assert "an open call at successful EOF is an inconsistency without a fabricated exit"
    (broken withDroppedExit && counts withDroppedExit == (1, 0, 1))
  assert "an absent pair cannot be inferred" (counts (finishProgress Succeeded start) == (0, 0, 0))
  assert "failure and interrupt do not force completion"
    (all (\status -> let final = finishProgress status first
                     in counts final == (1, 0, 1) && processState (progressSnapshot final) == status)
      [Failed 1, Interrupted])
  assert "process outcomes stay independent of the ratio"
    (ratio (finishProgress (Failed 1) complete) == Just 1
      && evaluationStatus ExitSuccess == Succeeded
      && evaluationStatus (ExitFailure 130) == Interrupted
      && evaluationStatus (ExitFailure (-2)) == Interrupted)
  assert "unsupported source stays unmeasured" (ratio (entered "same" unavailable) == Nothing)
  assert "large event stream keeps exact totals"
    (counts repeated == (200000, 200000, 0) && parsedEvents (progressSnapshot repeated) == 400000
      && traceBytes (progressSnapshot repeated) == 4000000)
 where
  entered site = recordCall 10 (Just (Entered site))
  exited site = recordCall 10 (Just (Exited site))
  ratio = observedRatio . progressSnapshot
  counts state = let snap = progressSnapshot state in (discoveredCalls snap, exitedCalls snap, activeCalls snap)
  broken state = traceState (progressSnapshot state) == TraceInvalid && ratio state == Nothing
  assert name condition = unless condition (fail name)
