// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "ExpandableCell",
    platforms: [
        .iOS(.v15)
    ],
    products: [
        .library(name: "ExpandableCell", targets: ["ExpandableCell"])
    ],
    targets: [
        .target(
            name: "ExpandableCell",
            path: "ExpandableCell",
            exclude: [
                "ExpandableCell.h",
                "Info.plist"
            ],
            resources: [
                .process("ExpandableCell.xcassets")
            ],
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        ),
        .testTarget(
            name: "ExpandableCellTests",
            dependencies: ["ExpandableCell"],
            path: "ExpandableCellTests",
            exclude: [
                "ExpandableCellTests-Bridging-Header.h",
                "Info.plist"
            ],
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        )
    ]
)
