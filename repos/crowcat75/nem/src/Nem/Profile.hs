{-# LANGUAGE OverloadedStrings #-}

module Nem.Profile
  ( GraphRow (..)
  , Growth (..)
  , graphGrowth
  , growthArrow
  , derivationName
  , Profile
  , emptyProfile
  , pollProfile
  , finishProfile
  , appendProfile
  , profileGraphRows
  , profileSamples
  , foldedStack
  ) where

import Data.ByteString qualified as BS
import Data.List qualified as List
import Data.Map.Strict (Map)
import Data.Map.Strict qualified as Map
import Data.Set qualified as Set
import Data.Text (Text)
import Data.Text qualified as Text
import Data.Text.Encoding (decodeUtf8With)
import Data.Text.Encoding.Error (lenientDecode)
import Data.Text.Read (decimal)
import System.IO (IOMode (ReadMode), SeekMode (AbsoluteSeek), hSeek, withBinaryFile)
import System.IO.Error (tryIOError)

-- Each dependency row has one caller. A reference preserves that edge when
-- the same frame has already been expanded elsewhere in the forest.
data GraphRow = GraphRow
  { rowCaller :: !(Maybe Text)
  , rowFrame :: !Text
  , rowWeight :: !Integer
  , rowIndent :: ![Bool]
  , rowLastSibling :: !Bool
  , rowReference :: !Bool
  , rowFirstSeen :: !Double
  } deriving (Eq, Show)

data Growth = Waiting | Bud | Stem | Arrow | Reveal | Settled
  deriving (Eq, Show)

graphGrowth :: Double -> GraphRow -> Growth
graphGrowth elapsed row
  | age < 0 = Waiting
  | age < 0.24 = Bud
  | age < 0.48 = Stem
  | age < 0.72 = Arrow
  | age < 1.12 = Reveal
  | otherwise = Settled
 where
  -- Animate a newly sampled path outward without delaying deep stacks indefinitely.
  depth = maybe 0 (const (1 + length (rowIndent row))) (rowCaller row)
  age = elapsed - rowFirstSeen row - 0.18 * fromIntegral (min 4 depth)

growthArrow :: Growth -> Text
growthArrow Waiting = "   "
growthArrow Bud = "+. "
growthArrow Stem = "+- "
growthArrow Arrow = "+->"
growthArrow Reveal = "+->"
growthArrow Settled = "-->"

-- Nix's folded frames can include the derivation name after the primop.
derivationName :: Text -> Maybe Text
derivationName frame =
  let (_, operation) = Text.breakOn ":primop derivationStrict" frame
  in case Text.stripPrefix ":primop derivationStrict" operation of
    Just "" -> Just "derivationStrict"
    Just suffix | Just name <- Text.stripPrefix ":" suffix, not (Text.null name) -> Just name
    _ -> Nothing

data Observation = Observation !Integer !Double

record :: Integer -> Double -> Text -> Map Text Observation -> Map Text Observation
record count seconds key = Map.insertWith add key (Observation count seconds)
 where
  add (Observation new _) (Observation previous first) = Observation (new + previous) first

data Profile = Profile
  { offset :: !Integer
  , partial :: !BS.ByteString
  , roots :: !(Map Text Observation)
  , edges :: !(Map Text (Map Text Observation))
  , profileSamples :: !Integer
  }

emptyProfile :: Profile
emptyProfile = Profile 0 BS.empty Map.empty Map.empty 0

-- The Nix profiler appends complete folded stacks in batches. Retain only
-- the last incomplete line, and bound the amount read at each refresh.
pollProfile :: FilePath -> Double -> Profile -> IO Profile
pollProfile path seconds profile = do
  chunk <- tryIOError $ withBinaryFile path ReadMode $ \handle -> do
    hSeek handle AbsoluteSeek (offset profile)
    BS.hGetSome handle (256 * 1024)
  pure $ case chunk of
    Left _ -> profile
    Right bytes -> appendProfile seconds bytes profile

-- After the evaluator exits, drain any bytes after the last live refresh.
finishProfile :: FilePath -> Double -> Profile -> IO Profile
finishProfile path seconds profile = do
  next <- pollProfile path seconds profile
  if offset next == offset profile then pure next else finishProfile path seconds next

appendProfile :: Double -> BS.ByteString -> Profile -> Profile
appendProfile seconds bytes profile
  | BS.null bytes = profile
  | otherwise =
      let (complete, remainder) = BS.breakEnd (== 10) (partial profile <> bytes)
          updated = profile { offset = offset profile + fromIntegral (BS.length bytes), partial = remainder }
      in List.foldl' (addSample seconds) updated (BS.split 10 complete)

addSample :: Double -> Profile -> BS.ByteString -> Profile
addSample seconds profile line = case foldedStack (decodeUtf8With lenientDecode line) of
  Just (frames@(root : _), count) ->
    -- A recursive stack can contain the same edge many times.
    let observed = Set.fromList (zip frames (drop 1 frames))
        addEdge acc (caller, callee) =
          Map.alter (Just . record count seconds callee . maybe Map.empty id) caller acc
    in profile
      { roots = record count seconds root (roots profile)
      , edges = Set.foldl' addEdge (edges profile) observed
      , profileSamples = profileSamples profile + count
      }
  _ -> profile

foldedStack :: Text -> Maybe ([Text], Integer)
foldedStack line = do
  let (stack, weight) = Text.breakOnEnd " " (Text.stripEnd line)
      frames = Text.splitOn ";" (Text.stripEnd stack)
  case decimal weight of
    Right (count, rest) | count > 0, Text.null rest, all (not . Text.null) frames ->
      Just (frames, count)
    _ -> Nothing

profileGraphRows :: Profile -> [GraphRow]
profileGraphRows profile = walk Set.empty (siblings Nothing [] (roots profile))
 where
  walk _ [] = []
  walk seen (row : pending)
    | Set.member frame seen = row { rowReference = True } : walk seen pending
    | otherwise = row : walk (Set.insert frame seen) (children <> pending)
   where
    frame = rowFrame row
    indent = case rowCaller row of
      Nothing -> []
      Just _ -> not (rowLastSibling row) : rowIndent row
    children = siblings (Just frame) indent (Map.findWithDefault Map.empty frame (edges profile))

  -- Keep sibling order stable as sample weights change.
  siblings parent indent weights =
    let nodes = Map.toAscList weights
        lastFlags = map (const False) (drop 1 nodes) <> [True]
    in zipWith
         (\(frame, Observation weight first) lastSibling -> GraphRow parent frame weight indent lastSibling False first)
         nodes lastFlags
