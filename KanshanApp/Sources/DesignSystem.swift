import SwiftUI
import UIKit

enum KColor {
    static let ink = Color(red: 0.290196, green: 0.309804, blue: 0.341176)
    static let muted = Color(red: 0.53, green: 0.57, blue: 0.62)
    static let blue = Color(red: 0.360784, green: 0.572549, blue: 0.768627)
    static let cream = Color(red: 0.98, green: 0.95, blue: 0.89)
    static let paper = Color(red: 0.98, green: 0.99, blue: 1)
    static let line = Color(red: 0.84, green: 0.90, blue: 0.96)
}

/// The final Figma pages use white paper with blue, butter and peach light.
struct FigmaPageBackground: View {
    var body: some View {
        GeometryReader { geometry in
            Image("ui_page_background").resizable().scaledToFill()
                .frame(width: geometry.size.width, height: geometry.size.height).clipped()
        }.ignoresSafeArea().allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct KanshanAvatar: View {
    var size: CGFloat = 40
    var body: some View {
        Image("ui_avatar_kanshan").resizable().scaledToFit()
            .frame(width: size, height: size).clipShape(Circle())
            .accessibilityHidden(true)
    }
}

struct FigmaIcon: View {
    let name: String
    var size: CGFloat = 24
    var color: Color = KColor.ink
    var body: some View {
        Image("ui_icon_\(name)").renderingMode(.template).resizable().scaledToFit()
            .frame(width: size, height: size).foregroundStyle(color).accessibilityHidden(true)
    }
}

struct KCard<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        content.padding(20).background(.white.opacity(0.85), in: RoundedRectangle(cornerRadius: 24))
            .overlay(RoundedRectangle(cornerRadius: 24).stroke(KColor.line.opacity(0.7), lineWidth: 1))
    }
}
struct KButton: View {
    let title: String
    var symbol: String? = nil
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) { Text(title); if let symbol { Image(systemName: symbol) } }
                .font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
                .frame(maxWidth: .infinity).padding(.vertical, 16)
                .background(KColor.blue, in: Capsule())
        }.buttonStyle(BouncyButtonStyle())
    }
}
struct KIconButton: View {
    let symbol: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 19, weight: .regular))
                .foregroundStyle(KColor.ink).frame(width: 46, height: 46)
                .background(.white.opacity(0.82), in: Circle())
                .overlay(Circle().stroke(KColor.line.opacity(0.8), lineWidth: 1))
        }.buttonStyle(BouncyButtonStyle())
    }
}
struct SectionHeading: View {
    let title: String
    var subtitle: String? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title).font(.system(size: 23, weight: .medium, design: .serif))
            if let subtitle { Text(subtitle).font(.system(size: 12)).foregroundStyle(KColor.muted) }
        }.foregroundStyle(KColor.ink)
    }
}
struct BouncyButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.scaleEffect(configuration.isPressed ? 0.94 : 1)
            .opacity(configuration.isPressed ? 0.8 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.6), value: configuration.isPressed)
    }
}
@MainActor
enum Haptic {
    static func tap(enabled: Bool = true) { if enabled { UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.7) } }
    static func success(enabled: Bool = true) { if enabled { UINotificationFeedbackGenerator().notificationOccurred(.success) } }
}
struct ToastView: View {
    let toast: ToastMessage
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: toast.symbol).foregroundStyle(Color(red: 0.4, green: 0.62, blue: 0.76))
            Text(toast.text).font(.system(size: 13, weight: .medium)).lineLimit(3)
        }.foregroundStyle(KColor.ink).padding(.horizontal, 18).padding(.vertical, 14)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(.white.opacity(0.8)))
            .shadow(color: .black.opacity(0.08), radius: 18, y: 6).padding(.horizontal, 24)
            .accessibilityIdentifier("app.toast")
    }
}
