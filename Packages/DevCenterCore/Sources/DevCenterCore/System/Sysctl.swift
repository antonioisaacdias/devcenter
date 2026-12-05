import Darwin

/// Typed readers over `sysctl` and `sysctlbyname`.
enum Sysctl {
    /// Reads a fixed-size value such as `hw.memsize` or `vm.swapusage`.
    static func value<T: BitwiseCopyable>(named name: String, as type: T.Type = T.self) -> T? {
        var size = MemoryLayout<T>.size
        let buffer = UnsafeMutableRawPointer.allocate(
            byteCount: size,
            alignment: MemoryLayout<T>.alignment
        )
        defer {
            buffer.deallocate()
        }
        guard sysctlbyname(name, buffer, &size, nil, 0) == 0 else {
            return nil
        }
        guard size == MemoryLayout<T>.size else {
            return nil
        }
        return buffer.load(as: T.self)
    }

    /// Reads a variable-size buffer for a MIB, e.g. the routing table interface list.
    static func bytes(mib: [Int32]) -> [UInt8]? {
        var mib = mib
        var size = 0
        guard sysctl(&mib, UInt32(mib.count), nil, &size, nil, 0) == 0, size > 0 else {
            return nil
        }
        var buffer = [UInt8](repeating: 0, count: size)
        let result = buffer.withUnsafeMutableBytes { pointer in
            sysctl(&mib, UInt32(mib.count), pointer.baseAddress, &size, nil, 0)
        }
        guard result == 0 else {
            return nil
        }
        return Array(buffer.prefix(size))
    }
}
