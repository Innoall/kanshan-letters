import Foundation
import XCTest
@testable import KanshanCore

/// Every request is intercepted by URLProtocol; no real host or API is contacted.
final class CompanionTransportTests: XCTestCase {
    func testDevelopmentBearerIsSeparateFromModelKeysAndAbsentWithoutToken() async throws {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [CompanionProtocolStub.self]
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }
        CompanionProtocolStub.clear()
        let base = URL(string: "http://192.168.1.20:8787")!
        let token = "mock-development-proxy-token-only"
        let service = HTTPCompanionService(baseURL: base, developmentToken: token, session: session)
        let history = [ChatMessage(speaker: .user, text: "今天还不错")]
        let reply = try await service.reply(to: "今天还不错", history: history, displayName: "小林")
        XCTAssertEqual(reply.text, "今天有什么开心的小事呀？")
        XCTAssertFalse(reply.isOffline)

        let noTokenService = HTTPCompanionService(baseURL: URL(string: "http://localhost:8787")!, session: session)
        _ = try await noTokenService.reply(to: "今天还不错", history: history, displayName: "小林")
        let requests = CompanionProtocolStub.requests()
        XCTAssertEqual(requests.count, 2)
        XCTAssertEqual(requests[0].url?.path, "/v1/chat")
        XCTAssertEqual(requests[0].httpMethod, "POST")
        XCTAssertEqual(requests[0].value(forHTTPHeaderField: "Content-Type"), "application/json")
        #if DEBUG
        XCTAssertEqual(requests[0].value(forHTTPHeaderField: "Authorization"), "Bearer \(token)")
        #else
        XCTAssertNil(requests[0].value(forHTTPHeaderField: "Authorization"))
        #endif
        XCTAssertNil(requests[1].value(forHTTPHeaderField: "Authorization"))
        XCTAssertNil(requests[0].value(forHTTPHeaderField: "X-Request-Timestamp"))
        let body = try XCTUnwrap(requests[0].httpBody)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
        XCTAssertEqual(json["displayName"] as? String, "小林")
        XCTAssertNil(json["model"])
        XCTAssertFalse(String(decoding: body, as: UTF8.self).contains(token))
    }

    func testFactoryOnlyAllowsPrivateHTTPDevelopmentWithATokenAndNeverInRelease() {
        let developmentEnvironment = [
            "KANSHAN_API_BASE_URL": "http://192.168.1.20:8787",
            "KANSHAN_DEVELOPMENT_TOKEN": "mock-development-proxy-token-only"
        ]
        let service = CompanionServiceFactory.make(environment: developmentEnvironment, infoDictionary: [:])
        #if DEBUG
        XCTAssertFalse(service.isOffline)
        let infoService = CompanionServiceFactory.make(environment: [:], infoDictionary: [
            "KanshanAPIBaseURL": "http://10.0.0.20:8787",
            "KanshanDevelopmentToken": "mock-development-proxy-token-only"
        ])
        XCTAssertFalse(infoService.isOffline)
        #else
        XCTAssertTrue(service.isOffline)
        #endif
        XCTAssertTrue(CompanionServiceFactory.make(environment: ["KANSHAN_API_BASE_URL": "http://192.168.1.20:8787"], infoDictionary: [:]).isOffline)
        XCTAssertTrue(CompanionServiceFactory.make(environment: ["KANSHAN_API_BASE_URL": "http://public.example:8787", "KANSHAN_DEVELOPMENT_TOKEN": "mock-token"], infoDictionary: [:]).isOffline)
        XCTAssertFalse(CompanionServiceFactory.make(environment: ["KANSHAN_API_BASE_URL": "http://localhost:8787"], infoDictionary: [:]).isOffline)
        XCTAssertFalse(CompanionServiceFactory.make(environment: ["KANSHAN_API_BASE_URL": "https://api.example"], infoDictionary: [:]).isOffline)
        XCTAssertTrue(CompanionServiceFactory.make(environment: ["KANSHAN_API_BASE_URL": "https://user:secret@api.example"], infoDictionary: [:]).isOffline)
    }

    func testConnectionProbeAuthenticatesWithoutGeneratingOrSendingChat() async throws {
        let session = stubSession()
        defer { session.invalidateAndCancel() }
        CompanionProtocolStub.clear()
        let token = "mock-development-proxy-token-only"
        let service = HTTPCompanionService(baseURL: URL(string: "https://connection-ready.example")!, developmentToken: token, session: session)
        let result = try await service.checkConnection()
        XCTAssertEqual(result, .serverReady)
        let request = try XCTUnwrap(CompanionProtocolStub.requests().last)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/v1/connection")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.timeoutInterval, 8)
        #if DEBUG
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer \(token)")
        #else
        XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
        #endif
        let offline = try await OfflineCompanionService().checkConnection()
        XCTAssertEqual(offline, .offline)
        let unsupported = try await UnverifiedProbeService().checkConnection()
        XCTAssertEqual(unsupported, .unverified)
    }

    func testConnectionProbeRequiresValidConfigurationAndResponse() async throws {
        let session = stubSession()
        defer { session.invalidateAndCancel() }
        let missing = HTTPCompanionService(baseURL: URL(string: "https://model-missing.example")!, session: session)
        let missingResult = try await missing.checkConnection()
        XCTAssertEqual(missingResult, .modelNotConfigured)
        for host in ["invalid-health", "malformed-health"] {
            do {
                _ = try await HTTPCompanionService(baseURL: URL(string: "https://\(host).example")!, session: session).checkConnection()
                XCTFail("Invalid connection data must not look online")
            } catch let error as HTTPCompanionService.ServiceError {
                XCTAssertEqual(error, .invalidResponse)
            }
        }
    }

    func testServiceErrorsDistinguishAuthorizationQuotaRateLimitAndTimeout() async throws {
        let session = stubSession()
        defer { session.invalidateAndCancel() }
        let cases: [(String, HTTPCompanionService.ServiceError)] = [
            ("local-auth", .unauthorized),
            ("upstream-auth", .upstreamUnauthorized),
            ("model-quota", .quotaExceeded),
            ("search-quota", .quotaExceeded),
            ("upstream-rate", .rateLimited),
            ("unknown-rate", .rateLimited),
            ("upstream-timeout", .timedOut),
            ("upstream-down", .upstreamUnavailable),
            ("not-configured", .modelNotConfigured),
            ("knowledge-down", .knowledgeUnavailable),
            ("unknown-error", .failed(502))
        ]
        for (host, expected) in cases {
            let service = HTTPCompanionService(baseURL: URL(string: "https://\(host).example")!, session: session)
            do {
                _ = try await service.reply(to: "你好", history: [ChatMessage(speaker: .user, text: "你好")], displayName: "小林")
                XCTFail("Expected error for \(host)")
            } catch let error as HTTPCompanionService.ServiceError {
                XCTAssertEqual(error, expected, host)
                XCTAssertFalse(error.localizedDescription.contains("mock-sensitive"), "Upstream text must not reach the user")
            }
        }
    }

    func testTransportFailureAndCancellationHaveDifferentRecovery() async throws {
        let session = stubSession()
        defer { session.invalidateAndCancel() }
        let cases: [(String, HTTPCompanionService.ServiceError)] = [
            ("network-down", .networkUnavailable),
            ("network-timeout", .timedOut),
            ("network-restricted", .connectionRestricted)
        ]
        for (host, expected) in cases {
            do {
                _ = try await HTTPCompanionService(baseURL: URL(string: "https://\(host).example")!, session: session).checkConnection()
                XCTFail("Expected transport error")
            } catch let error as HTTPCompanionService.ServiceError {
                XCTAssertEqual(error, expected)
            }
        }
        do {
            _ = try await HTTPCompanionService(baseURL: URL(string: "https://network-cancelled.example")!, session: session).checkConnection()
            XCTFail("Cancellation must remain cancellation")
        } catch {
            XCTAssertTrue(error is CancellationError)
        }
    }

    private func stubSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [CompanionProtocolStub.self]
        return URLSession(configuration: configuration)
    }
}

private struct UnverifiedProbeService: CompanionService {
    var isOffline: Bool { false }
    func reply(to text: String, history: [ChatMessage], displayName: String) async throws -> CompanionReply {
        CompanionReply(text: "测试回复")
    }
    func letter(for destination: Destination, question: String, displayName: String) async throws -> CompanionLetterDraft {
        CompanionLetterDraft(text: "测试来信")
    }
}

private final class CompanionProtocolStub: URLProtocol {
    private static let lock = NSLock()
    private static var captured: [URLRequest] = []
    static func clear() { lock.lock(); defer { lock.unlock() }; captured = [] }
    static func requests() -> [URLRequest] { lock.lock(); defer { lock.unlock() }; return captured }
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        // URLSession may move a request body into a stream before URLProtocol sees it.
        var recorded = request
        if recorded.httpBody == nil, let stream = recorded.httpBodyStream {
            stream.open()
            defer { stream.close() }
            var data = Data()
            let buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: 1024)
            defer { buffer.deallocate() }
            while stream.hasBytesAvailable {
                let count = stream.read(buffer, maxLength: 1024)
                guard count > 0 else { break }
                data.append(buffer, count: count)
            }
            recorded.httpBody = data
        }
        Self.lock.lock()
        Self.captured.append(recorded)
        Self.lock.unlock()
        let host = request.url!.host!
        let failures: [String: URLError.Code] = [
            "network-down.example": .notConnectedToInternet,
            "network-timeout.example": .timedOut,
            "network-restricted.example": .appTransportSecurityRequiresSecureConnection,
            "network-cancelled.example": .cancelled
        ]
        if let code = failures[host] {
            client?.urlProtocol(self, didFailWithError: URLError(code))
            return
        }
        let errors: [String: (Int, String)] = [
            "local-auth.example": (401, "UNAUTHORIZED"),
            "upstream-auth.example": (502, "UPSTREAM_UNAUTHORIZED"),
            "model-quota.example": (503, "MODEL_QUOTA_EXHAUSTED"),
            "search-quota.example": (503, "UPSTREAM_QUOTA_EXHAUSTED"),
            "upstream-rate.example": (429, "UPSTREAM_RATE_LIMITED"),
            "unknown-rate.example": (429, "UNKNOWN"),
            "upstream-timeout.example": (504, "UPSTREAM_TIMEOUT"),
            "upstream-down.example": (502, "UPSTREAM_UNAVAILABLE"),
            "not-configured.example": (503, "MODEL_NOT_CONFIGURED"),
            "knowledge-down.example": (502, "KNOWLEDGE_UNAVAILABLE"),
            "unknown-error.example": (502, "mock-sensitive-code")
        ]
        let status: Int
        let data: Data
        if let (errorStatus, code) = errors[host] {
            status = errorStatus
            data = try! JSONSerialization.data(withJSONObject: ["error": ["code": code, "message": "mock-sensitive-upstream-token"]])
        } else if request.url!.path == "/v1/connection" {
            status = 200
            switch host {
            case "model-missing.example": data = Data(#"{"status":"ok","modelConfigured":false}"#.utf8)
            case "invalid-health.example": data = Data(#"{"status":"not-ready","modelConfigured":true}"#.utf8)
            case "malformed-health.example": data = Data(#"{"status":"ok","modelConfigured":"true"}"#.utf8)
            default: data = Data(#"{"status":"ok","modelConfigured":true}"#.utf8)
            }
        } else {
            status = 200
            data = Data(#"{"text":"今天有什么开心的小事呀？","isOffline":false}"#.utf8)
        }
        let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: ["Content-Type": "application/json"])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}
