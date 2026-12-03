// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "DailyNotch",
    defaultLocalization: "en",
    platforms: [
        .macOS(.v14),
    ],
    products: [
        .executable(name: "DailyNotch", targets: ["DailyNotch"]),
    ],
    targets: [
        .executableTarget(
            name: "DailyNotch",
            path: "DailyNotch",
            exclude: [
                "Assets.xcassets",
                "DailyNotch-AppStore.entitlements",
                "DailyNotch.entitlements",
                "Info.plist",
                "InfoPlist.xcstrings",
                "Localizable.xcstrings",
                "Resources",
            ]
        ),
    ]
)
