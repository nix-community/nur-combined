{-# LANGUAGE OverloadedStrings #-}

module Main (main) where

import Control.Monad (unless)
import Nem.Log (Entry (..), Level (..), decodeLog)
import Nem.Profile (GraphRow (..), Growth (..), appendProfile, derivationName, emptyProfile, foldedStack, graphGrowth, growthArrow, profileGraphRows, profileSamples)
import Nem.Resources (ProcSample (..), cpuPercent, procTicks, residentKiB)
import System.Exit (die)

main :: IO ()
main = do
  check "error with ANSI SGR" $
    decodeLog "@nix {\"action\":\"msg\",\"level\":0,\"msg\":\"\\u001b[31merror:\\u001b[0m failure\"}"
      == Just (Entry Error "error: failure")
  check "older raw message fallback" $
    decodeLog "@nix {\"action\":\"msg\",\"level\":1,\"raw_msg\":\"warning: old\"}"
      == Just (Entry Warning "warning: old")
  check "activity start" $
    decodeLog "@nix {\"action\":\"start\",\"text\":\"copying input\"}"
      == Just (Entry Activity "copying input")
  check "numeric progress is not a log line" $
    decodeLog "@nix {\"action\":\"result\",\"fields\":[20,90,0,0]}" == Nothing
  check "plain diagnostic" $ decodeLog "trace: example" == Just (Entry Message "trace: example")
  check "builtins.trace uses level zero in Nix" $
    decodeLog "@nix {\"action\":\"msg\",\"level\":0,\"msg\":\"trace: example\"}" == Just (Entry Message "trace: example")
  check "folded frame with spaces" $
    foldedStack "/tmp/outer.nix:1:1:outer;/tmp/one two.nix:4:2:primop concat 37"
      == Just (["/tmp/outer.nix:1:1:outer", "/tmp/one two.nix:4:2:primop concat"], 37)
  check "incomplete and invalid profile lines" $
    all ((== Nothing) . foldedStack) ["line without a weight", "; 4", "frame 0", "a;;b 3"]
  let incomplete = appendProfile 1 "entry;outer;" emptyProfile
      complete = appendProfile 2 "leaf 5\nentry;outer;entry;outer 3\nentry;right;leaf 2\nsingle 1\n" incomplete
  check "incomplete samples wait for a complete line" $ null (profileGraphRows incomplete)
  check "tree retains each edge and folds shared and recursive references" $
    profileSamples complete == 11
      && profileGraphRows complete ==
        [ GraphRow Nothing "entry" 10 [] False False 2
        , GraphRow (Just "entry") "outer" 8 [] False False 2
        , GraphRow (Just "outer") "entry" 3 [True] False True 2
        , GraphRow (Just "outer") "leaf" 5 [True] True False 2
        , GraphRow (Just "entry") "right" 2 [] True False 2
        , GraphRow (Just "right") "leaf" 2 [False] True True 2
        , GraphRow Nothing "single" 1 [] True False 2
        ]
  let grown = appendProfile 5 "entry;outer;new 4\n" complete
      rows = profileGraphRows grown
      entry = filter ((== Nothing) . rowCaller) rows
      newNodes = filter ((== "new") . rowFrame) rows
  check "older links stay settled after a new sample batch" $
    map (graphGrowth 5.1) entry == [Settled, Settled]
  check "a new edge sprouts in stages from its parent" $
    [ map (graphGrowth tick) newNodes | tick <- [5, 5.4, 5.65, 5.9, 6.15, 6.6] ]
      == map (: []) [Waiting, Bud, Stem, Arrow, Reveal, Settled]
      && map growthArrow [Bud, Stem, Arrow] == ["+. ", "+- ", "+->"]
  check "Nix profiler frames identify evaluated derivations" $
    derivationName "«nix-internal»/derivation-internal.nix:37:12:primop derivationStrict:sample-app"
      == Just "sample-app"
      && derivationName "example.nix:7:2:myDerivation" == Nothing
  check "proc stat with nested close paren" $
    procTicks "500 (nix eval) (x)) R 1 2 3 4 5 6 7 8 9 10 23 17 0" == Just 40
  check "proc RSS" $ residentKiB "Name:\tnix\nVmRSS:\t 23004 kB\n" == Just 23004
  check "missing proc RSS is unknown" $ residentKiB "Name:\tnix\n" == Nothing
  check "CPU percentage uses one logical CPU" $
    cpuPercent 100 (ProcSample 0 7 Nothing) (ProcSample 500000000 57 Nothing) == Just 100

check :: String -> Bool -> IO ()
check name result = unless result (die ("FAILED: " <> name))
