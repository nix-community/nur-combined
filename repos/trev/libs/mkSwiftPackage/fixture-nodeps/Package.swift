// swift-tools-version: 6.0
import PackageDescription

// without dependencies, so there's no Package.resolved
let package = Package(
  name: "fixture",
  products: [
    .executable(name: "fixture", targets: ["Fixture"])
  ],
  targets: [
    .executableTarget(name: "Fixture")
  ]
)
