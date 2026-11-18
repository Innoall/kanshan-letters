// swift-tools-version: 5.9
import PackageDescription
import Foundation

let coreSources = ["Models.swift", "SeedContent.swift", "CharacterContent.swift", "CompanionService.swift", "AppStore.swift"]
let otherSources = (try? FileManager.default.contentsOfDirectory(atPath: "KanshanApp/Sources"))?.filter { !coreSources.contains($0) } ?? []

let package = Package(
    name: "KanshanCore",
    platforms: [.macOS(.v13), .iOS(.v17)],
    products: [.library(name: "KanshanCore", targets: ["KanshanCore"])],
    targets: [
        .target(name: "KanshanCore", path: "KanshanApp/Sources", exclude: otherSources, sources: coreSources),
        .testTarget(name: "KanshanCoreTests", dependencies: ["KanshanCore"], path: "Tests")
    ]
)
