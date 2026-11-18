import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

struct CompanionLetterDraft: Codable {
    let text: String
    var sourceTitle: String? = nil
    var sourceURL: String? = nil
    var sourceExcerpt: String? = nil
    var isOffline = true
    var presetKind: String? = nil
}

protocol CompanionService: Sendable {
    var isOffline: Bool { get }
    func checkConnection() async throws -> CompanionConnectionCheck
    func reply(to text: String, history: [ChatMessage], displayName: String) async throws -> CompanionReply
    func letter(for destination: Destination, question: String, displayName: String) async throws -> CompanionLetterDraft
}

/// A successful probe confirms the app service and its configuration, not an AI generation.
enum CompanionConnectionCheck: Equatable, Sendable {
    case offline, serverReady, modelNotConfigured, unverified
}

extension CompanionService {
    // Custom services and test doubles need not implement a network probe.
    func checkConnection() async throws -> CompanionConnectionCheck { .unverified }
}

struct OfflineCompanionService: CompanionService {
    var isOffline: Bool { true }
    func checkConnection() async throws -> CompanionConnectionCheck { .offline }

    func reply(to text: String, history: [ChatMessage], displayName: String) async throws -> CompanionReply {
        if let preset = CharacterContent.reply(to: text) { return preset }
        if text.contains("面试") || text.contains("工作") || text.contains("租房") {
            return CompanionReply(text: "听见啦。要不要让我去现实生存小镇走走，带一封小信回来？", suggestedDestinationID: "reality", travelQuestion: text)
        }
        if ["睡", "熬夜", "失眠", "累"].contains(where: text.contains) {
            return CompanionReply(text: "今天辛苦了。先在小屋坐一会儿？也可以让我去身心健康小镇走走。", suggestedDestinationID: "rhythm", travelQuestion: text)
        }
        if ["难过", "焦虑", "孤单", "不开心", "压力", "烦"].contains(where: text.contains) {
            return CompanionReply(text: "嗯，我在听。不用急着让自己好起来，你愿意的话，再和我说一点。", suggestedDestinationID: "emotion", travelQuestion: text)
        }
        if ["去哪", "旅行", "周末", "好吃", "出去"].contains(where: text.contains) {
            return CompanionReply(text: "我也有点好奇。要不去文化探索小镇走走，给平常的一天添一点新鲜？", suggestedDestinationID: "explore", travelQuestion: text)
        }
        if ["你好", "嗨", "在吗", "哈喽"].contains(where: text.contains) {
            return CompanionReply(text: "在呀，\(displayName)。炉子暖着，小屋也给你留着位置。")
        }
        if ["谢谢", "喜欢", "爱你", "可爱"].contains(where: text.contains) {
            return CompanionReply(text: "嘿嘿，我把这句话偷偷收进口袋啦。今天也想陪你待一会儿。")
        }
        if text.contains("？") || text.contains("?") || ["怎么", "为什么", "知道"].contains(where: text.contains) {
            return CompanionReply(text: "这个我还不太懂……下次出门我帮你去问问！", travelQuestion: text)
        }
        let options = [
            "嗯嗯，我记住啦。你愿意分享这些小事，我很开心。",
            "今天的故事，我有认真听。先陪你坐一会儿，好吗？",
            "不着急，慢慢说。我一边烤着爪爪，一边听你讲。"
        ]
        return CompanionReply(text: options[history.filter { $0.speaker == .user }.count % options.count])
    }

    func letter(for destination: Destination, question: String, displayName: String) async throws -> CompanionLetterDraft {
        if let preset = CharacterContent.presetLetter(for: destination, question: question, displayName: displayName) { return preset }
        return CompanionLetterDraft(text: "\(displayName)：\n\n\(destination.story)\n\n—— 一直惦记你的看山", isOffline: true)
    }
}

struct HTTPCompanionService: CompanionService {
    let baseURL: URL
    private let session: URLSession
    #if DEBUG
    private let developmentToken: String?
    #endif
    var isOffline: Bool { false }

    /// The token authorizes a temporary development proxy, never a model provider.
    /// Release builds do not retain or send this shared development credential.
    init(baseURL: URL, developmentToken: String? = nil, session: URLSession = .shared) {
        self.baseURL = baseURL
        self.session = session
        #if DEBUG
        self.developmentToken = Self.validDevelopmentToken(developmentToken)
        #endif
    }

    #if DEBUG
    static func validDevelopmentToken(_ value: String?) -> String? {
        guard let value else { return nil }
        let token = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !token.isEmpty, token.count <= 4096, !token.contains("$("),
              !token.contains("\r"), !token.contains("\n"), !token.contains("\0") else { return nil }
        return token
    }
    #endif

    private struct ChatPayload: Encodable {
        struct Message: Encodable { let role: String; let content: String }
        let messages: [Message]
        let displayName: String
    }
    private struct LetterPayload: Encodable {
        let destinationID: String
        let question: String
        let displayName: String
    }
    enum ServiceError: LocalizedError, Equatable {
        case networkUnavailable, timedOut, connectionRestricted
        case unauthorized, upstreamUnauthorized, modelNotConfigured
        case quotaExceeded, rateLimited, upstreamUnavailable, knowledgeUnavailable
        case invalidResponse, failed(Int)
        var errorDescription: String? {
            switch self {
            case .networkUnavailable: "暂时连不上看山的服务，请检查网络和本地网络权限"
            case .timedOut: "看山的连接有点慢，稍后可以再试一次"
            case .connectionRestricted: "当前连接受到系统限制，请更新体验版后再试"
            case .unauthorized: "看山服务的访问授权需要更新"
            case .upstreamUnauthorized: "模型服务的授权需要更新"
            case .modelNotConfigured: "看山的在线模型还没有配置好"
            case .quotaExceeded: "模型或资料服务当前可用额度不足，请确认对应账号的余额与授权"
            case .rateLimited: "看山的服务有些忙，稍等一会儿再试试"
            case .upstreamUnavailable: "模型服务暂时没有回应，稍后可以再试一次"
            case .knowledgeUnavailable: "这次还没找到可靠的出处，稍后再问问"
            case .invalidResponse: "看山的服务返回了无法读取的内容"
            case .failed: "这次连接没有完成，稍后可以再试一次"
            }
        }
    }

    func checkConnection() async throws -> CompanionConnectionCheck {
        struct ConnectionResponse: Decodable {
            let status: String
            let modelConfigured: Bool
        }
        var request = makeRequest(path: "v1/connection", method: "GET")
        request.timeoutInterval = 8
        let result: ConnectionResponse = try await send(request)
        guard result.status == "ok" else { throw ServiceError.invalidResponse }
        return result.modelConfigured ? .serverReady : .modelNotConfigured
    }

    func reply(to text: String, history: [ChatMessage], displayName: String) async throws -> CompanionReply {
        let messages = history.suffix(12).map { ChatPayload.Message(role: $0.speaker == .user ? "user" : "assistant", content: $0.text) }
        return try await post("chat", body: ChatPayload(messages: messages, displayName: displayName))
    }

    func letter(for destination: Destination, question: String, displayName: String) async throws -> CompanionLetterDraft {
        try await post("letters", body: LetterPayload(destinationID: destination.id, question: question, displayName: displayName))
    }

    private func post<Body: Encodable, Response: Decodable>(_ endpoint: String, body: Body) async throws -> Response {
        var request = makeRequest(path: "v1/\(endpoint)", method: "POST")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(body)
        return try await send(request)
    }

    private func makeRequest(path: String, method: String) -> URLRequest {
        var request = URLRequest(url: baseURL.appendingPathComponent(path))
        request.httpMethod = method
        request.timeoutInterval = 25
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        #if DEBUG
        if let developmentToken {
            request.setValue("Bearer \(developmentToken)", forHTTPHeaderField: "Authorization")
        }
        #endif
        return request
    }

    private func send<Response: Decodable>(_ request: URLRequest) async throws -> Response {
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch let error as URLError {
            switch error.code {
            case .cancelled: throw CancellationError()
            case .timedOut: throw ServiceError.timedOut
            case .appTransportSecurityRequiresSecureConnection: throw ServiceError.connectionRestricted
            default: throw ServiceError.networkUnavailable
            }
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw ServiceError.networkUnavailable
        }
        guard let response = response as? HTTPURLResponse else { throw ServiceError.invalidResponse }
        guard (200...299).contains(response.statusCode) else {
            throw Self.serviceError(status: response.statusCode, data: data)
        }
        do { return try JSONDecoder().decode(Response.self, from: data) }
        catch { throw ServiceError.invalidResponse }
    }

    private static func serviceError(status: Int, data: Data) -> ServiceError {
        struct ErrorEnvelope: Decodable {
            struct Detail: Decodable { let code: String }
            let error: Detail
        }
        // Codes are an app-service contract. Never show arbitrary upstream message text.
        let code = (try? JSONDecoder().decode(ErrorEnvelope.self, from: data))?.error.code
        if status == 401 || status == 403 { return .unauthorized }
        switch code {
        case "MODEL_NOT_CONFIGURED": return .modelNotConfigured
        case "MODEL_QUOTA_EXHAUSTED", "UPSTREAM_QUOTA_EXHAUSTED": return .quotaExceeded
        case "UPSTREAM_UNAUTHORIZED": return .upstreamUnauthorized
        case "UPSTREAM_RATE_LIMITED": return .rateLimited
        case "UPSTREAM_UNAVAILABLE": return .upstreamUnavailable
        case "UPSTREAM_TIMEOUT": return .timedOut
        case "KNOWLEDGE_UNAVAILABLE": return .knowledgeUnavailable
        default:
            // Status alone cannot distinguish balance exhaustion from rate limiting.
            if status == 429 { return .rateLimited }
            if status == 504 { return .timedOut }
            return .failed(status)
        }
    }
}

enum CompanionServiceFactory {
    static func make(
        environment: [String: String] = ProcessInfo.processInfo.environment,
        infoDictionary: [String: Any]? = nil
    ) -> any CompanionService {
        func configuredValue(_ key: String) -> String? {
            if let infoDictionary { return infoDictionary[key] as? String }
            return Bundle.main.object(forInfoDictionaryKey: key) as? String
        }
        let value = environment["KANSHAN_API_BASE_URL"]
            ?? configuredValue("KanshanAPIBaseURL")
        guard let value, let url = URL(string: value), let scheme = url.scheme,
              let host = url.host, url.user == nil, url.password == nil else {
            return OfflineCompanionService()
        }
        let normalizedHost = host.trimmingCharacters(in: CharacterSet(charactersIn: "[]")).lowercased()
        var allowsHTTP = ["localhost", "127.0.0.1", "::1"].contains(normalizedHost)
        var developmentToken: String? = nil
        #if DEBUG
        developmentToken = HTTPCompanionService.validDevelopmentToken(
            environment["KANSHAN_DEVELOPMENT_TOKEN"]
                ?? configuredValue("KanshanDevelopmentToken")
        )
        if developmentToken != nil && isPrivateDevelopmentHost(normalizedHost) {
            allowsHTTP = true
        }
        #endif
        guard scheme == "https" || (scheme == "http" && allowsHTTP) else {
            return OfflineCompanionService()
        }
        return HTTPCompanionService(baseURL: url, developmentToken: developmentToken)
    }

    #if DEBUG
    private static func isPrivateDevelopmentHost(_ host: String) -> Bool {
        if host.hasSuffix(".local") && host.count > ".local".count { return true }
        let components = host.split(separator: ".", omittingEmptySubsequences: false)
        guard components.count == 4 else { return false }
        let bytes = components.compactMap { part -> Int? in
            guard !part.isEmpty, part.allSatisfy({ $0.isASCII && $0.isNumber }),
                  let byte = Int(part), (0...255).contains(byte) else { return nil }
            return byte
        }
        guard bytes.count == 4 else { return false }
        return bytes[0] == 10 || (bytes[0] == 172 && (16...31).contains(bytes[1]))
            || (bytes[0] == 192 && bytes[1] == 168)
    }
    #endif
}
