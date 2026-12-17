// swift-tools-version:6.0
// Linux/macOS SwiftPM manifest for the pure core logic only, so it can be unit-tested
// without Xcode (`swift test`). The iOS app itself is generated from project.yml by XcodeGen.
import PackageDescription

let package = Package(
    name: "PlanetBloomCore",
    platforms: [.iOS(.v18), .macOS(.v14)],
    products: [.library(name: "PlanetBloomCore", targets: ["PlanetBloomCore"])],
    dependencies: [
        .package(url: "https://github.com/batoulapps/adhan-swift", exact: "1.5.0")
    ],
    targets: [
        .target(name: "PlanetBloomCore", dependencies: [.product(name: "Adhan", package: "adhan-swift")], path: "PlanetBloom/Core"),
        .testTarget(name: "PlanetBloomCoreTests", dependencies: ["PlanetBloomCore"], path: "Tests/UnitTests",
                    exclude: ["PersistenceTests.swift"])
    ]
)
