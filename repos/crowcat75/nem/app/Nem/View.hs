{-# LANGUAGE OverloadedStrings #-}

module Nem.View
  ( Snapshot (..)
  , Update (..)
  , Outcome (..)
  , emptySnapshot
  , monitor
  , formatDuration
  , formatRss
  , frameLabel
  , graphBranch
  , progressIndicator
  , progressDetails
  , printProgressSummary
  , outcomeText
  ) where

import Brick
import Brick.BChan (BChan)
import Brick.Widgets.Border (hBorder)
import Brick.Widgets.List qualified as List
import Control.Applicative ((<|>))
import Control.Concurrent.STM (TVar, readTVarIO)
import Control.Monad (when)
import Control.Monad.IO.Class (liftIO)
import Data.Foldable (toList)
import Data.Maybe (fromMaybe, isJust)
import Data.Sequence (Seq)
import Data.Sequence qualified as Seq
import Data.Text (Text)
import Data.Text qualified as Text
import Data.Text.IO qualified as Text
import Graphics.Vty qualified as Vty
import Nem.Log (Entry (..), Level (..), cleanText)
import Nem.Profile (GraphRow (..), Growth (..), Profile, derivationName, graphGrowth, growthArrow, profileGraphRows, profileSamples)
import Nem.Progress
  ( EvaluationStatus (..), ProgressSnapshot (..), TraceState (..)
  , activeCalls, newProgress, observedRatio, progressSnapshot
  )
import System.Exit (ExitCode)
import System.IO (stderr)
import Text.Printf (printf)

data Snapshot = Snapshot
  { elapsed :: !Double
  , cpu :: !(Maybe Double)
  , rss :: !(Maybe Integer)
  , peakRss :: !(Maybe Integer)
  , errors :: !Int
  , warnings :: !Int
  , recent :: !(Seq Entry)
  , profile :: !(Maybe Profile)
  , callProgress :: !ProgressSnapshot
  }

emptySnapshot :: Snapshot
emptySnapshot = Snapshot 0 Nothing Nothing Nothing 0 0 Seq.empty Nothing (progressSnapshot (newProgress TraceDisabled))

data Update = Refresh | Finished !ExitCode

data Outcome = Completed !ExitCode | Cancelled

data Name = Dependencies deriving (Eq, Ord, Show)

data Screen = Screen
  { snapshot :: !Snapshot
  , outcome :: !Outcome
  , dependencyList :: !(List.GenericList Name Seq GraphRow)
  , followGrowth :: !Bool
  }

monitor :: Vty.Vty -> BChan Update -> TVar Snapshot -> Text -> Text -> Text -> IO Outcome
monitor vty events current target started cwd = do
  initial <- readTVarIO current
  let initialList = List.list Dependencies (graphItems initial) 1
  (result, _) <- customMainWithVty vty (pure vty) (Just events) app (Screen initial Cancelled initialList True)
  pure (outcome result)
 where
  app :: App Screen Update Name
  app = App
    { appDraw = pure . renderMonitor target started cwd
    , appChooseCursor = neverShowCursor
    , appHandleEvent = handleEvent
    , appStartEvent = pure ()
    , appAttrMap = const palette
    }

  handleEvent event = case event of
    AppEvent Refresh -> do
      latest <- liftIO (readTVarIO current)
      modify (refresh latest)
    AppEvent (Finished code) -> do
      modify $ \screen -> screen { outcome = Completed code }
      halt
    VtyEvent (Vty.EvKey (Vty.KChar 'c') [Vty.MCtrl]) -> halt
    VtyEvent (Vty.EvKey (Vty.KChar 'f') []) ->
      modify $ \screen -> screen { followGrowth = True }
    VtyEvent key@(Vty.EvKey direction [])
      | direction `elem` [Vty.KUp, Vty.KDown, Vty.KHome, Vty.KEnd, Vty.KPageUp, Vty.KPageDown] -> do
          nodes <- gets dependencyList
          updated <- nestEventM' nodes (List.handleListEvent key)
          modify $ \screen -> screen { dependencyList = updated, followGrowth = False }
    _ -> pure ()

graphItems :: Snapshot -> Seq GraphRow
graphItems = maybe Seq.empty (Seq.fromList . profileGraphRows) . profile

refresh :: Snapshot -> Screen -> Screen
refresh latest screen =
  let previous = dependencyList screen
      updated
        | fmap profileSamples (profile latest) == fmap profileSamples (profile (snapshot screen)) = previous
        | otherwise =
            let items = graphItems latest
                selected = List.listSelectedElement previous >>= \(_, row) ->
                  Seq.findIndexL (\item -> rowCaller item == rowCaller row && rowFrame item == rowFrame row) items
                isNew row = rowFirstSeen row > elapsed (snapshot screen)
                newest
                  | followGrowth screen =
                      Seq.findIndexL (\row -> isNew row && isJust (derivationName (rowFrame row))) items
                        <|> Seq.findIndexL isNew items
                  | otherwise = Nothing
            in List.listReplace items (Just (fromMaybe 0 (newest <|> selected))) previous
  in screen { snapshot = latest, dependencyList = updated }

renderMonitor :: Text -> Text -> Text -> Screen -> Widget Name
renderMonitor target started cwd screen = Widget Greedy Greedy $ do
  context <- getContext
  let height = availHeight context
      width = availWidth context
      state = snapshot screen
      nodes = dependencyList screen
      calls = callProgress state
      details = [txt (" " <> progressDetails calls) | traceState calls /= TraceDisabled]
      extraRows = length details
      graphHeight = case profile state of
        Nothing -> 0
        Just _ -> min (max 0 (height - 11 - extraRows)) (max 2 (Seq.length (List.listElements nodes) + 2))
      graph = case profile state of
        Just sampled | graphHeight > 0 -> [vLimit graphHeight (renderGraph cwd width graphHeight (elapsed state) sampled nodes)]
        _ -> []
      visibleLogs = max 0 (height - 9 - graphHeight - extraRows)
      logs = takeLast visibleLogs $ concatMap linesOf (toList (recent state))
      keys = if Seq.null (List.listElements nodes)
        then " Ctrl+C Cancel"
        else " ↑/↓ Select   PgUp/PgDn Page   Home/End Jump   f Follow   Ctrl+C Cancel"
  render $ vBox $
    [ withAttr (attrName "title") $ txt " NEM  |  Nix evaluation"
    , txt $ " " <> Text.take 400 (Text.unwords (Text.words (cleanText target)))
    , txt $ " Started " <> started <> "    Elapsed " <> formatDuration (elapsed state)
    , txt $ " CPU " <> maybe "—" (Text.pack . printf "%.0f%%") (cpu state)
        <> "    RSS " <> formatRss (rss state) <> "    Sampled peak " <> formatRss (peakRss state)
    , progressBar width (elapsed state) calls
    ] <> details <>
    [ txt $ " Errors " <> number (errors state) <> "    Warnings " <> number (warnings state)
    , withAttr (attrName "muted") hBorder
    ] <> graph <> [txt " Diagnostics"] <> logs <> [txt keys]
 where
  linesOf (Entry severity detail) =
    map (withAttr (entryAttr severity) . txt . ("  " <>)) (Text.lines detail)
  takeLast n values = drop (max 0 (length values - n)) values

progressBar :: Int -> Double -> ProgressSnapshot -> Widget Name
progressBar width seconds calls =
  let cells
        | traceState calls == TraceDisabled = min 32 (max 1 (width - 17))
        | otherwise = min 28 (max 1 (width - 51))
      (caption, (before, active, after), counts) = progressIndicator cells seconds calls
      track = withAttr (attrName "muted") . txt
  in hBox
    [ txt (" " <> caption <> " [")
    , track before
    , withAttr (attrName "accent") (txt active)
    , track after
    , txt ("]" <> counts)
    ]

progressIndicator :: Int -> Double -> ProgressSnapshot -> (Text, (Text, Text, Text), Text)
progressIndicator cells seconds calls =
  case observedRatio calls of
    Just ratio ->
      let filled = floor (ratio * fromIntegral cells)
      in ("Call Exit Ratio", ("", Text.replicate filled "█", Text.replicate (cells - filled) "░"), ratioText calls ratio)
    Nothing -> ("Evaluating", progressSegments cells seconds, "")

ratioText :: ProgressSnapshot -> Rational -> Text
ratioText calls ratio =
  let hundredths = floor (ratio * 10000) :: Int
      (whole, fraction) = divMod hundredths 100
  in " " <> number (exitedCalls calls) <> "/" <> number (discoveredCalls calls)
    <> " " <> Text.pack (printf "%d.%02d%%" whole fraction)

progressDetails :: ProgressSnapshot -> Text
progressDetails calls = case traceState calls of
  TraceDisabled -> ""
  TraceUnavailable -> "Call Exit Ratio unavailable for this Nix"
  TraceCollecting
    | discoveredCalls calls == 0 -> if processState calls == Running
        then "Call Exit Ratio pending · no function trace observed"
        else "Call Exit Ratio unmeasured · no function trace observed"
    | otherwise -> "Active " <> number (activeCalls calls)
  TraceInvalid -> "Call Exit Ratio unavailable · trace parse errors " <> number (parseErrors calls)
    <> " · sequence errors " <> number (sequenceErrors calls)

printProgressSummary :: ProgressSnapshot -> IO ()
printProgressSummary calls = when (traceState calls /= TraceDisabled) $ do
  let (caption, counts) = case observedRatio calls of
        Just ratio -> ("Call Exit Ratio" <> ratioText calls ratio, progressDetails calls)
        Nothing -> (progressDetails calls, "Observed exits " <> number (exitedCalls calls) <> "/" <> number (discoveredCalls calls))
  Text.hPutStrLn stderr $ "[nem] " <> caption <> " · " <> counts
    <> " · " <> number (parsedEvents calls) <> " trace events"
    <> " · " <> number (traceBytes calls) <> " trace bytes"

outcomeText :: EvaluationStatus -> Text
outcomeText Running = "RUNNING"
outcomeText Succeeded = "SUCCESS (exit 0)"
outcomeText Interrupted = "CANCELLED (exit 130)"
outcomeText (Failed status) = "FAILED (exit " <> number status <> ")"

progressSegments :: Int -> Double -> (Text, Text, Text)
progressSegments cells seconds =
  let moving = max 1 (cells `div` 6)
      travel = max 1 (cells - moving)
      phase = floor (seconds * 4) `mod` (2 * travel)
      left = min (cells - moving) (min phase (2 * travel - phase))
  in (Text.replicate left "─", Text.replicate moving "█", Text.replicate (cells - moving - left) "─")

renderGraph :: Text -> Int -> Int -> Double -> Profile -> List.GenericList Name Seq GraphRow -> Widget Name
renderGraph cwd width height seconds sampled nodes = vBox $
  withAttr (attrName "accent") (txt $ " Dependency Graph · " <> number (profileSamples sampled) <> " stack samples")
    : if Seq.null (List.listElements nodes)
      then [txt "  Waiting for stack samples…"]
      else
        [vLimit (max 1 (height - 2)) (List.renderList (drawRow cwd width seconds) True nodes)]
        <> [txt (describeRow cwd width row) | height > 2, Just (_, row) <- [List.listSelectedElement nodes], graphGrowth seconds row `elem` [Reveal, Settled]]

drawRow :: Text -> Int -> Double -> Bool -> GraphRow -> Widget Name
drawRow cwd width seconds _ row =
  let stage = graphGrowth seconds row
      stem = clip (max 1 (width `div` 2)) (animatedBranch stage row)
      count = "  " <> number (rowWeight row) <> " samples "
      space = max 1 (width - Text.length stem - Text.length count)
      label = padRight Max (txt (clip space (frameLabel cwd (rowFrame row))))
  in case stage of
    Waiting -> txt " "
    Bud -> withAttr (attrName "muted") (txt stem)
    Stem -> withAttr (attrName "body") (txt stem)
    Arrow -> withAttr (attrName "accent") (txt stem)
    Reveal -> hBox [withAttr (attrName "accent") (txt stem), withAttr (attrName "fade") label]
    Settled -> hBox [txt stem, label, txt count]

animatedBranch :: Growth -> GraphRow -> Text
animatedBranch Settled row = graphBranch row
animatedBranch stage row = case rowCaller row of
  Nothing -> case stage of
    Bud -> " . "
    Stem -> " o "
    _ -> " * "
  Just _ -> branchIndent row <> growthArrow stage <> " "
    <> if rowReference row && stage == Reveal then "↪ " else ""

graphBranch :: GraphRow -> Text
graphBranch row =
  let branch = case rowCaller row of
        Nothing -> " ◆ "
        Just _ -> branchIndent row <> if rowLastSibling row then "└── " else "├── "
  in branch <> if rowReference row then "↪ " else ""

branchIndent :: GraphRow -> Text
branchIndent row =
  " " <> Text.concat (map (\continues -> if continues then "│  " else "   ") (reverse (rowIndent row)))

describeRow :: Text -> Int -> GraphRow -> Text
describeRow cwd width row =
  let frame = frameLabel cwd (rowFrame row)
      suffix = if rowReference row then "   (reference)" else ""
      space = width - Text.length suffix
      half = max 1 ((space - 9) `div` 2)
      selection = case rowCaller row of
        Nothing -> " Entry  " <> clip (max 1 (space - 8)) frame
        Just caller -> " Link  " <> clip half (frameLabel cwd caller) <> " → " <> clip half frame
  in selection <> suffix

frameLabel :: Text -> Text -> Text
frameLabel cwd frame =
  let relative = cleanText $ fromMaybe frame (Text.stripPrefix cwd frame)
  in case derivationName frame of
    Just name -> "[drv] " <> cleanText name <> " · " <> fst (Text.breakOn ":primop derivationStrict" relative)
    Nothing -> relative

clip :: Int -> Text -> Text
clip width text
  | Text.length text <= width = text
  | otherwise = "…" <> Text.takeEnd (width - 1) text

entryAttr :: Level -> AttrName
entryAttr Error = attrName "accent"
entryAttr Warning = attrName "emphasis"
entryAttr Message = attrName "body"
entryAttr Activity = attrName "body"

formatRss :: Maybe Integer -> Text
formatRss = maybe "—" $ \kib -> Text.pack (printf "%.1f MiB" (fromIntegral kib / 1024 :: Double))

formatDuration :: Double -> Text
formatDuration = Text.pack . printf "%.2f s"

number :: Show a => a -> Text
number = Text.pack . show

palette :: AttrMap
palette = attrMap (withInk silver)
  [ (attrName "title", Vty.withBackColor (Vty.withStyle (withInk red) Vty.bold) black)
  , (attrName "accent", Vty.withStyle (withInk red) Vty.bold)
  , (attrName "emphasis", Vty.withStyle (withInk offWhite) Vty.bold)
  , (attrName "muted", withInk iron)
  , (attrName "body", withInk silver)
  , (attrName "fade", withInk (Vty.RGBColor 130 130 130))
  , (List.listAttr, withInk silver)
  , (List.listSelectedFocusedAttr, Vty.withBackColor (withInk offWhite) iron)
  ]
 where
  withInk color =
    Vty.withBackColor (Vty.withForeColor Vty.defAttr color) charcoal
  red = Vty.RGBColor 240 84 76
  silver = Vty.RGBColor 170 170 170
  iron = Vty.RGBColor 85 85 85
  charcoal = Vty.RGBColor 34 34 34
  black = Vty.RGBColor 0 0 0
  offWhite = Vty.RGBColor 238 238 238
