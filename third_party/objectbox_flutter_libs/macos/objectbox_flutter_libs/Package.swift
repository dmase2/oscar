// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "objectbox_flutter_libs",
    platforms: [
        .macOS("11.0")
    ],
    products: [
        .library(name: "objectbox-flutter-libs", targets: ["objectbox_flutter_libs"])
    ],
    dependencies: [
        .package(url: "https://github.com/objectbox/objectbox-swift-spm.git", exact: "5.3.0")
    ],
    targets: [
        .target(
            name: "objectbox_flutter_libs",
            dependencies: [
                .product(name: "ObjectBox.xcframework", package: "objectbox-swift-spm")
            ]
        )
    ]
)
