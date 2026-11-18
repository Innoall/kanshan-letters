import XCTest
@testable import KanshanCore

private actor ConnectionStub: CompanionService {
    nonisolated let isOffline = false
    var failure: HTTPCompanionService.ServiceError?
    func setFailure(_ value: HTTPCompanionService.ServiceError?) { failure = value }
    func checkConnection() async throws -> CompanionConnectionCheck { .serverReady }
    func reply(to text: String, history: [ChatMessage], displayName: String) async throws -> CompanionReply {
        if let failure { throw failure }
        return CompanionReply(text: "我在听，慢慢说。", isOffline: false)
    }
    func letter(for destination: Destination, question: String, displayName: String) async throws -> CompanionLetterDraft {
        CompanionLetterDraft(text: "路上好好看了风景。", isOffline: false)
    }
}

final class ConnectionStoreTests: XCTestCase {
    @MainActor
    private func makeStore(_ service: any CompanionService) -> AppStore {
        AppStore(storageURL: FileManager.default.temporaryDirectory.appendingPathComponent("ConnectionTests-\(UUID().uuidString)/home.json"), service: service, restoreJourney: false)
    }

    @MainActor
    func testLocalWelcomeDoesNotDecideCurrentConnection() async {
        let store = makeStore(ConnectionStub())
        store.completeOnboarding(name: "山友")
        XCTAssertTrue(store.messages[0].isOffline)
        await store.checkCompanionConnection()
        XCTAssertEqual(store.companionConnectionState, .serviceReady)
        XCTAssertEqual(store.companionStatusText, "服务已连接")
        XCTAssertFalse(store.companionNeedsAttention)
    }

    @MainActor
    func testProxyProbeDoesNotEraseQuotaFailureAndSuccessfulReplyRecovers() async {
        let service = ConnectionStub()
        let store = makeStore(service)
        await service.setFailure(.quotaExceeded)
        await store.sendMessage("这件事情我想继续说一说")
        XCTAssertTrue(store.messages.last?.isOffline == true)
        XCTAssertEqual(store.companionIssue, .quotaExceeded)
        await store.checkCompanionConnection()
        XCTAssertEqual(store.companionIssue, .quotaExceeded)
        XCTAssertEqual(store.companionStatusText, "AI 额度暂不可用")
        await service.setFailure(nil)
        await store.sendMessage("接着刚才的话题聊聊")
        XCTAssertNil(store.companionIssue)
        XCTAssertFalse(store.messages.last!.isOffline)
        XCTAssertEqual(store.companionStatusText, "服务已连接")
    }

    @MainActor
    func testConnectionProbeCanClearRecoveredNetworkFailure() async {
        let service = ConnectionStub()
        let store = makeStore(service)
        await service.setFailure(.networkUnavailable)
        await store.sendMessage("你好")
        XCTAssertEqual(store.companionConnectionState, .unavailable)
        await store.checkCompanionConnection()
        XCTAssertNil(store.companionIssue)
        XCTAssertEqual(store.companionConnectionState, .serviceReady)
    }
}
