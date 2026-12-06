// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "SchulwegAnalyse",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "SchulwegAnalyse", targets: ["SchulwegApp"]),
        .library(name: "SchulwegCore", targets: ["SchulwegCore"])
    ],
    targets: [
        // Reine Logik (Parser, Auswertung, CSV, Speicher) – ohne UI, testbar.
        .target(name: "SchulwegCore"),
        // SwiftUI-Oberfläche
        .executableTarget(name: "SchulwegApp", dependencies: ["SchulwegCore"]),
        .testTarget(name: "SchulwegCoreTests", dependencies: ["SchulwegCore"])
    ]
)
