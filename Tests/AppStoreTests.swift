import XCTest
@testable import KanshanCore

final class AppStoreTests: XCTestCase {
    private final class Clock {
        var now = Date(timeIntervalSince1970: 1_800_000_000)
        func advance(_ seconds: TimeInterval) { now = now.addingTimeInterval(seconds) }
    }
    private func file() -> URL { FileManager.default.temporaryDirectory.appendingPathComponent("KanshanTests-\(UUID().uuidString)").appendingPathComponent("home.json") }

    @MainActor
    func testCheckInIsIdempotentAndNextDayCanEarnAgain() {
        let clock = Clock()
        let store = AppStore(storageURL: file(), service: OfflineCompanionService(), now: { clock.now }, restoreJourney: false)
        store.checkIn()
        XCTAssertEqual(store.snowflakes, 130)
        store.checkIn()
        XCTAssertEqual(store.snowflakes, 130)
        XCTAssertEqual(store.checkedInDays.count, 1)
        clock.advance(86_400)
        XCTAssertFalse(store.hasCheckedInToday)
        store.checkIn()
        XCTAssertEqual(store.snowflakes, 140)
        XCTAssertEqual(store.checkedInDays.count, 2)
    }

    @MainActor
    func testTaskRequiresCompletionAndCanOnlyBeClaimedOnce() {
        let store = AppStore(storageURL: file(), service: OfflineCompanionService(), restoreJourney: false)
        store.claimTask("feed")
        XCTAssertEqual(store.snowflakes, 120)
        store.feed("rice")
        XCTAssertEqual(store.inventory["rice"], 1)
        XCTAssertTrue(store.canClaimTask("feed"))
        store.claimTask("feed")
        XCTAssertEqual(store.snowflakes, 125)
        XCTAssertFalse(store.canClaimTask("feed"))
        XCTAssertTrue(store.isTaskClaimed("feed"))
        store.claimTask("feed")
        XCTAssertEqual(store.snowflakes, 125)
    }

    @MainActor
    func testNewDayDoesNotCarryCompletedOrClaimedTask() {
        let clock = Clock()
        let store = AppStore(storageURL: file(), service: OfflineCompanionService(), now: { clock.now }, restoreJourney: false)
        store.feed("rice")
        store.claimTask("feed")
        clock.advance(86_400)
        XCTAssertFalse(store.canClaimTask("feed"))
        store.claimTask("feed")
        XCTAssertEqual(store.snowflakes, 125)
        XCTAssertFalse(store.isTaskCompleted("feed"))
        store.feed("rice")
        store.claimTask("feed")
        XCTAssertEqual(store.snowflakes, 130)
    }

    @MainActor
    func testFailedPurchaseChangesNeitherBalanceNorInventory() {
        let store = AppStore(storageURL: file(), service: OfflineCompanionService(), restoreJourney: false)
        store.snowflakes = 1
        let before = store.inventory
        store.buy("cocoa")
        XCTAssertEqual(store.snowflakes, 1)
        XCTAssertEqual(store.inventory, before)
        store.buy("tie_dye")
        XCTAssertEqual(store.inventory, before)
        store.buy("missing")
        XCTAssertEqual(store.snowflakes, 1)
    }

    @MainActor
    func testUniqueClothingCannotBePurchasedTwiceAndCannotEquipUnowned() {
        let store = AppStore(storageURL: file(), service: OfflineCompanionService(), restoreJourney: false)
        store.buy("goggles")
        XCTAssertEqual(store.snowflakes, 60)
        store.buy("goggles")
        XCTAssertEqual(store.snowflakes, 60)
        XCTAssertEqual(store.inventory["goggles"], 1)
        store.equip("swiss_sweater")
        XCTAssertNil(store.equippedItemID)
        store.equip("goggles")
        XCTAssertEqual(store.equippedItemID, "goggles")
        store.equip(nil)
        XCTAssertNil(store.equippedItemID)
    }

    @MainActor
    func testJourneyOnlyCompletesOnceAndUsesDeadlineRatherThanOpenScreenTime() async {
        let clock = Clock()
        let store = AppStore(storageURL: file(), service: OfflineCompanionService(), now: { clock.now }, restoreJourney: false)
        let initialLetterCount = store.letters.count
        store.startJourney(destinationID: "reality", question: "面试")
        let id = store.journey?.id
        store.startJourney(destinationID: "rhythm")
        XCTAssertEqual(store.journey?.id, id)
        store.finishJourneyIfNeeded(now: clock.now)
        XCTAssertEqual(store.letters.count, initialLetterCount)
        clock.advance(20)
        store.finishJourneyIfNeeded(now: clock.now)
        store.finishJourneyIfNeeded(now: clock.now)
        await store.waitForJourneyCompletion()
        XCTAssertNil(store.journey)
        XCTAssertEqual(store.letters.count, initialLetterCount + 1)
        XCTAssertEqual(store.visitedDestinationIDs, ["reality"])
        XCTAssertTrue(store.letters[0].isSample)
        XCTAssertNil(store.letters[0].sourceURL)
        store.finishJourneyIfNeeded(now: clock.now)
        await store.waitForJourneyCompletion()
        XCTAssertEqual(store.letters.count, initialLetterCount + 1)
    }

    @MainActor
    func testRestoreDueJourneyCompletesAndGrantsRewardOnlyOnce() async {
        let clock = Clock()
        let url = file()
        let original = AppStore(storageURL: url, service: OfflineCompanionService(), now: { clock.now }, restoreJourney: false)
        original.startJourney(destinationID: "dali")
        clock.advance(1_801)
        let restored = AppStore(storageURL: url, service: OfflineCompanionService(), now: { clock.now })
        await restored.waitForJourneyCompletion()
        XCTAssertNil(restored.journey)
        XCTAssertEqual(restored.inventory["tie_dye"], 1)
        XCTAssertEqual(restored.letters.count, 2)
        let again = AppStore(storageURL: url, service: OfflineCompanionService(), now: { clock.now })
        await again.waitForJourneyCompletion()
        XCTAssertEqual(again.inventory["tie_dye"], 1)
        XCTAssertEqual(again.letters.count, 2)
    }

    @MainActor
    func testProgressAndPreferencesSurviveRelaunch() {
        let url = file()
        let store = AppStore(storageURL: url, service: OfflineCompanionService(), restoreJourney: false)
        store.completeOnboarding(name: "小林")
        store.buy("pine_nuts")
        store.equip("blue_hat")
        store.answerCommunityQuestion("先认真听，再慢慢说。")
        store.leaveMessage("路上小心，早点回来。")
        store.markRead(store.letters[0].id)
        store.forceNight = true
        store.hapticsEnabled = false
        let restored = AppStore(storageURL: url, service: OfflineCompanionService(), restoreJourney: false)
        XCTAssertEqual(restored.displayName, "小林")
        XCTAssertTrue(restored.profile.onboardingCompleted)
        XCTAssertEqual(restored.snowflakes, 108)
        XCTAssertEqual(restored.inventory["pine_nuts"], 4)
        XCTAssertEqual(restored.equippedItemID, "blue_hat")
        XCTAssertEqual(restored.savedAnswers.count, 1)
        XCTAssertTrue(restored.isDestinationUnlocked("swiss"))
        XCTAssertEqual(restored.messages.last?.text, "路上小心，早点回来。")
        XCTAssertEqual(restored.unreadCount, 0)
        XCTAssertEqual(restored.forceNight, true)
        XCTAssertFalse(restored.hapticsEnabled)
    }

    @MainActor
    func testNoLiveChatDuringJourneyAndNoFoodConsumedWhileAway() async {
        let store = AppStore(storageURL: file(), service: OfflineCompanionService(), restoreJourney: false)
        store.startJourney(destinationID: "reality")
        let startCount = store.messages.count
        await store.sendMessage("你在吗")
        XCTAssertEqual(store.messages.count, startCount + 1)
        XCTAssertEqual(store.messages.last?.speaker, .user)
        let riceCount = store.inventory["rice"]
        store.feed("rice")
        XCTAssertEqual(store.inventory["rice"], riceCount)
        store.recallJourney()
        XCTAssertNil(store.journey)
        XCTAssertEqual(store.letters.count, 1)
    }

    @MainActor
    func testOfflineConversationMarksOriginAndKeepsUnansweredQuestion() async {
        let store = AppStore(storageURL: file(), service: OfflineCompanionService(), restoreJourney: false)
        await store.sendMessage("你知道火星上会下雨吗？")
        XCTAssertEqual(store.messages.count, 2)
        XCTAssertEqual(store.messages.last?.speaker, .kanshan)
        XCTAssertTrue(store.messages.last?.isOffline == true)
        XCTAssertLessThanOrEqual(store.messages.last?.text.count ?? 100, 50)
        XCTAssertEqual(store.travelPlans, ["你知道火星上会下雨吗？"])
        XCTAssertNil(store.messages.last?.sourceURL)
    }
}
