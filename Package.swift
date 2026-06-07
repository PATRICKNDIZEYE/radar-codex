// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "Radar",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "RadarCore", targets: ["RadarCore"]),
        .executable(name: "RadarApp", targets: ["RadarApp"])
    ],
    dependencies: [
        .package(url: "https://github.com/groue/GRDB.swift.git", from: "7.10.0")
    ],
    targets: [
        .target(
            name: "RadarCore",
            dependencies: [
                .product(name: "GRDB", package: "GRDB.swift")
            ]
        ),
        .executableTarget(
            name: "RadarApp",
            dependencies: ["RadarCore"]
        ),
        .testTarget(
            name: "RadarCoreTests",
            dependencies: ["RadarCore"],
            resources: [.copy("Fixtures")]
        )
    ]
)

