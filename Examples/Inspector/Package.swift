// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Inspector",
    platforms: [.macOS(.v15)],
    dependencies: [.package(name: "AuxComputerUseKit", path: "../..")],
    targets: [
        .executableTarget(name: "Inspector", dependencies: [
            .product(name: "AuxComputerUseKit", package: "AuxComputerUseKit"),
        ]),
    ]
)
