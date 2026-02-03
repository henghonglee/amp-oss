// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "amp-oss",
    platforms: [
        .macOS(.v12)
    ],
    targets: [
        .executableTarget(
            name: "amp-oss",
            path: "Sources",
            linkerSettings: [
                .linkedFramework("Cocoa"),
                .linkedFramework("IOKit"),
                .linkedFramework("ServiceManagement")
            ]
        )
    ]
)
