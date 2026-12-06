// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "ScaleSalesTopbar",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "ScaleSalesTopbar",
            path: "Sources/ScaleSalesTopbar",
            resources: [.copy("Resources/sales-messages.json")]
        ),
        .testTarget(
            name: "ScaleSalesTopbarTests",
            dependencies: ["ScaleSalesTopbar"],
            path: "Tests/ScaleSalesTopbarTests"
        ),
    ]
)
