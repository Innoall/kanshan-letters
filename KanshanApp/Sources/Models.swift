import Foundation

// Shared contracts for the app, persistence, and companion service.
enum AppSheet: String, Identifiable { case chat, journey, mailbox, wardrobe, shop, calendar, tasks, settings; var id: String { rawValue } }
enum ItemCategory: String, Codable { case food, outfit, accessory }
enum DestinationKind: String, Codable { case topic, place }
enum Speaker: String, Codable { case user, kanshan }
enum PetReaction: String { case idle, walking, petting, feeding, happy }

struct Profile: Codable, Equatable {
    var name = ""
    var onboardingCompleted = false
    var joinedAt = Date()
}
struct ShopItem: Identifiable, Codable, Equatable {
    let id: String
    let name: String
    let subtitle: String
    let artName: String
    let price: Int
    let category: ItemCategory
    var tripOnly: Bool = false
}
struct Destination: Identifiable, Codable, Equatable {
    let id: String
    let name: String
    let subtitle: String
    let symbol: String
    let kind: DestinationKind
    let duration: TimeInterval
    let prompts: [String]
    let story: String
    var photoName: String? = nil
    var rewardItemID: String? = nil
    var requiresUnlock: Bool = false
}
struct Journey: Identifiable, Codable, Equatable {
    var id = UUID()
    let destinationID: String
    let startedAt: Date
    let returnsAt: Date
    let question: String
    var isSurprise: Bool = false
}
struct Letter: Identifiable, Codable, Equatable {
    var id = UUID()
    let destinationID: String
    let title: String
    let body: String
    let date: Date
    var sourceTitle: String? = nil
    var sourceURL: String? = nil
    var sourceExcerpt: String? = nil
    var isRead = false
    var isSample = false
    var rewardItemID: String? = nil
    var presetKind: String? = nil
}
struct ChatMessage: Identifiable, Codable, Equatable {
    var id = UUID()
    let speaker: Speaker
    let text: String
    var date = Date()
    var sourceURL: String? = nil
    var isOffline = true
    var presetKind: String? = nil
    var isPreset: Bool? = nil
    var referenceDestinationID: String? = nil
}
struct ToastMessage: Identifiable, Equatable {
    var id = UUID()
    let text: String
    var symbol = "sparkles"
}
struct DailyTask: Identifiable {
    let id: String
    let title: String
    let subtitle: String
    let symbol: String
    let reward: Int
}
struct CompanionReply: Codable {
    let text: String
    var suggestedDestinationID: String? = nil
    var travelQuestion: String? = nil
    var sourceURL: String? = nil
    var isOffline = true
    var presetKind: String? = nil
    var isPreset: Bool? = nil
    var referenceDestinationID: String? = nil
}

extension Date {
    var dayKey: String {
        let calendar = Calendar.current
        let c = calendar.dateComponents([.year, .month, .day], from: self)
        return String(format: "%04d-%02d-%02d", c.year ?? 2000, c.month ?? 1, c.day ?? 1)
    }
}
