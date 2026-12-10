// swift-tools-version: 6.2
// The package the Test workflow runs setup-swift, swift-test and the
// nightly workflow on.
import PackageDescription

let package = Package(
    name: "ActionsTest",
    targets: [
        .target(name: "ActionsTest"),
        .testTarget(name: "ActionsTestTests", dependencies: ["ActionsTest"]),
    ]
)
