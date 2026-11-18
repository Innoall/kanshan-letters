import SwiftUI

@main
struct KanshanApp: App {
    @StateObject private var store = AppStore()
    @Environment(\.scenePhase) private var scenePhase
    var body: some Scene {
        WindowGroup {
            AppRootView().environmentObject(store).preferredColorScheme(.light)
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active { store.finishJourneyIfNeeded() }
                }
        }
    }
}
struct AppRootView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.scenePhase) private var scenePhase
    @State private var chatDetent: PresentationDetent = .height(206)
    private var fullScreenSheet: Binding<AppSheet?> {
        Binding(get: { store.presentedSheet == .chat ? nil : store.presentedSheet }, set: { value in
            if value != nil || store.presentedSheet != .chat { store.presentedSheet = value }
        })
    }
    private var chatPresented: Binding<Bool> {
        Binding(get: { store.presentedSheet == .chat }, set: { presented in
            if !presented && store.presentedSheet == .chat { store.presentedSheet = nil }
        })
    }
    var body: some View {
        ZStack(alignment: .top) {
            if store.profile.onboardingCompleted {
                HomeView().transition(.opacity)
            } else {
                OnboardingView().transition(.opacity)
            }
            if let toast = store.toast {
                ToastView(toast: toast).padding(.top, 12)
                    .id(toast.id).transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(5).onTapGesture { store.clearToast() }
            }
        }
        .task { refreshArrivalReminder() }
        .onChange(of: store.journey?.id) { _, new in
            refreshArrivalReminder()
            if new != nil { playSound("departure") }
        }
        .onChange(of: store.letters.count) { old, new in
            if new > old { playSound("letter") }
        }
        .onChange(of: store.messages.last?.id) { _, _ in
            if store.messages.last?.speaker == .kanshan { playSound("reply") }
        }
        .onChange(of: store.equippedItemID) { old, new in
            if new != old, new != nil { playSound("sparkle") }
        }
        .onChange(of: store.checkedInDays.count) { old, new in
            if new > old { playSound("checkin") }
        }
        .onChange(of: store.claimedTaskCount) { old, new in
            if new > old { playSound("checkin") }
        }
        .onChange(of: store.soundEnabled) { _, enabled in
            SoundPlayer.shared.setAmbient(enabled: enabled && scenePhase == .active && store.profile.onboardingCompleted)
        }
        .onChange(of: scenePhase) { _, phase in
            SoundPlayer.shared.setAmbient(enabled: store.soundEnabled && phase == .active && store.profile.onboardingCompleted)
        }
        .animation(.easeInOut(duration: 0.35), value: store.profile.onboardingCompleted)
        .animation(.spring(response: 0.45, dampingFraction: 0.8), value: store.toast)
        .onChange(of: store.presentedSheet) { _, sheet in
            if sheet == .chat { chatDetent = .height(206) }
        }
        .sheet(isPresented: chatPresented) {
            ChatView(isCompact: chatDetent == .height(206), onExpand: { chatDetent = .large })
                .environmentObject(store)
                .presentationDetents([.height(206), .large], selection: $chatDetent)
                .presentationCornerRadius(30)
                .presentationDragIndicator(.visible)
        }
        .fullScreenCover(item: fullScreenSheet) { sheet in
            Group {
                switch sheet {
                case .chat: ChatView()
                case .journey: JourneyView()
                case .mailbox: MailboxView()
                case .wardrobe: WardrobeView()
                case .shop: ShopView()
                case .calendar: CalendarView()
                case .tasks: TasksView()
                case .settings: SettingsView()
                }
            }.environmentObject(store)
                .presentationCornerRadius(30)
                .presentationDragIndicator(.visible)
        }
    }
    private func playSound(_ name: String) {
        SoundPlayer.shared.play(name, enabled: store.soundEnabled && store.profile.onboardingCompleted && scenePhase == .active)
    }
    private func refreshArrivalReminder() {
        guard UserDefaults.standard.bool(forKey:"arrivalRemindersEnabled"),let journey=store.journey else {
            ArrivalNotifications.shared.cancelAll();return
        }
        ArrivalNotifications.shared.schedule(journey:journey,destinationName:store.currentDestination?.name ?? "这次旅行")
    }

}
