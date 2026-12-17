// swift-tools-version: 6.0
import PackageDescription

// argument-parser and numerics (which has a C target) from git, greeting from a
// local path. The plugin and the resource need stubs in the artifacts derivation
let package = Package(
  name: "fixture",
  products: [
    .executable(name: "fixture", targets: ["Fixture"])
  ],
  dependencies: [
    .package(url: "https://github.com/apple/swift-argument-parser.git", from: "1.8.2"),
    .package(url: "https://github.com/apple/swift-numerics.git", from: "1.1.1"),
    .package(path: "greeting"),
  ],
  targets: [
    .executableTarget(
      name: "Fixture",
      dependencies: [
        .product(name: "ArgumentParser", package: "swift-argument-parser"),
        .product(name: "Greeting", package: "greeting"),
        .product(name: "RealModule", package: "swift-numerics"),
      ],
      resources: [.copy("Resources")]
    ),
    .testTarget(
      name: "FixtureTests",
      dependencies: ["Fixture"]
    ),
    .plugin(
      name: "Hello",
      capability: .command(intent: .custom(verb: "hello", description: "say hello"))
    ),
  ]
)
