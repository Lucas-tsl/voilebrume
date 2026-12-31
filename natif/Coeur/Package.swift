// swift-tools-version:5.9
import PackageDescription
let package = Package(
    name: "Coeur",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [.library(name: "Coeur", targets: ["Coeur"])],
    targets: [
        .target(name: "Coeur"),
        .testTarget(name: "CoeurTests", dependencies: ["Coeur"], resources: [.copy("reference.json")]),
    ]
)
