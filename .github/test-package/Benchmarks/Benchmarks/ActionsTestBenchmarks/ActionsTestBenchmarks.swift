import Benchmark

// One benchmark with thresholds on the counts, as the packages give theirs,
// so `baseline check` has something to check. Wall-clock time gets an empty
// threshold: without one the plugin checks it by default, and times on a
// shared runner are too noisy to fail on.
let benchmarks: @Sendable () -> Void = {
    Benchmark(
        "Array of ones",
        configuration: .init(
            metrics: [.wallClock, .mallocCountTotal, .objectAllocCount],
            maxIterations: 1000,
            thresholds: [
                .wallClock: .init(),
                .mallocCountTotal: .init(relative: [.p50: 5]),
                .objectAllocCount: .init(relative: [.p50: 5]),
            ]
        )
    ) { benchmark in
        for _ in benchmark.scaledIterations {
            blackHole(Array(repeating: 1, count: 64))
        }
    }
}
