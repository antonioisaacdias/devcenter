import Darwin
import Foundation
import SystemConfiguration

/// Cumulative byte counters of one network interface.
public struct InterfaceCounters: Sendable, Equatable {
    public let interfaceName: String
    public let receivedBytes: UInt64
    public let sentBytes: UInt64

    public init(interfaceName: String, receivedBytes: UInt64, sentBytes: UInt64) {
        self.interfaceName = interfaceName
        self.receivedBytes = receivedBytes
        self.sentBytes = sentBytes
    }
}

/// Network throughput between two counter readings.
public struct NetworkRate: Sendable, Equatable {
    public let downloadBytesPerSecond: Double
    public let uploadBytesPerSecond: Double

    public init(downloadBytesPerSecond: Double, uploadBytesPerSecond: Double) {
        self.downloadBytesPerSecond = downloadBytesPerSecond
        self.uploadBytesPerSecond = uploadBytesPerSecond
    }

    /// Returns `nil` when the readings belong to different interfaces or no time passed.
    /// A counter that went down (interface reset) counts as zero traffic.
    public static func rate(
        previous: InterfaceCounters,
        current: InterfaceCounters,
        elapsed: Duration
    ) -> NetworkRate? {
        guard previous.interfaceName == current.interfaceName else {
            return nil
        }
        let seconds = elapsed.inSeconds
        guard seconds > 0 else {
            return nil
        }
        let received = increase(from: previous.receivedBytes, to: current.receivedBytes)
        let sent = increase(from: previous.sentBytes, to: current.sentBytes)
        return NetworkRate(
            downloadBytesPerSecond: Double(received) / seconds,
            uploadBytesPerSecond: Double(sent) / seconds
        )
    }

    private static func increase(from previous: UInt64, to current: UInt64) -> UInt64 {
        guard current >= previous else {
            return 0
        }
        return current - previous
    }
}

/// What the network section shows.
public struct NetworkSnapshot: Sendable, Equatable {
    public let interfaceName: String
    public let ipv4Address: String?
    /// `nil` on the first reading or right after the primary interface changed.
    public let rate: NetworkRate?

    public init(interfaceName: String, ipv4Address: String?, rate: NetworkRate?) {
        self.interfaceName = interfaceName
        self.ipv4Address = ipv4Address
        self.rate = rate
    }
}

extension Duration {
    var inSeconds: Double {
        let parts = components
        return Double(parts.seconds) + Double(parts.attoseconds) / 1e18
    }
}

/// Reads byte counters of the primary interface only. Summing every interface would
/// double-count tunnels, bridges and the Colima VM.
final class NetworkSampler {
    private let clock = ContinuousClock()
    private var previousCounters: InterfaceCounters?
    private var previousInstant: ContinuousClock.Instant?

    func sample() -> NetworkSnapshot? {
        guard let interfaceName = Self.primaryInterfaceName() else {
            previousCounters = nil
            return nil
        }
        guard let counters = Self.readCounters(interfaceName: interfaceName) else {
            return nil
        }
        let now = clock.now
        let rate = computeRate(current: counters, now: now)
        previousCounters = counters
        previousInstant = now
        return NetworkSnapshot(
            interfaceName: interfaceName,
            ipv4Address: Self.ipv4Address(interfaceName: interfaceName),
            rate: rate
        )
    }

    private func computeRate(current: InterfaceCounters, now: ContinuousClock.Instant) -> NetworkRate? {
        guard let previousCounters, let previousInstant else {
            return nil
        }
        return NetworkRate.rate(previous: previousCounters, current: current, elapsed: now - previousInstant)
    }

    private static func primaryInterfaceName() -> String? {
        let key = "State:/Network/Global/IPv4" as CFString
        guard let value = SCDynamicStoreCopyValue(nil, key) as? [String: Any] else {
            return nil
        }
        return value["PrimaryInterface"] as? String
    }

    /// Walks the `NET_RT_IFLIST2` buffer; `if_msghdr2` carries 64-bit counters,
    /// unlike `getifaddrs`, whose 32-bit counters wrap at 4 GB.
    private static func readCounters(interfaceName: String) -> InterfaceCounters? {
        let mib: [Int32] = [CTL_NET, PF_ROUTE, 0, 0, NET_RT_IFLIST2, 0]
        guard let buffer = Sysctl.bytes(mib: mib) else {
            return nil
        }
        let targetIndex = if_nametoindex(interfaceName)
        guard targetIndex != 0 else {
            return nil
        }
        return buffer.withUnsafeBytes { bytes -> InterfaceCounters? in
            var offset = 0
            while offset + MemoryLayout<if_msghdr>.size <= bytes.count {
                let header = bytes.loadUnaligned(fromByteOffset: offset, as: if_msghdr.self)
                let messageLength = Int(header.ifm_msglen)
                guard messageLength > 0 else {
                    return nil
                }
                let isInterfaceInfo = Int32(header.ifm_type) == RTM_IFINFO2
                let fitsInBuffer = offset + MemoryLayout<if_msghdr2>.size <= bytes.count
                if isInterfaceInfo, fitsInBuffer, UInt32(header.ifm_index) == targetIndex {
                    let message = bytes.loadUnaligned(fromByteOffset: offset, as: if_msghdr2.self)
                    return InterfaceCounters(
                        interfaceName: interfaceName,
                        receivedBytes: message.ifm_data.ifi_ibytes,
                        sentBytes: message.ifm_data.ifi_obytes
                    )
                }
                offset += messageLength
            }
            return nil
        }
    }

    private static func ipv4Address(interfaceName: String) -> String? {
        var firstAddress: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&firstAddress) == 0, let firstAddress else {
            return nil
        }
        defer {
            freeifaddrs(firstAddress)
        }
        var cursor: UnsafeMutablePointer<ifaddrs>? = firstAddress
        while let entry = cursor {
            defer {
                cursor = entry.pointee.ifa_next
            }
            guard let address = entry.pointee.ifa_addr, address.pointee.sa_family == UInt8(AF_INET) else {
                continue
            }
            guard String(cString: entry.pointee.ifa_name) == interfaceName else {
                continue
            }
            var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            let result = getnameinfo(
                address, socklen_t(address.pointee.sa_len),
                &host, socklen_t(host.count),
                nil, 0, NI_NUMERICHOST
            )
            if result == 0 {
                return String(decoding: host.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self)
            }
        }
        return nil
    }
}
