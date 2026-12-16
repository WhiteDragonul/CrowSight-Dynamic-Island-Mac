// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "CrowSightIsland",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "CrowSightIsland",
            path: "Sources/CrowSightIsland",
            linkerSettings: [
                .linkedFramework("IOKit"),
                .linkedFramework("IOBluetooth"),
                .linkedFramework("ServiceManagement"),
            ]
        ),
    ]
)
