// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Espresso",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "Espresso",
            path: "Sources/Espresso",
            linkerSettings: [
                .linkedFramework("IOKit"),
                .linkedFramework("ServiceManagement")
            ]
        ),
        .testTarget(name: "EspressoTests", dependencies: ["Espresso"], path: "Tests/EspressoTests")
    ]
)
