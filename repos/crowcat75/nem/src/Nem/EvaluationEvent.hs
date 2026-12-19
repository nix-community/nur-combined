{-# LANGUAGE OverloadedStrings #-}

module Nem.EvaluationEvent (CallEvent (..), parseFunctionTrace) where

import Data.Text (Text)
import Data.Text qualified as Text

data CallEvent = Entered !Text | Exited !Text deriving (Eq, Show)

-- Nix logs the call site and a wall-clock timestamp. The call site can contain
-- spaces (including " at "). Neither field is an invocation identifier.
parseFunctionTrace :: Text -> Maybe CallEvent
parseFunctionTrace message = do
  trace <- Text.stripPrefix "function-trace " message
  (event, fields) <- case Text.stripPrefix "entered " trace of
    Just rest -> Just (Entered, rest)
    Nothing -> (Exited,) <$> Text.stripPrefix "exited " trace
  let (prefix, timestamp) = Text.breakOnEnd " at " fields
      site = Text.dropEnd 4 prefix
      digits = maybe timestamp id (Text.stripPrefix "-" timestamp)
  if Text.null site || Text.null digits || not (Text.all (\c -> c >= '0' && c <= '9') digits)
    then Nothing
    else Just (event (Text.copy site))
