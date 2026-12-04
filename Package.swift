// swift-tools-version:6.0
// Linux/macOS SwiftPM manifest for the pure core logic only, so it can be unit-tested
// without Xcode (`swift test`). The iOS app itself is generated from project.yml by XcodeGen.
import PackageDescription

let package = Package(
    name: "AnmiCore",
    platforms: [.iOS(.v18), .macOS(.v14)],
    products: [.library(name: "AnmiCore", targets: ["AnmiCore"])],
    dependencies: [
        .package(url: "https://github.com/batoulapps/adhan-swift", exact: "1.5.0")
    ],
    targets: [
        .target(name: "AnmiCore", dependencies: [.product(name: "Adhan", package: "adhan-swift")], path: "AnmiAqlak/Core"),
        .testTarget(name: "AnmiCoreTests", dependencies: ["AnmiCore"], path: "Tests/UnitTests",
                    exclude: ["PersistenceTests.swift"])
    ]
)
