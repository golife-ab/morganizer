// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Morganizer",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "Morganizer", targets: ["MorganizerLib"])
    ],
    targets: [
        .target(
            name: "MorganizerLib",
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