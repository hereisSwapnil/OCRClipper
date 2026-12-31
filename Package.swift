// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "OCRClipper",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .library(name: "OCRClipperCore", targets: ["OCRClipperCore"]),
        .executable(name: "OCRClipper", targets: ["OCRClipper"])
    ],
    targets: [
        .target(
            name: "OCRClipperCore"
        ),
        .executableTarget(
            name: "OCRClipper",
            dependencies: ["OCRClipperCore"]
        ),
        .testTarget(
            name: "OCRClipperCoreTests",
            dependencies: ["OCRClipperCore"]
        )
    ]
)
