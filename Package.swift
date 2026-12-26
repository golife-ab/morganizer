// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Morganizer",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "Morganizer", targets: ["MorganizerLib"])
    ],
    dependencies: [
        .package(url: "https://github.com/sparkle-project/Sparkle", from: "2.6.0")
    ],
    targets: [
        .target(
            name: "MorganizerLib",
            dependencies: [
                .product(name: "Sparkle", package: "Sparkle")
            ],
            path: "Sources/Morganizer",
            exclude: ["main.swift"]
        ),
        .testTarget(
            name: "MorganizerTests",
            dependencies: ["MorganizerLib"],
            path: "tests"
        )
    ]
)
