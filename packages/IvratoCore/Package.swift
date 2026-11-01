// swift-tools-version: 5.9

import Foundation
import PackageDescription

// Qualification uses isolated DerivedData because Xcode caches package graphs
// without treating this environment value as a manifest input.
let includeRustEngine = ProcessInfo.processInfo.environment[
    "IVRATO_INCLUDE_RUST_ENGINE"
] == "1"
let packageDirectory = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent()
let generatedEngineDirectory = packageDirectory
    .appendingPathComponent("build/qualification/IvratoEngine")
    .standardizedFileURL
let engineReleaseDirectory = packageDirectory
    .appendingPathComponent("../ivrato-engine/target/release")
    .standardizedFileURL
let engineStaticLibrary = engineReleaseDirectory
    .appendingPathComponent("libivrato_engine_ffi.a")
    .standardizedFileURL

var testDependencies: [Target.Dependency] = ["IvratoCore"]
var testSwiftSettings: [SwiftSetting] = []
var coreSwiftSettings: [SwiftSetting] = []
var coreDependencies: [Target.Dependency] = [
    .target(
        name: "IvratoUSBCompatibility",
        condition: .when(platforms: [.macOS])
    ),
]
var targets: [Target] = [
    .target(
        name: "IvratoUSBCompatibility",
        path: "Sources/IvratoUSBCompatibility",
        publicHeadersPath: "include",
        linkerSettings: [
            .linkedFramework("CoreFoundation"),
            .linkedFramework("IOKit"),
        ]
    ),
]

if includeRustEngine {
    targets.append(
        .target(
            name: "IvratoEngine",
            path: "build/qualification/IvratoEngine",
            sources: ["IvratoEngine.swift"],
            swiftSettings: [
                .unsafeFlags([
                    "-Xcc",
                    "-fmodule-map-file=\(generatedEngineDirectory.path)/IvratoEngineFFI.modulemap",
                    "-Xcc",
                    "-I\(generatedEngineDirectory.path)",
                ]),
            ],
            linkerSettings: [
                .unsafeFlags([
                    engineStaticLibrary.path,
                ]),
            ]
        )
    )
    coreDependencies.append("IvratoEngine")
    testDependencies.append("IvratoEngine")
    let generatedEngineSwiftSettings = SwiftSetting.unsafeFlags([
        "-Xcc",
        "-fmodule-map-file=\(generatedEngineDirectory.path)/IvratoEngineFFI.modulemap",
        "-Xcc",
        "-I\(generatedEngineDirectory.path)",
    ])
    coreSwiftSettings.append(generatedEngineSwiftSettings)
    testSwiftSettings.append(generatedEngineSwiftSettings)
}

targets.append(
    .target(
        name: "IvratoCore",
        dependencies: coreDependencies,
        resources: [
            .process("Resources/Localizable.xcstrings"),
        ],
        swiftSettings: coreSwiftSettings
    )
)

targets.append(
    .testTarget(
        name: "IvratoCoreTests",
        dependencies: testDependencies,
        swiftSettings: testSwiftSettings
    )
)

let package = Package(
    name: "IvratoCore",
    defaultLocalization: "en",
    platforms: [
        .iOS(.v17),
        .macOS(.v14),
    ],
    products: [
        .library(name: "IvratoCore", targets: ["IvratoCore"]),
    ],
    targets: targets
)
