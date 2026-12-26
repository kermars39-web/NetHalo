// Standalone Combine check. Compile with synthetic samplers only, without AppKit or nettop.
// mkdir -p .build
// swiftc -O Sources/NetHalo/{Models,MetricsStore}.swift Tests/AppRankings.swift -o .build/check-rankings
// .build/check-rankings
import Combine
import Foundation

struct MetricsSampler {
    func sample() -> MetricsSnapshot { MetricsSnapshot() }
}

enum ProcessResourceSampler {
    static var run = 0

    static func sampleTopApps() -> (topCPUApps: [ProcessAppMetric], topMemoryApps: [ProcessAppMetric]) {
        run += 1
        guard run == 2 else { return ([], []) }
        return (
            [ProcessAppMetric(name: "CPU", iconPath: nil, cpuPercent: 5, memoryBytes: 1)],
            [ProcessAppMetric(name: "Memory", iconPath: nil, cpuPercent: 1, memoryBytes: 4096)]
        )
    }
}

enum ProcessNetworkSampler {
    static func sampleTopApps() -> [NetworkAppMetric] {
        guard ProcessResourceSampler.run == 2 else { return [] }
        return [NetworkAppMetric(name: "Network", iconPath: nil, downloadBytesPerSecond: 1000, uploadBytesPerSecond: 0)]
    }
}

@main
enum CheckRankings {
    static func main() {
        let store = MetricsStore()
        let selection = CurrentValueSubject<DetailMetric, Never>(.network)
        var updates: [(AppRankings?, DetailMetric)] = []
        let observer = store.$appRankings
            .combineLatest(selection)
            .receive(on: DispatchQueue.main)
            .sink { updates.append($0) }

        func sample() {
            store.setDetailsVisible(false)
            store.setDetailsVisible(true)
            store.stop()  // Complete just the immediate sample without waiting for a timer.
        }

        func awaitUpdates(_ count: Int) {
            let deadline = Date().addingTimeInterval(4)
            while updates.count < count && Date() < deadline {
                RunLoop.main.run(until: Date().addingTimeInterval(0.01))
            }
            precondition(updates.count == count)
        }

        withExtendedLifetime(observer) {
            awaitUpdates(1)
            precondition(updates[0].0 == nil)
            sample()
            awaitUpdates(2)
            let empty = updates[1].0!
            precondition(empty.network.isEmpty && empty.cpu.isEmpty && empty.memory.isEmpty)
            sample()
            awaitUpdates(3)
            let full = updates[2].0!
            precondition(full.network.first?.name == "Network")
            precondition(full.cpu.first?.name == "CPU" && full.memory.first?.name == "Memory")
            selection.send(.cpu)
            selection.send(.memory)
            awaitUpdates(5)
            precondition(updates[3].1 == .cpu && updates[4].1 == .memory)
            precondition(updates[4].0?.memory == full.memory && ProcessResourceSampler.run == 2)
            print("PASS 2 batches, 2 ranking callbacks, 2 independent selection updates")
        }
    }
}
