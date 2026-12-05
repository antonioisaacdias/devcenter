import Foundation

struct HTTPRequest: Sendable, Equatable {
    let method: String
    let path: String

    /// Serializes the request. `Connection: close` lets the reader stop at end of stream.
    func serialized() -> Data {
        let text =
            "\(method) \(path) HTTP/1.1\r\n"
            + "Host: localhost\r\n"
            + "Connection: close\r\n"
            + "Content-Length: 0\r\n"
            + "\r\n"
        return Data(text.utf8)
    }
}

struct HTTPResponse: Sendable, Equatable {
    let statusCode: Int
    /// Header names are lowercased.
    let headers: [String: String]
    let body: Data

    var isSuccess: Bool {
        (200..<300).contains(statusCode)
    }
}

enum SocketHTTPError: Error, Sendable, Equatable {
    case connectFailed(errno: Int32)
    case timedOut
    case malformedResponse
}

/// Parses a complete HTTP/1.1 response read until end of stream.
enum HTTPResponseParser {
    private static let headerTerminator = Data("\r\n\r\n".utf8)
    private static let lineTerminator = Data("\r\n".utf8)

    static func parse(_ data: Data) throws(SocketHTTPError) -> HTTPResponse {
        guard let headerEnd = data.range(of: headerTerminator) else {
            throw .malformedResponse
        }
        let headerText = String(decoding: data[data.startIndex..<headerEnd.lowerBound], as: UTF8.self)
        var lines = headerText.components(separatedBy: "\r\n")
        let statusLine = lines.removeFirst()
        let statusCode = try parseStatusCode(statusLine)
        let headers = parseHeaders(lines)
        let rawBody = Data(data[headerEnd.upperBound...])
        let body = try decodeBody(rawBody, headers: headers)
        return HTTPResponse(statusCode: statusCode, headers: headers, body: body)
    }

    private static func parseStatusCode(_ statusLine: String) throws(SocketHTTPError) -> Int {
        let parts = statusLine.split(separator: " ")
        guard parts.count >= 2, parts[0].hasPrefix("HTTP/"), let code = Int(parts[1]) else {
            throw .malformedResponse
        }
        return code
    }

    private static func parseHeaders(_ lines: [String]) -> [String: String] {
        var headers: [String: String] = [:]
        for line in lines {
            guard let colon = line.firstIndex(of: ":") else {
                continue
            }
            let name = line[..<colon].trimmingCharacters(in: .whitespaces).lowercased()
            let value = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            headers[name] = value
        }
        return headers
    }

    private static func decodeBody(_ rawBody: Data, headers: [String: String]) throws(SocketHTTPError) -> Data {
        if headers["transfer-encoding"]?.lowercased() == "chunked" {
            return try decodeChunked(rawBody)
        }
        if let lengthText = headers["content-length"], let length = Int(lengthText) {
            guard rawBody.count >= length else {
                throw .malformedResponse
            }
            return Data(rawBody.prefix(length))
        }
        return rawBody
    }

    /// Decodes `Transfer-Encoding: chunked`: hex size line, chunk bytes, CRLF, until a zero-size chunk.
    static func decodeChunked(_ data: Data) throws(SocketHTTPError) -> Data {
        var body = Data()
        var cursor = data.startIndex
        while true {
            guard let lineEnd = data.range(of: lineTerminator, in: cursor..<data.endIndex) else {
                throw .malformedResponse
            }
            let sizeLine = String(decoding: data[cursor..<lineEnd.lowerBound], as: UTF8.self)
            let sizeText = sizeLine.split(separator: ";").first.map(String.init) ?? ""
            guard let size = Int(sizeText.trimmingCharacters(in: .whitespaces), radix: 16) else {
                throw .malformedResponse
            }
            if size == 0 {
                return body
            }
            let chunkStart = lineEnd.upperBound
            guard let chunkEnd = data.index(chunkStart, offsetBy: size, limitedBy: data.endIndex) else {
                throw .malformedResponse
            }
            body.append(data[chunkStart..<chunkEnd])
            guard let nextCursor = data.index(chunkEnd, offsetBy: lineTerminator.count, limitedBy: data.endIndex) else {
                throw .malformedResponse
            }
            cursor = nextCursor
        }
    }
}
