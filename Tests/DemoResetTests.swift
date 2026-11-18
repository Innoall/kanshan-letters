import XCTest
@testable import KanshanCore

/// Explicit gates keep reset races deterministic without network calls or sleeps.
private actor ResetService: CompanionService {
    nonisolated let isOffline = false
    private var replies: [String: CheckedContinuation<CompanionReply, Error>] = [:]
    private var replyWaiters: [String: CheckedContinuation<Void, Never>] = [:]
    private var probe: CheckedContinuation<CompanionConnectionCheck, Error>?
    private var probeWaiter: CheckedContinuation<Void, Never>?
    private var letterDraft: CheckedContinuation<CompanionLetterDraft, Error>?
    private var letterWaiter: CheckedContinuation<Void, Never>?

    func reply(to text: String, history: [ChatMessage], displayName: String) async throws -> CompanionReply {
        try await withCheckedThrowingContinuation { continuation in
            replies[text] = continuation
            replyWaiters.removeValue(forKey: text)?.resume()
        }
    }
    func waitForReply(_ text: String) async {
        if replies[text] != nil { return }
        await withCheckedContinuation { replyWaiters[text] = $0 }
    }
    func resolveReply(_ text: String, failure: HTTPCompanionService.ServiceError? = nil) {
        let continuation = replies.removeValue(forKey: text)!
        if let failure { continuation.resume(throwing: failure) }
        else {
            continuation.resume(returning: CompanionReply(text: "旧会话的回复", suggestedDestinationID: "reality", travelQuestion: "旧会话的问题", isOffline: false))
        }
    }
    func checkConnection() async throws -> CompanionConnectionCheck {
        try await withCheckedThrowingContinuation { continuation in
            probe = continuation
            probeWaiter?.resume(); probeWaiter = nil
        }
    }
    func waitForProbe() async {
        if probe != nil { return }
        await withCheckedContinuation { probeWaiter = $0 }
    }
    func resolveProbe() { probe?.resume(returning: .serverReady); probe = nil }
    func letter(for destination: Destination, question: String, displayName: String) async throws -> CompanionLetterDraft {
        try await withCheckedThrowingContinuation { continuation in
            letterDraft = continuation
            letterWaiter?.resume(); letterWaiter = nil
        }
    }
    func waitForLetter() async {
        if letterDraft != nil { return }
        await withCheckedContinuation { letterWaiter = $0 }
    }
    func resolveLetter() {
        letterDraft?.resume(returning: CompanionLetterDraft(text: "旧旅程迟到的信", isOffline: false))
        letterDraft = nil
    }
}

final class DemoResetTests: XCTestCase {
    private func file() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("DemoReset-\(UUID().uuidString)/home.json")
    }

    @MainActor
    func testResetRestoresFreshInstallAndPersistsOnboarding() {
        let url = file()
        let now = Date(timeIntervalSince1970: 1_800_100_000)
        let store = AppStore(storageURL: url, service: OfflineCompanionService(), now: { now }, restoreJourney: false)
        store.completeOnboarding(name: "旧名字")
        store.checkIn()
        store.feed("rice")
        store.claimTask("feed")
        store.answerCommunityQuestion("旧回答")
        store.equip("blue_hat")
        store.markRead(store.letters[0].id)
        store.leaveMessage("旧留言")
        store.travelPlans = ["旧问题"]
        store.visitedDestinationIDs = ["dali"]
        store.forceNight = true
        store.hapticsEnabled = false
        store.soundEnabled = true
        store.suggestedDestinationID = "reality"
        store.pendingTravelQuestion = "旧问题"
        store.presentedSheet = .settings
        store.startJourney(destinationID: "dali")

        store.resetForDemo()
        assertFresh(store, joinedAt: now)
        let restored = AppStore(storageURL: url, service: OfflineCompanionService(), now: { now }, restoreJourney: false)
        assertFresh(restored, joinedAt: now)
        store.completeOnboarding(name: "新名字")
        XCTAssertTrue(store.profile.onboardingCompleted)
        XCTAssertEqual(store.displayName, "新名字")
        XCTAssertEqual(store.messages.count, 1)
        XCTAssertTrue(store.messages[0].text.contains("新名字"))
    }

    @MainActor
    private func assertFresh(_ store: AppStore, joinedAt: Date, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertFalse(store.profile.onboardingCompleted, file: file, line: line)
        XCTAssertEqual(store.profile.name, "", file: file, line: line)
        XCTAssertEqual(store.profile.joinedAt, joinedAt, file: file, line: line)
        XCTAssertEqual(store.snowflakes, 120, file: file, line: line)
        XCTAssertEqual(store.inventory, ["rice": 2, "pine_nuts": 3, "cocoa": 1, "red_scarf": 1, "blue_hat": 1, "bell": 1], file: file, line: line)
        XCTAssertNil(store.equippedItemID, file: file, line: line)
        XCTAssertNil(store.journey, file: file, line: line)
        XCTAssertEqual(store.letters.count, 1, file: file, line: line)
        XCTAssertEqual(store.letters.first?.destinationID, "home", file: file, line: line)
        XCTAssertEqual(store.unreadCount, 1, file: file, line: line)
        XCTAssertTrue(store.messages.isEmpty, file: file, line: line)
        XCTAssertTrue(store.travelPlans.isEmpty, file: file, line: line)
        XCTAssertTrue(store.visitedDestinationIDs.isEmpty, file: file, line: line)
        XCTAssertTrue(store.checkedInDays.isEmpty, file: file, line: line)
        XCTAssertTrue(store.completedTaskIDs.isEmpty, file: file, line: line)
        XCTAssertTrue(store.claimedTaskIDs.isEmpty, file: file, line: line)
        XCTAssertTrue(store.savedAnswers.isEmpty, file: file, line: line)
        XCTAssertNil(store.quietDayKey, file: file, line: line)
        XCTAssertFalse(store.isDestinationUnlocked("swiss"), file: file, line: line)
        XCTAssertNil(store.forceNight, file: file, line: line)
        XCTAssertTrue(store.hapticsEnabled, file: file, line: line)
        XCTAssertFalse(store.soundEnabled, file: file, line: line)
        XCTAssertNil(store.toast, file: file, line: line)
        XCTAssertNil(store.presentedSheet, file: file, line: line)
        XCTAssertNil(store.homeSpeech, file: file, line: line)
        XCTAssertNil(store.lastFedItemID, file: file, line: line)
        XCTAssertNil(store.suggestedDestinationID, file: file, line: line)
        XCTAssertNil(store.pendingTravelQuestion, file: file, line: line)
        XCTAssertEqual(store.petReaction, .idle, file: file, line: line)
        XCTAssertFalse(store.isReplying, file: file, line: line)
        XCTAssertFalse(store.isCompletingJourney, file: file, line: line)
        XCTAssertNil(store.companionIssue, file: file, line: line)
    }

    @MainActor
    func testLateChatSuccessAndFailureCannotReviveResetProgress() async {
        let failures: [HTTPCompanionService.ServiceError?] = [nil, .quotaExceeded]
        for failure in failures {
            let service = ResetService()
            let store = AppStore(storageURL: file(), service: service, restoreJourney: false)
            let oldReply = Task { await store.sendMessage("旧消息") }
            await service.waitForReply("旧消息")
            store.resetForDemo()
            await service.resolveReply("旧消息", failure: failure)
            await oldReply.value
            XCTAssertTrue(store.messages.isEmpty)
            XCTAssertTrue(store.travelPlans.isEmpty)
            XCTAssertNil(store.suggestedDestinationID)
            XCTAssertNil(store.pendingTravelQuestion)
            XCTAssertNil(store.companionIssue)
            XCTAssertNil(store.toast)
            XCTAssertEqual(store.companionConnectionState, .notChecked)
        }
    }

    @MainActor
    func testOldChatDeferCannotClearNewChatBusyState() async {
        let service = ResetService()
        let store = AppStore(storageURL: file(), service: service, restoreJourney: false)
        let oldReply = Task { await store.sendMessage("旧消息") }
        await service.waitForReply("旧消息")
        store.resetForDemo()
        store.completeOnboarding(name: "新山友")
        let newReply = Task { await store.sendMessage("新消息") }
        await service.waitForReply("新消息")
        await service.resolveReply("旧消息")
        await oldReply.value
        XCTAssertTrue(store.isReplying)
        XCTAssertEqual(store.messages.map(\.text).filter { $0 == "旧会话的回复" }.count, 0)
        await service.resolveReply("新消息")
        await newReply.value
        XCTAssertFalse(store.isReplying)
        XCTAssertEqual(store.messages.count, 3)
    }

    @MainActor
    func testLateConnectionProbeCannotChangeResetConnectionState() async {
        let service = ResetService()
        let store = AppStore(storageURL: file(), service: service, restoreJourney: false)
        let oldProbe = Task { await store.checkCompanionConnection() }
        await service.waitForProbe()
        store.resetForDemo()
        await service.resolveProbe()
        await oldProbe.value
        XCTAssertEqual(store.companionConnectionState, .notChecked)
        XCTAssertNil(store.companionIssue)
    }

    @MainActor
    func testLateJourneyLetterCannotReturnAfterReset() async {
        let service = ResetService()
        let now = Date()
        let store = AppStore(storageURL: file(), service: service, now: { now }, restoreJourney: false)
        store.startJourney(destinationID: "kamakura")
        store.finishJourneyIfNeeded(now: now.addingTimeInterval(1_801))
        await service.waitForLetter()
        // The waiter enters waitForJourneyCompletion before this actor turn resumes,
        // retaining the old task even though reset clears the store's task handle.
        var oldCompletion: Task<Void, Never>!
        await withCheckedContinuation { (started: CheckedContinuation<Void, Never>) in
            oldCompletion = Task { @MainActor in
                started.resume()
                await store.waitForJourneyCompletion()
            }
        }
        store.resetForDemo()
        await service.resolveLetter()
        await oldCompletion.value
        XCTAssertEqual(store.letters.count, 1)
        XCTAssertEqual(store.letters[0].destinationID, "home")
        XCTAssertNil(store.inventory["tie_dye"])
        XCTAssertTrue(store.visitedDestinationIDs.isEmpty)
        XCTAssertNil(store.journey)
        XCTAssertFalse(store.isCompletingJourney)
        XCTAssertEqual(store.companionConnectionState, .notChecked)
        XCTAssertNil(store.toast)
    }
}
