// Compile with the production resolver and synthetic PIDs outside the macOS process range.
// mkdir -p .build
// swiftc -O Sources/NetHalo/{Models,ProcessAppResolver,ProcessNetworkSampler}.swift Tests/NetworkDeltaBenchmark.swift -o .build/bench-delta
// .build/bench-delta
import Darwin
import Foundation

@main
enum NetworkDeltaBenchmark {
    static func main() {
        for stride in [20, 1] {
            let rows = (1...1000).map { "Sample.\(2_000_000_000 + $0),\($0 % stride == 0 ? 512 : 0),0," }
            let csv = ",bytes_in,bytes_out,\n" + rows.joined(separator: "\n")
            func measure() -> Double {
                let start = clock()
                for _ in 1...10 {
                    let apps = ProcessNetworkSampler.parseDeltaCSV(csv)
                    precondition(apps.count == 1 && apps[0].downloadBytesPerSecond == Double(1000 / stride * 512))
                }
                return Double(clock() - start) * 1000 / Double(CLOCKS_PER_SEC) / 10
            }
            _ = measure()
            let samples = (0..<7).map { _ in measure() }.sorted()
            print("\(1000 / stride) active rows of 1000, median CPU ms per parse \(samples[3])")
        }
    }
}
