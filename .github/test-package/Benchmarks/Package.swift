// swift-tools-version: 6.2
// The benchmarks the Test workflow runs swift-benchmarks.yml on, in a
// package of their own as in the packages that use it.
import PackageDescription

let package = Package(
    name: "ActionsTestBenchmarks",
    platforms: [.macOS(.v15)],
    dependencies: [
        .package(url: "https://github.com/ordo-one/benchmark", .upToNextMajor(from: "1.44.0")),
    ],
    targets: [
        .executableTarget(
            name: "ActionsTestBenchmarks",
            dependencies: [
                .product(name: "Benchmark", package: "benchmark"),
            ],
            path: "Benchmarks/ActionsTestBenchmarks",
            plugins: [.plugin(name: "BenchmarkPlugin", package: "benchmark")]
        )
    ]
)
