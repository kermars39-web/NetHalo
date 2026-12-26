// Standalone parser check. Run from the repo root without launching the app or nettop.
// mkdir -p .build
// swiftc -O Sources/NetHalo/{Models,ProcessNetworkSampler}.swift Tests/NetworkDelta.swift -o .build/check-delta
// .build/check-delta
import Foundation

// Compile this in place of the system resolver to count lookups deterministically.
enum ProcessAppResolver {
    static var calls = 0

    static func descriptor(rawName: String, pid: pid_t, includeSystemProcesses: Bool) -> (name: String, iconPath: String?)? {
        precondition(!includeSystemProcesses)
        calls += 1
        if rawName == "System" { return nil }
        return (rawName, pid == 2 ? "/Sample.app" : "/bin/sample")
    }
}

@main
enum NetworkDelta {
    static func main() {
        let sample = """
        ,bytes_in,bytes_out,
        Old.1,10000,10000,
        ,bytes_in,bytes_out,
        Alpha.1,500,12,
        Alpha.2,512,0,
        Alpha.3,511,0,
        Beta.4,0,1024,
        Broken.5,invalid,4000,
        Broken.6,5000,,
        Broken.not-a-pid,0,4000,
        System.7,9000,0,
        Gamma.8,0,512,
        """
        let apps = ProcessNetworkSampler.parseDeltaCSV(sample, limit: 2)
        precondition(apps == [
            NetworkAppMetric(name: "Alpha", iconPath: "/Sample.app", downloadBytesPerSecond: 1012, uploadBytesPerSecond: 12),
            NetworkAppMetric(name: "Beta", iconPath: "/bin/sample", downloadBytesPerSecond: 0, uploadBytesPerSecond: 1024)
        ])
        precondition(ProcessAppResolver.calls == 5)

        ProcessAppResolver.calls = 0
        let rows = (1...1000).map { "Sample.\($0),\($0 % 20 == 0 ? 512 : 0),0," }
        let csv = ",bytes_in,bytes_out,\n" + rows.joined(separator: "\n")
        let result = ProcessNetworkSampler.parseDeltaCSV(csv)
        precondition(result.count == 1 && result[0].downloadBytesPerSecond == 50 * 512)
        precondition(ProcessAppResolver.calls == 50)
        print("PASS 1000 rows, \(ProcessAppResolver.calls) process lookups")
    }
}
