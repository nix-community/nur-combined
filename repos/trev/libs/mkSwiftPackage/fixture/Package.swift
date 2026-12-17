// swift-tools-version: 6.0
import PackageDescription

// argument-parser from git, greeting from a local path
let package = Package(
  name: "fixture",
  products: [
    .executable(name: "fixture", targets: ["Fixture"])
  ],
  dependencies: [
    .package(url: "https://github.com/apple/swift-argument-parser.git", from: "1.8.2"),
    .package(path: "greeting"),
  ],
  targets: [
    .executableTarget(
      name: "Fixture",
      dependencies: [
        .product(name: "ArgumentParser", package: "swift-argument-parser"),
        .product(name: "Greeting", package: "greeting"),
      ]
    ),
    .testTarget(
      name: "FixtureTests",
      dependencies: ["Fixture"]
    ),
  ]
)
