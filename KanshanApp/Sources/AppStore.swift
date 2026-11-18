import Foundation
import Combine

@MainActor
final class AppStore: ObservableObject {
    enum ConnectionState: Equatable { case notChecked, checking, serviceReady, offline, unavailable }
    @Published var profile = Profile() { didSet { persistIfReady() } }
    @Published var snowflakes = 120 { didSet { persistIfReady() } }
    @Published var inventory: [String: Int] = AppStore.initialInventory { didSet { persistIfReady() } }
    @Published var equippedItemID: String? = nil { didSet { persistIfReady() } }
    @Published var journey: Journey? = nil { didSet { persistIfReady() } }
    @Published var letters: [Letter] = [] { didSet { persistIfReady() } }
    @Published var messages: [ChatMessage] = [] { didSet { persistIfReady() } }
    @Published var travelPlans: [String] = [] { didSet { persistIfReady() } }
    @Published var visitedDestinationIDs: [String] = [] { didSet { persistIfReady() } }
    @Published var checkedInDays: [String] = [] { didSet { persistIfReady() } }
    @Published var completedTaskIDs: [String] = [] { didSet { persistIfReady() } }
    @Published private(set) var claimedTaskIDs: [String] = [] { didSet { persistIfReady() } }
    @Published private(set) var savedAnswers: [String] = [] { didSet { persistIfReady() } }
    @Published private(set) var quietDayKey: String? = nil { didSet { persistIfReady() } }
    @Published var forceNight: Bool? = nil { didSet { persistIfReady() } }
    @Published var hapticsEnabled = true { didSet { persistIfReady() } }
    @Published var soundEnabled = false { didSet { persistIfReady() } }
    @Published var toast: ToastMessage?
    @Published var petReaction: PetReaction = .idle
    @Published var presentedSheet: AppSheet?
    @Published var isReplying = false
    @Published private(set) var isCompletingJourney = false
    @Published var suggestedDestinationID: String?
    @Published var pendingTravelQuestion: String?
    @Published var homeSpeech: String?
    @Published var lastFedItemID: String?
    @Published private(set) var companionConnectionState: ConnectionState = .notChecked
    @Published private(set) var companionIssue: HTTPCompanionService.ServiceError?

    let items = SeedContent.items
    let destinations = SeedContent.destinations
    let dailyTasks = SeedContent.dailyTasks
    let hasRemoteCompanion: Bool

    private let storageURL: URL
    private let service: any CompanionService
    private let clock: () -> Date
    private var taskDayKey: String
    private var isReady = false
    private var transactionDepth = 0
    private var completionTask: Task<Void, Never>?
    private var reactionTask: Task<Void, Never>?
    private var toastTask: Task<Void, Never>?
    private var persistenceFailureReported = false
    private var sessionGeneration = UUID()
    private static let initialInventory = ["rice": 2, "pine_nuts": 3, "cocoa": 1, "red_scarf": 1, "blue_hat": 1, "bell": 1]

    var displayName: String { profile.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "朋友" : profile.name }
    var unreadCount: Int { letters.filter { !$0.isRead }.count }
    var hasCheckedInToday: Bool { checkedInDays.contains(clock().dayKey) }
    var currentDestination: Destination? { journey.flatMap { destination($0.destinationID) } }
    var equippedItem: ShopItem? { equippedItemID.flatMap(item) }
    var isNight: Bool {
        if let forceNight { return forceNight }
        let hour = Calendar.current.component(.hour, from: clock())
        return hour < 6 || hour >= 19
    }
    var claimedTaskCount: Int { taskDayKey == clock().dayKey ? claimedTaskIDs.count : 0 }
    var todayTaskReward: Int { claimedTaskCount * 5 + (hasCheckedInToday ? 10 : 0) }
    var unlockedDestinationIDs: [String] { destinations.filter { !$0.requiresUnlock || !savedAnswers.isEmpty }.map(\.id) }
    var isCheckingCompanionConnection: Bool { companionConnectionState == .checking }
    var companionNeedsAttention: Bool { companionIssue != nil || companionConnectionState == .unavailable }
    var companionStatusText: String {
        if let issue = companionIssue {
            switch issue {
            case .quotaExceeded: return "AI 额度暂不可用"
            case .upstreamUnauthorized: return "AI 授权待确认"
            case .rateLimited: return "AI 服务有些忙"
            case .modelNotConfigured: return "AI 连接待配置"
            case .networkUnavailable, .timedOut, .connectionRestricted, .unauthorized: return "连接暂不可用"
            default: return "AI 暂时没有回应"
            }
        }
        switch companionConnectionState {
        case .notChecked: return hasRemoteCompanion ? "等待确认连接" : "离线陪伴"
        case .checking: return "正在确认连接"
        case .serviceReady: return "服务已连接"
        case .offline: return "离线陪伴"
        case .unavailable: return "连接暂不可用"
        }
    }
    var companionStatusDetail: String {
        if let issue = companionIssue { return issue.localizedDescription + "。离线看山也会先陪着你。" }
        switch companionConnectionState {
        case .notChecked: return hasRemoteCompanion ? "可以检查连接，再和看山说说今天的小事。" : "这份体验尚未配置在线服务，聊天会使用本机回应。"
        case .checking: return "正在确认服务连接，这不会消耗 AI 调用额度。"
        case .serviceReady: return "已连上小屋服务。AI 回复是否可用，还取决于模型账号的授权与额度。"
        case .offline: return "聊天使用本机的离线回应，旅途小信是原创故事。"
        case .unavailable: return "暂时连不上小屋服务，可以检查网络后再试。"
        }
    }

    init(storageURL: URL? = nil, service: (any CompanionService)? = nil, now: @escaping () -> Date = Date.init, restoreJourney: Bool = true) {
        self.clock = now
        self.taskDayKey = now().dayKey
        self.storageURL = storageURL ?? Self.defaultStorageURL
        let resolvedService = service ?? CompanionServiceFactory.make()
        self.service = resolvedService
        self.hasRemoteCompanion = !resolvedService.isOffline
        if resolvedService.isOffline { self.companionConnectionState = .offline }
        restore()
        if letters.isEmpty && !profile.onboardingCompleted {
            letters = [Self.welcomeLetter(at: now())]
        }
        isReady = true
        refreshDay()
        persistIfReady()
        if restoreJourney { finishJourneyIfNeeded(now: now()) }
    }

    static var defaultStorageURL: URL {
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            .appendingPathComponent("LettersFromKanshan", isDirectory: true)
        return folder.appendingPathComponent("home-v1.json")
    }

    func item(_ id: String) -> ShopItem? { items.first { $0.id == id } }
    func destination(_ id: String) -> Destination? { destinations.first { $0.id == id } }
    func isDestinationUnlocked(_ id: String) -> Bool { unlockedDestinationIDs.contains(id) }
    func isTaskClaimed(_ id: String) -> Bool { taskDayKey == clock().dayKey && claimedTaskIDs.contains(id) }
    func isTaskCompleted(_ id: String) -> Bool { taskDayKey == clock().dayKey && completedTaskIDs.contains(id) }

    func completeOnboarding(name: String) {
        let cleanName = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(16))
        transaction {
            profile.name = cleanName.isEmpty ? "朋友" : cleanName
            profile.onboardingCompleted = true
            if messages.isEmpty {
                messages.append(ChatMessage(speaker: .kanshan, text: "你好呀，\(displayName)。以后这间小屋，就是我们一起慢慢过日子的地方啦。", date: clock()))
            }
        }
        homeSpeech = "\(displayName)，今天想去哪儿走走？"
    }

    func updateName(_ name: String) {
        let cleanName = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(16))
        guard !cleanName.isEmpty else { return }
        profile.name = cleanName
        showToast("看山记住你的新名字啦", symbol: "heart")
    }

    func open(_ sheet: AppSheet) { presentedSheet = sheet }

    /// Start a fresh local demo and invalidate work belonging to the old one.
    func resetForDemo() {
        sessionGeneration = UUID()
        completionTask?.cancel()
        reactionTask?.cancel()
        toastTask?.cancel()
        completionTask = nil
        reactionTask = nil
        toastTask = nil
        presentedSheet = nil
        toast = nil
        petReaction = .idle
        isReplying = false
        isCompletingJourney = false
        suggestedDestinationID = nil
        pendingTravelQuestion = nil
        homeSpeech = nil
        lastFedItemID = nil
        companionConnectionState = hasRemoteCompanion ? .notChecked : .offline
        companionIssue = nil
        persistenceFailureReported = false
        let now = clock()
        transaction {
            profile = Profile(joinedAt: now)
            snowflakes = 120
            inventory = Self.initialInventory
            equippedItemID = nil
            journey = nil
            letters = [Self.welcomeLetter(at: now)]
            messages = []
            travelPlans = []
            visitedDestinationIDs = []
            checkedInDays = []
            taskDayKey = now.dayKey
            completedTaskIDs = []
            claimedTaskIDs = []
            savedAnswers = []
            quietDayKey = nil
            forceNight = nil
            hapticsEnabled = true
            soundEnabled = false
        }
    }

    func checkCompanionConnection() async {
        guard !isCheckingCompanionConnection else { return }
        let generation = sessionGeneration
        companionConnectionState = .checking
        do {
            let result = try await service.checkConnection()
            guard generation == sessionGeneration else { return }
            guard !Task.isCancelled else { companionConnectionState = .notChecked; return }
            switch result {
            case .offline: companionConnectionState = .offline; companionIssue = nil
            case .serverReady:
                companionConnectionState = .serviceReady
                // A successful proxy probe cannot clear a model authorization or quota failure.
                if let issue = companionIssue {
                    switch issue {
                    case .networkUnavailable, .timedOut, .connectionRestricted, .unauthorized, .invalidResponse, .failed:
                        companionIssue = nil
                    default: break
                    }
                }
            case .modelNotConfigured:
                companionConnectionState = .serviceReady
                companionIssue = .modelNotConfigured
            case .unverified: companionConnectionState = .notChecked
            }
        } catch is CancellationError {
            guard generation == sessionGeneration else { return }
            companionConnectionState = hasRemoteCompanion ? .notChecked : .offline
        } catch {
            guard generation == sessionGeneration else { return }
            recordCompanionFailure(error)
        }
    }

    private func recordCompanionFailure(_ error: Error) {
        let issue = error as? HTTPCompanionService.ServiceError ?? .upstreamUnavailable
        companionIssue = issue
        switch issue {
        case .networkUnavailable, .timedOut, .connectionRestricted, .unauthorized:
            companionConnectionState = .unavailable
        default: companionConnectionState = .serviceReady
        }
    }

    private func recordCompanionReply() {
        companionIssue = nil
        companionConnectionState = hasRemoteCompanion ? .serviceReady : .offline
    }

    func showToast(_ text: String, symbol: String = "sparkles") {
        toastTask?.cancel()
        let next = ToastMessage(text: text, symbol: symbol)
        toast = next
        toastTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_200_000_000)
            guard !Task.isCancelled, self?.toast?.id == next.id else { return }
            self?.toast = nil
        }
    }
    func clearToast() { toastTask?.cancel(); toast = nil }

    func pet() {
        guard journey == nil else { showToast("看山还在路上，等他回来再摸摸吧", symbol: "pawprint"); return }
        homeSpeech = (["嗯，耳朵后面再来一下。", "嘿嘿，这里也想被摸摸。", "爪爪也暖起来啦。", "今天也被你好好照顾了。"] + CharacterContent.catchphrases).randomElement()
        react(.petting, for: 2.56)
    }

    func feed(_ itemID: String) {
        refreshDay()
        guard journey == nil else { showToast("先给看山留一份，回家再吃", symbol: "carrot"); return }
        guard let food = item(itemID), food.category == .food, inventory[itemID, default: 0] > 0 else {
            showToast("家里还没有这个，去商店看看吧", symbol: "basket"); return
        }
        transaction {
            inventory[itemID, default: 0] -= 1
            completeTask("feed")
        }
        lastFedItemID = itemID
        homeSpeech = "是\(food.name)！好吃，谢谢\(displayName)。"
        react(.feeding, for: 2.5)
        showToast("看山吃掉了一份\(food.name)", symbol: "heart.fill")
    }

    func buy(_ itemID: String) {
        guard let product = item(itemID) else { return }
        guard !product.tripOnly else { showToast("这个小礼物，要去旅行带回来", symbol: "suitcase"); return }
        guard product.category == .food || inventory[itemID, default: 0] == 0 else { showToast("这一件已经在衣柜里啦", symbol: "checkmark"); return }
        guard snowflakes >= product.price else { showToast("雪花还差一点，先做点今日小任务吧", symbol: "snowflake"); return }
        transaction {
            snowflakes -= product.price
            inventory[itemID, default: 0] += 1
        }
        showToast("买好啦，\(product.name)已经放进家里", symbol: "bag")
    }

    func equip(_ itemID: String?) {
        guard let itemID else {
            equippedItemID = nil
            showToast("轻轻松松，也很好看", symbol: "pawprint")
            return
        }
        guard let outfit = item(itemID), outfit.category != .food else { return }
        guard inventory[itemID, default: 0] > 0 else { showToast(outfit.tripOnly ? "去旅行，把它带回家吧" : "这件还没放进衣柜哦", symbol: "hanger"); return }
        equippedItemID = itemID
        homeSpeech = "\(outfit.name)，是今天的新心情。"
        showToast("换上\(outfit.name)啦", symbol: "sparkles")
    }

    func checkIn() {
        refreshDay()
        guard !hasCheckedInToday else { showToast("今天已经签到啦，明天再见", symbol: "checkmark"); return }
        transaction {
            checkedInDays.append(clock().dayKey)
            snowflakes += 10
        }
        showToast("今天也见到你啦 · +10 雪花", symbol: "snowflake")
    }

    func canClaimTask(_ id: String) -> Bool {
        taskDayKey == clock().dayKey && completedTaskIDs.contains(id) && !claimedTaskIDs.contains(id)
    }
    func claimTask(_ id: String) {
        refreshDay()
        guard let task = dailyTasks.first(where: { $0.id == id }), canClaimTask(id) else { return }
        transaction {
            claimedTaskIDs.append(id)
            snowflakes += task.reward
        }
        showToast("小事也值得奖励 · +\(task.reward) 雪花", symbol: "snowflake")
    }

    func markRead(_ letterID: UUID) {
        refreshDay()
        guard let index = letters.firstIndex(where: { $0.id == letterID }) else { return }
        transaction {
            letters[index].isRead = true
            completeTask("read")
        }
    }

    func leaveMessage(_ text: String) {
        let message = String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(500))
        guard !message.isEmpty else { return }
        messages.append(ChatMessage(speaker: .user, text: message, date: clock(), isOffline: !hasRemoteCompanion))
        showToast("留言贴在门口啦，看山回来会看到", symbol: "note.text")
    }

    func sendMessage(_ text: String) async {
        let message = String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(500))
        guard !message.isEmpty, !isReplying else { return }
        refreshDay()
        transaction {
            messages.append(ChatMessage(speaker: .user, text: message, date: clock(), isOffline: !hasRemoteCompanion))
            completeTask("chat")
        }
        if journey != nil {
            showToast("留言留在门口啦，看山回家会看到", symbol: "note.text")
            return
        }
        isReplying = true
        let generation = sessionGeneration
        defer { if generation == sessionGeneration { isReplying = false } }
        let response: CompanionReply
        if CharacterContent.isSad(message) { quietDayKey = clock().dayKey }
        if let preset = CharacterContent.reply(to: message) {
            // A small pause gives the sent message, typing indicator and audio
            // separate moments. Old demos must not receive this delayed line.
            do { try await Task.sleep(nanoseconds: 350_000_000) }
            catch { return }
            guard generation == sessionGeneration, !Task.isCancelled else { return }
            response = preset
        } else {
            do {
                response = try await service.reply(to: message, history: messages, displayName: displayName)
                guard generation == sessionGeneration, !Task.isCancelled else { return }
                recordCompanionReply()
            } catch is CancellationError {
                return
            } catch {
                guard generation == sessionGeneration, !Task.isCancelled else { return }
                recordCompanionFailure(error)
                response = (try? await OfflineCompanionService().reply(to: message, history: messages, displayName: displayName))
                    ?? CompanionReply(text: "刚刚走了会儿神，但我还在。再和我说一句，好吗？")
                guard generation == sessionGeneration, !Task.isCancelled else { return }
                showToast(companionStatusText + "，先由离线看山陪着你", symbol: "wifi.slash")
            }
        }
        guard generation == sessionGeneration, !Task.isCancelled else { return }
        let reply: CompanionReply
        if quietDayKey == clock().dayKey && response.suggestedDestinationID != nil {
            // Apply to every origin, including a generic offline fallback or a
            // remote recommendation. Keep the question, never launch a trip.
            reply = CompanionReply(text: "今天先在家慢慢聊。你的问题记进手帐，等你想出门时，我们再安排。", travelQuestion: response.travelQuestion ?? message, isOffline: true, presetKind: "character", isPreset: true, referenceDestinationID: response.referenceDestinationID)
        } else { reply = response }
        transaction {
            messages.append(ChatMessage(speaker: .kanshan, text: String(reply.text.prefix(reply.isPreset == true ? 120 : 50)), date: clock(), sourceURL: Self.safeSourceURL(reply.sourceURL), isOffline: reply.isOffline, presetKind: reply.presetKind, isPreset: reply.isPreset, referenceDestinationID: reply.referenceDestinationID))
            if let question = reply.travelQuestion, !travelPlans.contains(question) {
                travelPlans.append(String(question.prefix(100)))
            }
        }
        suggestedDestinationID = quietDayKey == clock().dayKey ? nil : reply.suggestedDestinationID.flatMap { destination($0) == nil ? nil : $0 }
        pendingTravelQuestion = reply.travelQuestion
        if reply.travelQuestion != nil && reply.suggestedDestinationID == nil {
            showToast("这份好奇，已记进旅行计划", symbol: "bookmark")
        }
    }

    func startJourney(destinationID: String, question: String = "", surprise: Bool = false) {
        finishJourneyIfNeeded(now: clock())
        guard journey == nil else { showToast("看山还在旅行，等他回来再出发吧", symbol: "suitcase"); return }
        guard let destination = destination(destinationID) else { return }
        guard isDestinationUnlocked(destinationID) else { showToast("留下一句温柔的话，解锁这片新风景", symbol: "lock"); return }
        let start = clock()
        journey = Journey(destinationID: destinationID, startedAt: start, returnsAt: start.addingTimeInterval(destination.duration), question: String(question.prefix(200)), isSurprise: surprise)
        suggestedDestinationID = nil
        pendingTravelQuestion = nil
        homeSpeech = nil
        presentedSheet = nil
        showToast(destination.kind == .topic ? "看山出门打听啦，片刻后带信回来" : "看山带着你的心意出发啦", symbol: "suitcase.rolling")
    }

    func recallJourney() {
        guard journey != nil else { return }
        completionTask?.cancel()
        completionTask = nil
        isCompletingJourney = false
        journey = nil
        homeSpeech = "我回来啦！你想聊什么？"
        showToast("旅行先放一放，看山回家陪你啦", symbol: "house")
    }

    func finishJourneyIfNeeded(now: Date = Date()) {
        refreshDay()
        guard let current = journey, current.returnsAt <= now, !isCompletingJourney,
              let destination = destination(current.destinationID) else { return }
        isCompletingJourney = true
        let name = displayName
        let generation = sessionGeneration
        completionTask = Task { [weak self, service] in
            let draft: CompanionLetterDraft
            if let preset = CharacterContent.presetLetter(for: destination, question: current.question, displayName: name) {
                draft = preset
            } else {
                do {
                    draft = try await service.letter(for: destination, question: current.question, displayName: name)
                    guard let self, generation == self.sessionGeneration,
                          !Task.isCancelled, self.journey?.id == current.id else { return }
                    self.recordCompanionReply()
                } catch is CancellationError {
                    return
                } catch {
                    guard let self, generation == self.sessionGeneration,
                          !Task.isCancelled, self.journey?.id == current.id else { return }
                    self.recordCompanionFailure(error)
                    draft = (try? await OfflineCompanionService().letter(for: destination, question: current.question, displayName: name))
                        ?? CompanionLetterDraft(text: "我回来啦。先在小屋陪你坐一会儿，今天的信，慢慢再写。")
                }
            }
            guard let self, generation == self.sessionGeneration,
                  !Task.isCancelled, self.journey?.id == current.id else { return }
            self.transaction {
                let letter = Letter(destinationID: destination.id, title: "来自\(destination.name)的信", body: draft.text, date: current.returnsAt, sourceTitle: draft.isOffline ? nil : draft.sourceTitle, sourceURL: draft.isOffline ? nil : Self.safeSourceURL(draft.sourceURL), sourceExcerpt: draft.isOffline ? nil : draft.sourceExcerpt, isSample: draft.isOffline, rewardItemID: destination.rewardItemID, presetKind: draft.presetKind)
                self.letters.insert(letter, at: 0)
                if !self.visitedDestinationIDs.contains(destination.id) { self.visitedDestinationIDs.append(destination.id) }
                if let reward = destination.rewardItemID { self.inventory[reward] = max(self.inventory[reward, default: 0], 1) }
                if !current.question.isEmpty { self.travelPlans.removeAll { $0 == current.question } }
                self.journey = nil
            }
            self.isCompletingJourney = false
            self.homeSpeech = CharacterContent.arrivalLine
            self.react(.happy, for: 2)
            self.showToast("看山回来了，带了一封信", symbol: "envelope.badge")
        }
    }

    func waitForJourneyCompletion() async { await completionTask?.value }

    func answerCommunityQuestion(_ text: String) {
        let answer = String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(200))
        guard !answer.isEmpty else { return }
        refreshDay()
        let newlyUnlocked = savedAnswers.isEmpty
        transaction {
            savedAnswers.append(answer)
            completeTask("answer")
        }
        showToast(newlyUnlocked ? "心意已记下 · 新地区「瑞士」解锁" : "心意记在小本子里，暂未发送给其他人", symbol: newlyUnlocked ? "mountain.2" : "heart")
    }

    private func completeTask(_ id: String) {
        if !completedTaskIDs.contains(id) { completedTaskIDs.append(id) }
    }
    private func refreshDay() {
        let today = clock().dayKey
        guard taskDayKey != today else { return }
        transaction {
            taskDayKey = today
            completedTaskIDs = []
            claimedTaskIDs = []
            if let quietDayKey, quietDayKey != today {
                self.quietDayKey = nil
                suggestedDestinationID = "emotion"
                pendingTravelQuestion = "上次的心事，今天想听一点新的安慰。"
                homeSpeech = "今天好一点了吗？如果愿意，我可以去情绪树洞带一封信回来。"
            }
        }
    }
    private func react(_ reaction: PetReaction, for duration: TimeInterval) {
        reactionTask?.cancel()
        petReaction = reaction
        reactionTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(duration * 1_000_000_000))
            guard !Task.isCancelled else { return }
            self?.petReaction = .idle
        }
    }
    private func transaction(_ mutations: () -> Void) {
        transactionDepth += 1
        mutations()
        transactionDepth -= 1
        if transactionDepth == 0 { persistIfReady() }
    }
    private static func safeSourceURL(_ value: String?) -> String? {
        guard let value, let url = URL(string: value), url.scheme == "https", let host = url.host,
              host == "zhihu.com" || host.hasSuffix(".zhihu.com") else { return nil }
        return value
    }
    private static func welcomeLetter(at date: Date) -> Letter {
        Letter(destinationID: "home", title: "写给第一次见面的你", body: "你好呀：\n\n我是看山。炉子已经烧暖了，窗外的雪还在慢慢落。\n\n以后，你可以告诉我今天的小事，也可以让我替你出门走走。不用每次都有答案，我们先一起好好过今天。\n\n—— 把小屋留给你的看山", date: date, isSample: true)
    }

    private struct Snapshot: Codable {
        var version = 1
        let profile: Profile
        let snowflakes: Int
        let inventory: [String: Int]
        let equippedItemID: String?
        let journey: Journey?
        let letters: [Letter]
        let messages: [ChatMessage]
        let travelPlans: [String]
        let visitedDestinationIDs: [String]
        let checkedInDays: [String]
        let taskDayKey: String
        let completedTaskIDs: [String]
        let claimedTaskIDs: [String]
        let savedAnswers: [String]
        let quietDayKey: String?
        let forceNight: Bool?
        let hapticsEnabled: Bool
        let soundEnabled: Bool
    }
    private func persistIfReady() {
        guard isReady, transactionDepth == 0 else { return }
        let snapshot = Snapshot(profile: profile, snowflakes: snowflakes, inventory: inventory, equippedItemID: equippedItemID, journey: journey, letters: letters, messages: messages, travelPlans: travelPlans, visitedDestinationIDs: visitedDestinationIDs, checkedInDays: checkedInDays, taskDayKey: taskDayKey, completedTaskIDs: completedTaskIDs, claimedTaskIDs: claimedTaskIDs, savedAnswers: savedAnswers, quietDayKey: quietDayKey, forceNight: forceNight, hapticsEnabled: hapticsEnabled, soundEnabled: soundEnabled)
        do {
            try FileManager.default.createDirectory(at: storageURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            let data = try JSONEncoder().encode(snapshot)
            try data.write(to: storageURL, options: .atomic)
            persistenceFailureReported = false
        } catch {
            if !persistenceFailureReported {
                persistenceFailureReported = true
                toast = ToastMessage(text: "小屋暂时没能保存，退出前请留意设备空间", symbol: "externaldrive.badge.exclamationmark")
            }
        }
    }
    private func restore() {
        guard let data = try? Data(contentsOf: storageURL), let saved = try? JSONDecoder().decode(Snapshot.self, from: data) else { return }
        profile = saved.profile
        snowflakes = max(0, saved.snowflakes)
        inventory = saved.inventory.mapValues { max(0, $0) }
        equippedItemID = saved.equippedItemID.flatMap { inventory[$0, default: 0] > 0 ? $0 : nil }
        journey = saved.journey.flatMap { destination($0.destinationID) != nil ? $0 : nil }
        letters = saved.letters
        messages = saved.messages
        travelPlans = saved.travelPlans
        visitedDestinationIDs = saved.visitedDestinationIDs
        checkedInDays = saved.checkedInDays
        taskDayKey = saved.taskDayKey
        completedTaskIDs = saved.completedTaskIDs
        claimedTaskIDs = saved.claimedTaskIDs
        savedAnswers = saved.savedAnswers
        quietDayKey = saved.quietDayKey
        forceNight = saved.forceNight
        hapticsEnabled = saved.hapticsEnabled
        soundEnabled = saved.soundEnabled
    }
}
