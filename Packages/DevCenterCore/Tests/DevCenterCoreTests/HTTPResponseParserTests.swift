import Foundation
import Testing

@testable import DevCenterCore

struct HTTPResponseParserTests {
    @Test func decodesRealChunkedDockerResponse() throws {
        let response = try HTTPResponseParser.parse(try Fixture.data("chunked-containers.http"))
        #expect(response.statusCode == 200)
        #expect(response.headers["transfer-encoding"] == "chunked")
        #expect(response.body == (try Fixture.data("containers.json")))
    }

    @Test func honorsContentLength() throws {
        let raw = Data("HTTP/1.1 404 Not Found\r\nContent-Length: 5\r\n\r\nhello-extra".utf8)
        let response = try HTTPResponseParser.parse(raw)
        #expect(response.statusCode == 404)
        #expect(response.body == Data("hello".utf8))
        #expect(!response.isSuccess)
    }

    @Test func noContentHasEmptyBody() throws {
        let response = try HTTPResponseParser.parse(Data("HTTP/1.1 204 No Content\r\n\r\n".utf8))
        #expect(response.statusCode == 204)
        #expect(response.body.isEmpty)
    }

    @Test func missingHeaderTerminatorIsMalformed() {
        #expect(throws: SocketHTTPError.malformedResponse) {
            try HTTPResponseParser.parse(Data("HTTP/1.1 200 OK\r\n".utf8))
        }
    }

    @Test func truncatedChunkIsMalformed() {
        let raw = Data("HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\nff\r\nshort".utf8)
        #expect(throws: SocketHTTPError.malformedResponse) {
            try HTTPResponseParser.parse(raw)
        }
    }
}
