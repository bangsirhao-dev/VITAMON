// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "OffDutyCore",
    platforms: [.iOS(.v17), .watchOS(.v10), .macOS(.v14)],
    products: [.library(name: "OffDutyCore", targets: ["OffDutyCore"])],
    targets: [
        .target(name: "OffDutyCore"),
        .testTarget(name: "OffDutyCoreTests", dependencies: ["OffDutyCore"])
    ]
)
