// swift-tools-version: 6.2
import PackageDescription

// Everything of the Companion App that isn't UIKit, WebKit or ActivityKit glue, so `swift test` runs it on macOS.
let package = Package(
    name: "CompanionKit",
    platforms: [.iOS(.v26), .macOS(.v15)],
    products: [.library(name: "CompanionKit", targets: ["CompanionKit"])],
    targets: [
        .target(name: "CompanionKit"),
        .testTarget(name: "CompanionKitTests", dependencies: ["CompanionKit"]),
    ]
)
