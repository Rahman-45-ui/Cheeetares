// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Cheetares",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "Cheetares", targets: ["Cheetares"])
    ],
    targets: [
        .executableTarget(name: "Cheetares")
    ]
)
