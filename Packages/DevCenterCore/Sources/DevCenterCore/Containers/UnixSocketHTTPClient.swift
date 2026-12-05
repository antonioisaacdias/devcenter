import Darwin
import Foundation

/// Minimal HTTP/1.1 client over a Unix domain socket (the Docker daemon socket).
/// Blocking socket calls run on a GCD queue, never on the Swift cooperative pool.
struct UnixSocketHTTPClient: Sendable {
    private static let attosecondsPerMicrosecond: Int64 = 1_000_000_000_000
    private static let readChunkBytes = 64 * 1024

    let socketPath: String

    func send(_ request: HTTPRequest, timeout: Duration) async throws(SocketHTTPError) -> HTTPResponse {
        let path = socketPath
        let result = await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                continuation.resume(returning: Self.exchange(request, socketPath: path, timeout: timeout))
            }
        }
        let rawResponse = try result.get()
        return try HTTPResponseParser.parse(rawResponse)
    }

    private static func exchange(
        _ request: HTTPRequest,
        socketPath: String,
        timeout: Duration
    ) -> Result<Data, SocketHTTPError> {
        let descriptor = socket(AF_UNIX, SOCK_STREAM, 0)
        guard descriptor >= 0 else {
            return .failure(.connectFailed(errno: errno))
        }
        defer {
            close(descriptor)
        }
        configure(descriptor, timeout: timeout)
        if let connectError = connect(descriptor, to: socketPath) {
            return .failure(connectError)
        }
        let deadline = ContinuousClock.now + timeout
        if let writeError = writeAll(request.serialized(), to: descriptor) {
            return .failure(writeError)
        }
        return readToEnd(from: descriptor, deadline: deadline)
    }

    private static func configure(_ descriptor: Int32, timeout: Duration) {
        let parts = timeout.components
        // A zero timeval means "wait forever", so sub-second timeouts keep their microseconds.
        let microseconds = Int32(parts.attoseconds / Self.attosecondsPerMicrosecond)
        var interval = timeval(tv_sec: Int(parts.seconds), tv_usec: microseconds)
        let intervalSize = socklen_t(MemoryLayout<timeval>.size)
        setsockopt(descriptor, SOL_SOCKET, SO_RCVTIMEO, &interval, intervalSize)
        setsockopt(descriptor, SOL_SOCKET, SO_SNDTIMEO, &interval, intervalSize)
        var noSignal: Int32 = 1
        setsockopt(descriptor, SOL_SOCKET, SO_NOSIGPIPE, &noSignal, socklen_t(MemoryLayout<Int32>.size))
    }

    private static func connect(_ descriptor: Int32, to socketPath: String) -> SocketHTTPError? {
        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        let pathBytes = Array(socketPath.utf8)
        let capacity = MemoryLayout.size(ofValue: address.sun_path)
        guard pathBytes.count < capacity else {
            return .connectFailed(errno: ENAMETOOLONG)
        }
        withUnsafeMutableBytes(of: &address.sun_path) { buffer in
            buffer.copyBytes(from: pathBytes)
        }
        let result = withUnsafePointer(to: &address) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { socketAddress in
                Darwin.connect(descriptor, socketAddress, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
        guard result == 0 else {
            return .connectFailed(errno: errno)
        }
        return nil
    }

    private static func writeAll(_ data: Data, to descriptor: Int32) -> SocketHTTPError? {
        var written = 0
        while written < data.count {
            let count = data.withUnsafeBytes { buffer -> Int in
                guard let base = buffer.baseAddress else {
                    return -1
                }
                return write(descriptor, base + written, data.count - written)
            }
            guard count > 0 else {
                return errno == EAGAIN ? .timedOut : .connectFailed(errno: errno)
            }
            written += count
        }
        return nil
    }

    private static func readToEnd(from descriptor: Int32, deadline: ContinuousClock.Instant) -> Result<
        Data, SocketHTTPError
    > {
        var response = Data()
        var buffer = [UInt8](repeating: 0, count: Self.readChunkBytes)
        while true {
            guard ContinuousClock.now < deadline else {
                return .failure(.timedOut)
            }
            let count = read(descriptor, &buffer, buffer.count)
            if count == 0 {
                return .success(response)
            }
            guard count > 0 else {
                return .failure(errno == EAGAIN ? .timedOut : .connectFailed(errno: errno))
            }
            response.append(contentsOf: buffer[0..<count])
        }
    }
}
