// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "WisprClone",
    platforms: [.iOS(.v17)],
    dependencies: [
        .package(url: "https://github.com/argmaxinc/WhisperKit", from: "0.9.0"),
    ],
    targets: [
        .executableTarget(
            name: "WisprClone",
            dependencies: [
                "WhisperKit",
            ],
            path: "WisprClone",
            exclude: ["Info.plist"],
            swiftSettings: [
                .unsafeFlags(["-parse-as-library"]),
            ]
        ),
    ]
)
