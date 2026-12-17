import ArgumentParser
import Greeting

@main
struct Fixture: ParsableCommand {
  @Option(help: "who to greet")
  var name = "swift"

  func run() {
    print(greet(name))
  }
}
