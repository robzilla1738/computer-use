// swift-tools-version: 6.0
import PackageDescription
let package = Package(
    name: "BinaryClient",
    platforms: [.macOS(.v15)],
    targets: [
        .binaryTarget(name: "AuxComputerUseC", path: "AuxComputerUseC.xcframework"),
        .executableTarget(name: "BinaryClient", dependencies: ["AuxComputerUseC"]),
    ]
)
