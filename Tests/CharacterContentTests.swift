import XCTest
@testable import KanshanCore

private actor CharacterNetworkStub: CompanionService {
    nonisolated let isOffline = false
    var requests = 0
    func count() -> Int { requests }
    func reply(to text: String, history: [ChatMessage], displayName: String) async throws -> CompanionReply {
        requests += 1
        throw HTTPCompanionService.ServiceError.quotaExceeded
    }
    func letter(for destination: Destination, question: String, displayName: String) async throws -> CompanionLetterDraft {
        requests += 1
        throw HTTPCompanionService.ServiceError.quotaExceeded
    }
}

final class CharacterContentTests: XCTestCase {
    private func file() -> URL { FileManager.default.temporaryDirectory.appendingPathComponent("CharacterTests-\(UUID().uuidString)/home.json") }

    func testSelfReportedStatesUseMatchingDestinationsWithoutInventingSensors() {
        let expected: [(String, String?)] = [
            ("今天只睡了4小时", "rhythm"),
            ("最近连续两天凌晨1点后还没睡", "rhythm"),
            ("今天快18点还不到200步", "explore"),
            ("今天走了8000多步", nil),
            ("外面下雨了", nil),
            ("今天比昨天冷了6度", nil),
            ("后天要面试有点紧张", "reality"),
            ("明天考试有点焦虑", "reality"),
            ("今天有点难过和孤单", nil)
        ]
        for (text, destination) in expected {
            let reply = CharacterContent.reply(to: text)
            XCTAssertNotNil(reply, text)
            XCTAssertEqual(reply?.suggestedDestinationID, destination, text)
            XCTAssertEqual(reply?.isPreset, true, text)
            XCTAssertTrue(reply?.isOffline == true, text)
            XCTAssertFalse(reply?.text.contains("检测到") == true, text)
            XCTAssertLessThanOrEqual(reply?.text.count ?? 999, 120)
        }
    }

    func testKnowledgeQuestionsDoNotMasqueradeAsSelfReportedWeather() {
        XCTAssertNil(CharacterContent.reply(to: "你知道火星上会下雨吗？"))
        XCTAssertNil(CharacterContent.reply(to: "今天只睡了8小时"))
        XCTAssertEqual(CharacterContent.reply(to: "昨晚只睡了3.5小时")?.suggestedDestinationID, "rhythm")
    }

    @MainActor
    func testPresetsBypassNetworkAndDoNotEraseKnownQuotaFailure() async {
        let service = CharacterNetworkStub()
        let store = AppStore(storageURL: file(), service: service, restoreJourney: false)
        await store.sendMessage("这件事情我想继续说一说")
        XCTAssertEqual(store.companionIssue, .quotaExceeded)
        await store.sendMessage("后天要面试有点紧张")
        let count = await service.count()
        XCTAssertEqual(count, 1)
        XCTAssertEqual(store.companionIssue, .quotaExceeded)
        XCTAssertTrue(store.messages.last?.isPreset == true)
        XCTAssertEqual(store.messages.last?.referenceDestinationID, "reality")
        XCTAssertEqual(store.suggestedDestinationID, "reality")
        XCTAssertNil(store.journey)
        XCTAssertEqual(store.messages.last?.text, CharacterContent.reply(to: "后天要面试有点紧张")?.text)
    }

    @MainActor
    func testResetDuringPresetThinkingCannotWriteOldLineBack() async {
        let store = AppStore(storageURL: file(), service: OfflineCompanionService(), restoreJourney: false)
        let reply = Task { await store.sendMessage("后天要面试有点紧张") }
        for _ in 0..<100 where !store.isReplying { await Task.yield() }
        XCTAssertTrue(store.isReplying)
        XCTAssertEqual(store.messages.count, 1)
        store.resetForDemo()
        await reply.value
        XCTAssertTrue(store.messages.isEmpty)
        XCTAssertNil(store.suggestedDestinationID)
        XCTAssertNil(store.pendingTravelQuestion)
    }

    @MainActor
    func testSadDayStaysHomeAcrossRelaunchAndNextDayOnlySuggestsTravel() async {
        var now = Date(timeIntervalSince1970: 1_800_000_000)
        let url = file()
        let store = AppStore(storageURL: url, service: OfflineCompanionService(), now: { now }, restoreJourney: false)
        await store.sendMessage("今天有点难过和孤单")
        XCTAssertNil(store.suggestedDestinationID)
        XCTAssertEqual(store.quietDayKey, now.dayKey)
        let restored = AppStore(storageURL: url, service: OfflineCompanionService(), now: { now }, restoreJourney: false)
        await restored.sendMessage("后天要面试有点紧张")
        XCTAssertNil(restored.suggestedDestinationID)
        XCTAssertNil(restored.journey)
        now = Calendar.current.date(byAdding: .day, value: 1, to: now)!
        let nextDay = AppStore(storageURL: url, service: OfflineCompanionService(), now: { now }, restoreJourney: false)
        XCTAssertEqual(nextDay.suggestedDestinationID, "emotion")
        XCTAssertNil(nextDay.journey)
        nextDay.resetForDemo()
        XCTAssertNil(nextDay.quietDayKey)
        XCTAssertNil(nextDay.suggestedDestinationID)
    }

    @MainActor
    func testQuietDayKeepsQuestionsFromPresetAndGenericFallbackWithoutOfferingDeparture() async {
        let store = AppStore(storageURL: file(), service: OfflineCompanionService(), restoreJourney: false)
        await store.sendMessage("今天有点难过和孤单")
        XCTAssertEqual(store.messages.last?.text, CharacterContent.quietReply)
        await store.sendMessage("后天要面试有点紧张")
        XCTAssertNil(store.suggestedDestinationID)
        XCTAssertTrue(store.travelPlans.contains("后天要面试有点紧张"))
        XCTAssertEqual(store.messages.last?.referenceDestinationID, "reality")
        await store.sendMessage("周末想出去走走")
        XCTAssertNil(store.suggestedDestinationID)
        XCTAssertTrue(store.travelPlans.contains("周末想出去走走"))
        XCTAssertTrue(store.messages.last?.text.contains("今天先在家") == true)
        XCTAssertNil(store.journey)
        // No automatic departure; deliberate manual travel is still allowed.
        store.startJourney(destinationID: "explore")
        XCTAssertEqual(store.journey?.destinationID, "explore")
    }

    func testCuratedLinksMatchDestinationsAndRejectUnsafeURLs() {
        XCTAssertEqual(CharacterContent.readingLinks(for: "reality").count, 2)
        XCTAssertEqual(CharacterContent.readingLinks(for: "dali").first?.url?.absoluteString, "https://zhuanlan.zhihu.com/p/497065270")
        XCTAssertEqual(CharacterContent.readingLinks(for: "swiss").first?.url?.absoluteString, "https://zhuanlan.zhihu.com/p/140376021")
        for id in ["reality", "dali", "swiss"] { XCTAssertTrue(CharacterContent.readingLinks(for: id).allSatisfy { $0.url != nil }) }
        for invalid in ["http://www.zhihu.com/question/1", "https://www.zhihu.com.evil.test/", "https://user:secret@www.zhihu.com/question/1", "javascript:alert(1)"] {
            XCTAssertNil(CharacterContent.safeReferenceURL(invalid))
        }
    }

    @MainActor
    func testDocumentLettersAreMarkedPresetAndNeverPretendToBeRetrievedSources() async throws {
        let store = AppStore(storageURL: file(), service: OfflineCompanionService(), restoreJourney: false)
        let reality = try XCTUnwrap(store.destination("reality"))
        let dali = try XCTUnwrap(store.destination("dali"))
        let interview = try await OfflineCompanionService().letter(for: reality, question: "后天要面试有点紧张", displayName: "山友")
        let travel = try await OfflineCompanionService().letter(for: dali, question: "", displayName: "山友")
        XCTAssertEqual(interview.presetKind, "interview")
        XCTAssertFalse(interview.text.contains("后天"))
        XCTAssertEqual(travel.presetKind, "dali")
        XCTAssertTrue(travel.text.contains("想象"))
        XCTAssertNil(travel.sourceURL)
        XCTAssertNil(interview.sourceURL)
        XCTAssertTrue(interview.isOffline)
        XCTAssertTrue(travel.isOffline)
    }

    @MainActor
    func testDocumentLettersBypassConfiguredNetworkAndPreserveQuotaStatus() async {
        let service = CharacterNetworkStub()
        let now = Date()
        let store = AppStore(storageURL: file(), service: service, now: { now }, restoreJourney: false)
        await store.sendMessage("这件事情我想继续说一说")
        XCTAssertEqual(store.companionIssue, .quotaExceeded)
        for (destination, question, kind) in [("reality", "面试时很紧张", "interview"), ("dali", "", "dali")] {
            store.startJourney(destinationID: destination, question: question)
            store.finishJourneyIfNeeded(now: now.addingTimeInterval(1_801))
            await store.waitForJourneyCompletion()
            XCTAssertEqual(store.letters.first?.presetKind, kind)
            XCTAssertEqual(store.letters.first?.isSample, true)
            XCTAssertNil(store.letters.first?.sourceURL)
            XCTAssertEqual(store.companionIssue, .quotaExceeded)
            XCTAssertNil(store.journey)
        }
        let count = await service.count()
        XCTAssertEqual(count, 1, "Only the non-preset chat may request the service")
    }

    @MainActor
    func testOldSnapshotWithoutOptionalPresetFieldsStillRestores() throws {
        let url = file()
        let store = AppStore(storageURL: url, service: OfflineCompanionService(), restoreJourney: false)
        store.completeOnboarding(name: "旧存档")
        let data = try Data(contentsOf: url)
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        json.removeValue(forKey: "quietDayKey")
        var messages = try XCTUnwrap(json["messages"] as? [[String: Any]])
        for index in messages.indices {
            messages[index].removeValue(forKey: "isPreset")
            messages[index].removeValue(forKey: "presetKind")
            messages[index].removeValue(forKey: "referenceDestinationID")
        }
        json["messages"] = messages
        try JSONSerialization.data(withJSONObject: json).write(to: url)
        let restored = AppStore(storageURL: url, service: OfflineCompanionService(), restoreJourney: false)
        XCTAssertEqual(restored.displayName, "旧存档")
        XCTAssertTrue(restored.profile.onboardingCompleted)
        XCTAssertEqual(restored.messages.count, 1)
        XCTAssertNil(restored.messages[0].isPreset)
    }
}
