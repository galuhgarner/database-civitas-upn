// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "DatabaseUPN",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "DatabaseUPN", targets: ["DatabaseUPN"])
    ],
    targets: [
        .executableTarget(
            name: "DatabaseUPN",
            path: "Sources/DatabaseUPN",
            linkerSettings: [
                .linkedLibrary("sqlite3")
            ]
        )
    ]
)
