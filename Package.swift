// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "KPSSPomodoro",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "KPSSPomodoro", targets: ["KPSSPomodoro"])
    ],
    targets: [
        .executableTarget(
            name: "KPSSPomodoro",
            path: "Sources/KPSSPomodoro",
            resources: [
                .process("Resources")
            ]
        )
    ]
)
