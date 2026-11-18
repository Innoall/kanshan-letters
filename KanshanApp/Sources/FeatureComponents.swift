import SwiftUI
import UIKit

struct FeatureScreen<Content: View>: View {
    let title: String
    var subtitle: String? = nil
    var showBackButton = false
    var badge: String? = nil
    var snowflakes: Int? = nil
    let content: Content
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: AppStore

    init(title: String, subtitle: String? = nil, showBackButton: Bool = false, badge: String? = nil, snowflakes: Int? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.subtitle = subtitle
        self.showBackButton = showBackButton
        self.badge = badge
        self.snowflakes = snowflakes
        self.content = content()
    }
    var body: some View {
        NavigationStack {
            ZStack {
                FigmaPageBackground()
                VStack(spacing: 0) {
                    HStack(spacing: 13) {
                        Button { dismiss() } label: {
                            FigmaIcon(name: "back", size: 18, color: KColor.ink).frame(width: 38, height: 38)
                                .background(.white.opacity(0.96), in: Circle())
                                .overlay(Circle().stroke(KColor.line.opacity(0.6), lineWidth: 0.6))
                        }.accessibilityLabel(showBackButton ? "返回上一页" : "回到小屋")
                        Text(title).font(.system(size: 18, weight: .medium, design: .serif)).foregroundStyle(KColor.ink)
                            .lineLimit(1).minimumScaleFactor(0.8)
                        Spacer(minLength: 0)
                        if let badge {
                            HStack(spacing: 6) {
                                FigmaIcon(name: "mail", size: 13, color: KColor.blue)
                                Text(badge).font(.system(size: 11)).foregroundStyle(KColor.ink)
                            }.padding(.horizontal, 11).padding(.vertical, 8)
                                .background(.white, in: Capsule()).overlay(Capsule().stroke(KColor.line, lineWidth: 1))
                        } else if let snowflakes {
                            SnowflakeBadge(count: snowflakes)
                        }
                    }.padding(.horizontal, 16).padding(.top, 7).padding(.bottom, 10)
                    content
                }
            }
            .overlay(alignment: .top) {
                if let toast = store.toast {
                    ToastView(toast: toast).padding(.top, 8)
                        .id(toast.id).transition(.move(edge: .top).combined(with: .opacity))
                        .zIndex(8).onTapGesture { store.clearToast() }
                }
            }
            .animation(.spring(response: 0.4, dampingFraction: 0.85), value: store.toast)
            .toolbar(.hidden, for: .navigationBar)
        }.tint(KColor.ink)
    }
}

struct PaperPanel<Content: View>: View {
    let content: Content
    var tint: Color = .white
    init(tint: Color = .white, @ViewBuilder content: () -> Content) {
        self.tint = tint
        self.content = content()
    }
    var body: some View {
        content.padding(16).frame(maxWidth: .infinity, alignment: .leading)
            .background(tint.opacity(0.9), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(KColor.line, lineWidth: 1))
    }
}

struct FeatureChip: View {
    let text: String
    var symbol: String? = nil
    var selected = false
    var action: (() -> Void)? = nil
    var body: some View {
        Group {
            if let action { Button(action: action) { label } }
            else { label }
        }.buttonStyle(.plain)
    }
    private var label: some View {
        HStack(spacing: 6) {
            if let symbol { Image(systemName: symbol).font(.system(size: 11, weight: .medium)) }
            Text(text).font(.system(size: 13, weight: selected ? .semibold : .regular))
        }.foregroundStyle(selected ? KColor.ink : KColor.muted)
            .padding(.horizontal, 14).padding(.vertical, 10)
            .background(selected ? KColor.blue.opacity(0.17) : Color(red: 0.96, green: 0.98, blue: 1), in: Capsule())
            .overlay(Capsule().stroke(selected ? KColor.blue.opacity(0.5) : KColor.line.opacity(0.65), lineWidth: 1))
    }
}

struct SnowflakeBadge: View {
    let count: Int
    var body: some View {
        HStack(spacing: 5) {
            FigmaIcon(name: "snowflake", size: 14, color: KColor.blue)
            Text(count.formatted()).font(.system(size: 14, weight: .semibold, design: .rounded)).monospacedDigit()
        }.font(.system(size: 13)).foregroundStyle(KColor.ink)
            .padding(.horizontal, 12).padding(.vertical, 8)
            .background(.white, in: Capsule())
            .overlay(Capsule().stroke(KColor.line.opacity(0.6), lineWidth: 1))
    }
}

struct FeatureHeading: View {
    let title: String
    var subtitle: String? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title).font(.system(size: 24, weight: .medium, design: .serif)).foregroundStyle(KColor.ink)
            if let subtitle { Text(subtitle).font(.system(size: 13)).foregroundStyle(KColor.muted).lineSpacing(4) }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct EmptyMoment: View {
    let symbol: String
    let title: String
    let subtitle: String
    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: symbol).font(.system(size: 29, weight: .light)).foregroundStyle(KColor.blue)
                .frame(width: 76, height: 76).background(.white.opacity(0.7), in: Circle())
            Text(title).font(.system(size: 18, weight: .medium, design: .serif)).foregroundStyle(KColor.ink)
            Text(subtitle).font(.system(size: 13)).foregroundStyle(KColor.muted).multilineTextAlignment(.center).lineSpacing(5)
        }.padding(26).frame(maxWidth: .infinity)
    }
}

struct FeatureArt: View {
    let name: String
    var height: CGFloat = 100
    var body: some View {
        Image(name).resizable().scaledToFit().frame(maxWidth: .infinity).frame(height: height)
    }
}

struct FeaturePrimaryButton: View {
    let title: String
    var symbol: String? = nil
    var disabled = false
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(title)
                if let symbol { Image(systemName: symbol) }
            }.font(.system(size: 15, weight: .semibold)).foregroundStyle(disabled ? KColor.muted : .white)
                .frame(maxWidth: .infinity).padding(.vertical, 16)
                .background(disabled ? KColor.line.opacity(0.55) : KColor.blue, in: Capsule())
        }.buttonStyle(BouncyButtonStyle()).disabled(disabled)
    }
}

func companionOutfitImage(_ item: ShopItem?) -> String {
    guard let item else { return "character_standing" }
    switch item.artName {
    case "outfit_scarf_red": return "character_scarf"
    case "outfit_hat": return "character_hat"
    case "outfit_bell": return "character_bell"
    case "outfit_bandana": return "character_bandana"
    case "outfit_goggles": return "character_goggles"
    case "outfit_sweater": return "character_sweater"
    default: return "character_standing"
    }
}

@MainActor
func routeFromFeature(_ sheet: AppSheet, store: AppStore) {
    store.presentedSheet = nil
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { store.open(sheet) }
}

/// One normalized drawing is shared by the wardrobe and the room. Product
/// thumbnails are never used in place of the six supplied dressed characters.
@MainActor
enum CompanionArtwork {
    private static var frames: [String: UIImage] = [:]
    private static let sourceBounds: [String: CGRect] = [
        "character_scarf": CGRect(x: 54, y: 98, width: 824, height: 1517),
        "character_hat": CGRect(x: 57, y: 26, width: 794, height: 1608),
        "character_bell": CGRect(x: 1, y: 0, width: 926, height: 1694),
        "character_bandana": CGRect(x: 3, y: 0, width: 919, height: 1695),
        "character_goggles": CGRect(x: 8, y: 2, width: 909, height: 1689),
        "character_sweater": CGRect(x: 8, y: 11, width: 896, height: 1661),
        "outfit_scarf_blue": CGRect(x: 166, y: 171, width: 907, height: 1000),
        "outfit_star": CGRect(x: 105, y: 385, width: 1043, height: 534)
    ]
    static func fullBodyName(for artName: String?) -> String? {
        switch artName {
        case "outfit_scarf_red": return "character_scarf"
        case "outfit_hat": return "character_hat"
        case "outfit_bell": return "character_bell"
        case "outfit_bandana": return "character_bandana"
        case "outfit_goggles": return "character_goggles"
        case "outfit_sweater": return "character_sweater"
        default: return nil
        }
    }
    static func frame(for artName: String?) -> UIImage {
        let key = artName ?? "bare"
        if let cached = frames[key] { return cached }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 3
        let image = UIGraphicsImageRenderer(size: CGSize(width: 320, height: 320), format: format).image { _ in
            if let fullBody = fullBodyName(for: artName), let source = cropped(fullBody) {
                let height: CGFloat = 280
                let width = height * source.size.width / source.size.height
                source.draw(in: CGRect(x: 157.5 - width / 2, y: 24, width: width, height: height))
            } else {
                // These coordinates are the original animation's common foot
                // canvas: visible body y=24...304, pivot at (160,303).
                UIImage(named: "character_standing_compact")?.draw(in: CGRect(x: 81, y: 24, width: 153, height: 280))
                switch artName {
                case "outfit_scarf_blue":
                    draw("outfit_scarf_blue", width: 112, at: CGPoint(x: 160, y: 176))
                case "outfit_star":
                    draw("outfit_star", width: 53, at: CGPoint(x: 197, y: 49))
                case "outfit_gloves":
                    if let source = UIImage(named: "outfit_gloves")?.cgImage {
                        for (rect, x) in [(CGRect(x: 53, y: 256, width: 573, height: 754), CGFloat(75)),
                                          (CGRect(x: 627, y: 256, width: 574, height: 754), CGFloat(204))] {
                            if let glove = source.cropping(to: rect) {
                                UIImage(cgImage: glove).draw(in: CGRect(x: x, y: 181, width: 42, height: 55.3))
                            }
                        }
                    }
                default: break
                }
            }
        }
        frames[key] = image
        return image
    }
    static func portrait(for artName: String?) -> UIImage {
        let image = frame(for: artName)
        let scale = image.scale
        guard let crop = image.cgImage?.cropping(to: CGRect(x: 0, y: 24 * scale, width: 320 * scale, height: 280 * scale)) else { return image }
        return UIImage(cgImage: crop, scale: scale, orientation: .up)
    }
    private static func cropped(_ name: String) -> UIImage? {
        guard let image = UIImage(named: name) else { return nil }
        guard let rect = sourceBounds[name], let cgImage = image.cgImage?.cropping(to: rect) else { return image }
        return UIImage(cgImage: cgImage)
    }
    private static func draw(_ name: String, width: CGFloat, at center: CGPoint) {
        guard let image = cropped(name) else { return }
        let height = width * image.size.height / image.size.width
        image.draw(in: CGRect(x: center.x - width / 2, y: center.y - height / 2, width: width, height: height))
    }
}

struct CompanionPortrait: View {
    var item: ShopItem?
    var height: CGFloat = 220
    var body: some View {
        Image(uiImage: CompanionArtwork.portrait(for: item?.artName)).resizable().interpolation(.high)
            .frame(width: height * 320 / 280, height: height)
    }
}

/// Curated links supplied for the product, kept separate from retrieved sources.
struct CharacterReadingPanel: View {
    let destinationID: String
    private var references: [CharacterReference] { CharacterContent.readingLinks(for: destinationID) }
    var body: some View {
        if !references.isEmpty {
            PaperPanel(tint: KColor.cream) {
                VStack(alignment: .leading, spacing: 13) {
                    Label("看山收好的延伸阅读", systemImage: "book.closed")
                        .font(.system(size: 13, weight: .medium)).foregroundStyle(KColor.ink)
                    ForEach(references) { reference in
                        if let url = reference.url {
                            Link(destination: url) {
                                HStack(alignment: .top, spacing: 8) {
                                    Text(reference.title).font(.system(size: 13)).multilineTextAlignment(.leading)
                                    Spacer(minLength: 5)
                                    Image(systemName: "arrow.up.right").font(.system(size: 11))
                                }.foregroundStyle(KColor.ink).padding(.vertical, 5)
                            }.accessibilityIdentifier("reading-\(reference.id)")
                        }
                    }
                    Text("跳转到知乎阅读，部分内容可能需要登录。")
                        .font(.system(size: 10)).foregroundStyle(KColor.muted)
                }
            }
        }
    }
}


func isFirstLetter(_ letter: Letter) -> Bool {
    ["home", "welcome"].contains(letter.destinationID)
}

func letterCollectionLabel(_ letter: Letter, destination: Destination?) -> String {
    if isFirstLetter(letter) { return "初见来信" }
    if letter.presetKind != nil { return destination?.kind == .place ? "想象小信" : "预设陪伴信" }
    if letter.isSample { return destination?.kind == .place ? "想象小信" : "离线小信" }
    return destination?.kind == .place ? "地点" : "话题"
}
