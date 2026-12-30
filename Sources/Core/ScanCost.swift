import Foundation

struct ScanCost {
    let seconds: Double
    let cpu: Double?
    let resident: Int64?
    let files: Int

    static func cpuSeconds() -> Double? {
        var usage = rusage()
        guard getrusage(RUSAGE_SELF, &usage) == 0 else { return nil }
        let whole = usage.ru_utime.tv_sec + usage.ru_stime.tv_sec
        let fractional = usage.ru_utime.tv_usec + usage.ru_stime.tv_usec
        return Double(whole) + Double(fractional) / 1_000_000
    }

    static func measure<T>(_ work: () -> T) -> (value: T, elapsed: Double, cpu: Double?) {
        let start = ProcessInfo.processInfo.systemUptime
        let before = cpuSeconds()
        let value = work()
        let elapsed = ProcessInfo.processInfo.systemUptime - start
        let used = before.flatMap { initial in cpuSeconds().map { max(0, $0 - initial) } }
        return (value, elapsed, used)
    }
}
