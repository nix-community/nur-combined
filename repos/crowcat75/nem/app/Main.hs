module Main (main) where

import Nem.Progress (ProgressMode (..))
import Nem.Run (Mode (..), runEvaluation)
import System.Environment (getArgs, lookupEnv)
import System.Exit (ExitCode (..), exitWith)
import System.IO (hPutStrLn, stderr)
import System.IO.Error (tryIOError)

data Options = Options
  { ui :: !Mode
  , progress :: !ProgressMode
  , graph :: !Bool
  , profile :: !(Maybe FilePath)
  }

data Command = Help | Evaluate Options [String]

main :: IO ()
main = do
  args <- getArgs
  setting <- lookupEnv "NEM_UI"
  progressSetting <- lookupEnv "NEM_PROGRESS"
  let defaultMode = case setting of
        Just "tui" -> TUI
        Just "auto" -> TUI
        Just "plain" -> Plain
        _ -> CLI
      defaultProgress = case progressSetting of
        Just "dynamic" -> Dynamic
        _ -> Indeterminate
  case parseCommand (Options defaultMode defaultProgress True Nothing) args of
    Right Help -> putStr usage
    Right (Evaluate options arguments) -> do
      result <- tryIOError (runEvaluation (ui options) (progress options) (graph options) (profile options) arguments)
      case result of
        Right status -> exitWith status
        Left err -> hPutStrLn stderr ("nem: " <> show err) >> exitWith (ExitFailure 125)
    Left err -> do
      hPutStrLn stderr ("nem: " <> err)
      hPutStrLn stderr "Run nem --help for usage."
      exitWith (ExitFailure 2)

parseCommand :: Options -> [String] -> Either String Command
parseCommand _ ["--help"] = Right Help
parseCommand _ ["-h"] = Right Help
parseCommand options ("--cli" : rest) = parseCommand options { ui = CLI } rest
parseCommand options ("--tui" : rest) = parseCommand options { ui = TUI } rest
parseCommand options ("--plain" : rest) = parseCommand options { ui = Plain } rest
parseCommand options ("--progress" : "dynamic" : rest) = parseCommand options { progress = Dynamic } rest
parseCommand options ("--progress" : "indeterminate" : rest) = parseCommand options { progress = Indeterminate } rest
parseCommand _ ("--progress" : _) = Left "expected --progress dynamic or --progress indeterminate"
parseCommand options ("--no-graph" : rest) = parseCommand options { graph = False } rest
parseCommand options ("--profile" : path : rest)
  | Nothing <- profile options, not (null path) = parseCommand options { profile = Just path } rest
parseCommand options ("eval" : rest) = Right (Evaluate options rest)
parseCommand _ _ = Left "expected wrapper options followed by eval [Nix arguments]"

usage :: String
usage = unlines
  [ "Usage: nem [--cli | --tui | --plain] [--progress MODE] [--no-graph] [--profile FILE] eval [Nix arguments]"
  , ""
  , "  --cli           Show progress and the dependency tree in terminal scrollback (default)."
  , "  --tui           Show the interactive evaluation monitor."
  , "  --plain         Pass through native Nix output without the monitor."
  , "  --progress MODE Choose indeterminate (default) or dynamic function call tracing."
  , "  --no-graph      Disable the dependency graph and its automatic sampling."
  , "  --profile FILE  Sample the evaluator and export a new folded-stack file."
  , ""
  , "Pass any installed nix eval option after eval. Use nem eval --help for Nix help."
  ]
