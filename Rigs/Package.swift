// swift-tools-version: 6.0
import PackageDescription

// Live rigs for the SDK: a disposable fixture app that records what it receives,
// a checker and a microbenchmark that drive it through AuxComputerUseKit.
let package = Package(
    name: "ComputerUseRigs",
    platforms: [.macOS(.v15)],
    dependencies: [.package(name: "AuxComputerUseKit", path: "..")],
    targets: [
        .target(name: "RigKit"),
        .executableTarget(name: "RigFixture", dependencies: ["RigKit"]),
        .executableTarget(name: "Rig", dependencies: [
            "RigKit",
            .product(name: "AuxComputerUseKit", package: "AuxComputerUseKit"),
        ]),
        .testTarget(name: "RigKitTests", dependencies: ["RigKit"]),
    ],
    swiftLanguageModes: [.v5]
)
