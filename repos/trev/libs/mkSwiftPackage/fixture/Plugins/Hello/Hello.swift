import PackagePlugin

@main
struct Hello: CommandPlugin {
  func performCommand(context: PluginContext, arguments: [String]) throws {
    print("hello from plugin")
  }
}
