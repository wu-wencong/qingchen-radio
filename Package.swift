// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "PrivateRadio",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "PrivateRadio", targets: ["PrivateRadio"])
    ],
    targets: [
        .executableTarget(name: "PrivateRadio", path: "Sources/PrivateRadio")
    ]
)
