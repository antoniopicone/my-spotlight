// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Spotlight",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "SpotlightCore", targets: ["SpotlightCore"]),
        .executable(name: "Spotlight", targets: ["SpotlightApp"])
    ],
    targets: [
        .target(
            name: "SpotlightCore",
            path: "Sources/SpotlightCore",
            resources: [
                .copy("Resources")
            ],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("Carbon"),
                .linkedFramework("CoreAudio"),
                .linkedFramework("CoreWLAN"),
                .linkedFramework("IOBluetooth"),
                .linkedFramework("EventKit"),
                .linkedFramework("ApplicationServices"),
                .linkedFramework("UniformTypeIdentifiers")
            ]
        ),
        .executableTarget(
            name: "SpotlightApp",
            dependencies: ["SpotlightCore"],
            path: "Sources/SpotlightApp",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("MapKit")
            ]
        ),
        .testTarget(
            name: "SpotlightCoreTests",
            dependencies: ["SpotlightCore"],
            path: "Tests/SpotlightCoreTests"
        )
    ],
    swiftLanguageModes: [.v5]
)
