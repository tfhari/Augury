// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "AuguryKit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "AuguryKit", targets: ["AuguryKit"]),
    ],
    targets: [
        .target(name: "AuguryKit"),
        .testTarget(
            name: "AuguryKitTests",
            dependencies: ["AuguryKit"],
            resources: [.copy("Fixtures")]
        ),
    ]
)
