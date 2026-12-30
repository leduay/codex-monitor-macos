import CZstd
import Foundation

struct BatchProjection {
    let files: [SessionFile]
    let bytes: Int64
    let disk: Int64
    let destination: Int64
    let compressed: Int

    init(_ files: [SessionFile]) throws {
        guard !files.isEmpty, Set(files.map(\.path)).count == files.count,
            files.allSatisfy({ $0.eligibleSource && $0.identity.size > 0 && $0.identity.size <= Vault.maxBytes })
        else { throw ReadFailure.changed }
        self.files = files
        bytes = files.reduce(0) { $0 + $1.identity.size }
        disk = files.reduce(0) { $0 + $1.bytes }
        destination = files.reduce(0) { $0 + Vault.archiveBytes($1.identity.size) }
        compressed = files.filter(\.compressed).count
    }

    func simulate(
        home: String = NSHomeDirectory(), cancelled: () -> Bool = { false },
        progress: (Int) -> Void = { _ in }
    ) throws -> Int64 {
        var total: Int64 = 0
        for (i, file) in files.enumerated() {
            if cancelled() { throw ReadFailure.cancelled }
            let input = try file.openSession(home: home)
            if file.compressed {
                total += file.identity.size
            } else {
                total += try Self.countZstd(input, cancelled: cancelled)
            }
            try input.check()
            progress(i + 1)
        }
        return total
    }

    // Discard the output immediately. Level 3, a single frame and bounded streaming buffers.
    private static func countZstd(_ input: LocalInput, cancelled: () -> Bool) throws -> Int64 {
        guard let context = ZSTD_createCStream() else { throw ReadFailure.limit }
        defer { ZSTD_freeCStream(context) }
        guard ZSTD_isError(ZSTD_initCStream(context, 3)) == 0 else { throw ReadFailure.corrupt }
        var output = [UInt8](repeating: 0, count: ZSTD_CStreamOutSize())
        var left = input.identity.size
        var total: Int64 = 0
        while left > 0 {
            if cancelled() { throw ReadFailure.cancelled }
            try autoreleasepool {
                let wanted = min(ZSTD_CStreamInSize(), Int(left))
                guard let data = try input.handle.read(upToCount: wanted), data.count == wanted
                else { throw ReadFailure.changed }
                left -= Int64(wanted)
                try data.withUnsafeBytes { raw in
                    var source = ZSTD_inBuffer(src: raw.baseAddress, size: raw.count, pos: 0)
                    var remaining: Int
                    repeat {
                        remaining = try output.withUnsafeMutableBytes { buffer in
                            var out = ZSTD_outBuffer(dst: buffer.baseAddress, size: buffer.count, pos: 0)
                            let code = ZSTD_compressStream2(
                                context, &out, &source, left == 0 ? ZSTD_e_end : ZSTD_e_continue)
                            guard ZSTD_isError(code) == 0 else { throw ReadFailure.corrupt }
                            total += Int64(out.pos)
                            return code
                        }
                    } while source.pos < source.size || (left == 0 && remaining != 0)
                }
            }
        }
        return total
    }

    func requireCapacity(_ available: Int64) throws {
        // Allow additional room for file system overhead and unrelated writes.
        guard available >= destination + Int64(files.count) * 65536 + 64 * 1024 * 1024
        else { throw BatchFailure.capacity }
    }

    func save(
        to folder: URL, password: String, home: String = NSHomeDirectory(),
        cancelled: () -> Bool = { false }, progress: (Int, URL) -> Void = { _, _ in }
    ) throws {
        let area = folder.appendingPathComponent("Monitor-" + UUID().uuidString, isDirectory: true)
        try Vault.validateDestination(area.appendingPathComponent("1.cmvault"), extension: "cmvault", home: home)
        guard password.count >= 12 && password.utf8.count <= 1024 else { throw ReadFailure.archive }
        for file in files {
            if cancelled() { throw ReadFailure.cancelled }
            try file.openSession(home: home).check()
        }
        guard
            let available = try folder.resourceValues(forKeys: [.volumeAvailableCapacityKey])
                .volumeAvailableCapacity
        else {
            throw BatchFailure.capacity
        }
        try requireCapacity(Int64(available))
        guard mkdir(area.path, 0o700) == 0 else { throw ReadFailure.write }
        progress(0, area)
        for (i, file) in files.enumerated() {
            if cancelled() { throw ReadFailure.cancelled }
            let url = area.appendingPathComponent(String(format: "%05d.cmvault", i + 1))
            try autoreleasepool { try Vault.save(file, to: url, password: password, home: home) }
            progress(i + 1, area)
        }
    }
}

enum BatchFailure: String, LocalizedError {
    case capacity = "Espacio insuficiente o desconocido en el destino. Prueba otra unidad con más espacio libre."
    var errorDescription: String? { rawValue }
}
