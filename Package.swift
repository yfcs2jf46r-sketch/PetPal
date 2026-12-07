// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "PetPal",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "PetPal", path: "Sources/PetPal")
    ]
)
