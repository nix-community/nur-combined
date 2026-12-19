{-# LANGUAGE OverloadedStrings #-}

module Nem.Log (Level (..), Entry (..), LogRecord (..), decodeLog, decodeEvaluationLog, cleanText) where

import Control.Applicative ((<|>))
import Data.Aeson (Object, Value, parseJSON, decodeStrict', withObject, (.:), (.:?))
import Data.Aeson.Types (Parser, parseMaybe)
import Data.ByteString qualified as BS
import Data.Char (isControl)
import Data.Text (Text)
import Data.Text qualified as Text
import Data.Text.Encoding qualified as Text
import Data.Text.Encoding.Error (lenientDecode)
import Nem.EvaluationEvent (CallEvent, parseFunctionTrace)

data Level = Error | Warning | Message | Activity deriving (Eq, Show)

data Entry = Entry
  { level :: !Level
  , message :: !Text
  } deriving (Eq, Show)

data LogRecord = Diagnostic !(Maybe Entry) | FunctionTrace !(Maybe CallEvent)

decodeLog :: BS.ByteString -> Maybe Entry
decodeLog bytes =
  case BS.stripPrefix "@nix " bytes >>= decodeStrict' of
    Just value -> parseMaybe (withObject "Nix log event" parseEvent) value
    Nothing -> plainLog bytes

decodeEvaluationLog :: BS.ByteString -> LogRecord
decodeEvaluationLog bytes = case BS.stripPrefix "@nix " bytes of
  Nothing -> Diagnostic (plainLog bytes)
  Just payload -> case decodeStrict' payload of
    Just value -> maybe (Diagnostic Nothing) id (parseMaybe (withObject "Nix log event" classifyRecord) value)
    Nothing
      | BS.isInfixOf "\"function-trace " payload -> FunctionTrace Nothing
      | otherwise -> Diagnostic (plainLog bytes)
 where
  classifyRecord event = do
    action <- event .: "action"
    msg <- event .:? "msg"
    raw <- event .:? "raw_msg" :: Parser (Maybe Text)
    case msg of
      Just detail | action == ("msg" :: Text), raw == Nothing, Text.isPrefixOf "function-trace " detail ->
        pure (FunctionTrace (parseFunctionTrace detail))
      _ -> pure (Diagnostic (parseMaybe parseEvent event))

plainLog :: BS.ByteString -> Maybe Entry
plainLog = entry Message . Text.decodeUtf8With lenientDecode

parseEvent :: Object -> Parser Entry
parseEvent event = do
  action <- event .: "action"
  case action :: Text of
    "msg" -> do
      severity <- event .: "level"
      msg <- event .:? "msg"
      raw <- event .:? "raw_msg"
      case msg <|> raw of
        Just detail -> parsedEntry (classify severity (cleanText detail)) detail
        Nothing -> fail "missing message"
    "start" -> event .: "text" >>= parsedEntry Activity
    "result" -> do
      -- resProgress, resSetExpected and other numeric results have no display text.
      fields <- event .: "fields" :: Parser [Value]
      case fields of
        first : _ -> case parseMaybe parseText first of
          Just msg -> parsedEntry Activity msg
          Nothing -> fail "result has no text"
        [] -> fail "result has no fields"
    _ -> fail "event has no display text"
 where
  classify :: Int -> Text -> Level
  classify n msg
    | "trace:" `Text.isPrefixOf` msg = Message
    | n <= 0 = Error
    | n == 1 = Warning
    | otherwise = Message

  parseText = parseJSON

parsedEntry :: Level -> Text -> Parser Entry
parsedEntry severity = maybe (fail "empty message") pure . entry severity

entry :: Level -> Text -> Maybe Entry
entry severity input =
  let result = Text.stripEnd (cleanText input)
  in if Text.null result then Nothing else Just (Entry severity result)

cleanText :: Text -> Text
cleanText = Text.pack . strip . Text.unpack
 where
  strip ('\ESC' : '[' : rest) = strip (drop 1 $ dropWhile (not . csiEnd) rest)
  strip ('\t' : rest) = ' ' : strip rest
  strip (c : rest)
    | c == '\n' || not (isControl c) = c : strip rest
    | otherwise = strip rest
  strip [] = []

  csiEnd c = c >= '@' && c <= '~'
