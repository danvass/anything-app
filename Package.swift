// swift-tools-version: 5.9
import PackageDescription
let package = Package(
    name: "AnythingCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "Composer", targets: ["Composer"])],
    targets: [
        .systemLibrary(name: "CSQLite", providers: [.apt(["libsqlite3-dev"])]),
        .target(name: "Composer", dependencies: ["CSQLite"]),
        .testTarget(name: "ComposerTests", dependencies: ["Composer"])
    ]
)
