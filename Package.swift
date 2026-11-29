// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "NetMergeStudio",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "NetMergeCore", targets: ["NetMergeCore"]),
        .executable(name: "NetMergeStudio", targets: ["NetMergeStudio"]),
        .executable(name: "NetMergePrivilegedHelper", targets: ["NetMergePrivilegedHelper"])
    ],
    targets: [
        .target(name: "NetMergeCore"),
        .executableTarget(
            name: "NetMergeStudio",
            dependencies: ["NetMergeCore"],
            resources: [.process("../../Resources/NetMergeStudio")]
        ),
        .executableTarget(name: "NetMergePrivilegedHelper", dependencies: ["NetMergeCore"]),
        .testTarget(name: "NetMergeCoreTests", dependencies: ["NetMergeCore"])
    ],
    swiftLanguageModes: [.v5]
)
