// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Margin",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "MarginCore"),
        .executableTarget(
            name: "Margin",
            dependencies: ["MarginCore", "Sparkle"],
            // Where scripts/build-app.sh puts Sparkle.framework.
            linkerSettings: [.unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks"])]
        ),
        // The prebuilt framework itself. As a package dependency, SwiftPM would clone Sparkle's whole history first.
        .binaryTarget(
            name: "Sparkle",
            url: "https://github.com/sparkle-project/Sparkle/releases/download/2.11.2/Sparkle-for-Swift-Package-Manager.zip",
            checksum: "0510ce38ba0f7404ea1898c90eb6126990f995fca74e6d0e6145651e5896fa68"
        ),
        .testTarget(name: "MarginCoreTests", dependencies: ["MarginCore"]),
    ],
    swiftLanguageModes: [.v5]
)
