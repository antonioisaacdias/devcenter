// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "DevCenterCore",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "DevCenterCore", targets: ["DevCenterCore"])
    ],
    targets: [
        .target(
            name: "DevCenterCore",
            linkerSettings: [
                .linkedFramework("IOKit"),
                .linkedFramework("SystemConfiguration"),
            ]
        ),
        .testTarget(
            name: "DevCenterCoreTests",
            dependencies: ["DevCenterCore"],
            resources: [.copy("Fixtures")]
        ),
    ],
    swiftLanguageModes: [.v6]
)
