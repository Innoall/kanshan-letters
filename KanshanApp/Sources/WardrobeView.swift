import SwiftUI

struct WardrobeView: View {
    @EnvironmentObject private var store: AppStore
    @State private var filter = "全部"
    @State private var previewID: String?
    private var outfits: [ShopItem] {
        store.items.filter { item in
            item.category != .food && (filter == "全部" || (filter == "服饰" && item.category == .outfit) || (filter == "配饰" && item.category == .accessory))
        }
    }
    private var preview: ShopItem? { previewID.flatMap { store.item($0) } }
    private var wardrobeCount: Int { store.items.filter { $0.category != .food }.count }
    private var ownedCount: Int { store.items.filter { $0.category != .food && (store.inventory[$0.id] ?? 0) > 0 }.count }
    private let tileLine = Color(red: 0.87, green: 0.92, blue: 0.97)
    var body: some View {
        FeatureScreen(title: "衣柜", showBackButton: true, snowflakes: store.snowflakes) {
            ScrollView {
                VStack(spacing: 17) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 28).fill(Color(red: 0.93, green: 0.97, blue: 1))
                        CompanionPortrait(item: preview, height: 180).padding(.top, 13)
                            .id(previewID).transition(.opacity.combined(with: .scale(scale: 0.98)))
                    }.frame(maxWidth: .infinity).frame(height: 235)
                        .overlay(alignment: .topLeading) {
                            Text("点衣服可以先试穿").font(.system(size: 10)).foregroundStyle(KColor.muted)
                                .padding(.horizontal, 11).padding(.vertical, 6).background(.white, in: Capsule()).padding(14)
                        }
                        .overlay(alignment: .topTrailing) {
                            Button { withAnimation { previewID = nil }; store.equip(nil) } label: {
                                Text("不穿").font(.system(size: 13)).foregroundStyle(KColor.blue)
                                    .padding(.horizontal, 19).padding(.vertical, 8).background(.white, in: Capsule())
                                    .overlay(Capsule().stroke(KColor.blue, lineWidth: 1))
                            }.buttonStyle(.plain).padding(14)
                        }
                        .overlay(alignment: .bottomTrailing) {
                            if let preview, preview.id != store.equippedItemID {
                                if (store.inventory[preview.id] ?? 0) > 0 {
                                    Button("就穿这件") { store.equip(preview.id) }
                                        .font(.system(size: 12, weight: .medium)).foregroundStyle(.white)
                                        .padding(.horizontal, 16).padding(.vertical, 9).background(KColor.blue, in: Capsule())
                                        .buttonStyle(.plain).padding(13)
                                } else if !preview.tripOnly {
                                    Button {
                                        store.buy(preview.id)
                                        if (store.inventory[preview.id] ?? 0) > 0 { store.equip(preview.id) }
                                    } label: {
                                        Text("\(preview.price) 雪花 · 买下并穿上").font(.system(size: 11, weight: .medium)).foregroundStyle(.white)
                                            .padding(.horizontal, 13).padding(.vertical, 9).background(KColor.blue, in: Capsule())
                                    }.buttonStyle(.plain).padding(13)
                                }
                            }
                        }
                    HStack(spacing: 7) {
                        ForEach(["全部", "服饰", "配饰", "限定"], id: \.self) { value in
                            Button { withAnimation { filter = value } } label: {
                                Text(value == "限定" ? "限定皮肤" : value).font(.system(size: 11))
                                    .foregroundStyle(filter == value ? .white : KColor.muted)
                                    .padding(.horizontal, 13).padding(.vertical, 8)
                                    .background(filter == value ? KColor.ink : .white, in: Capsule())
                                    .overlay(Capsule().stroke(filter == value ? .clear : tileLine))
                            }.buttonStyle(.plain)
                        }
                        Spacer(minLength: 0)
                        Text("已拥有 \(ownedCount) / \(wardrobeCount)").font(.system(size: 9)).foregroundStyle(KColor.muted)
                    }
                    if filter == "限定" {
                        VStack(spacing: 10) {
                            Text("还没有限定皮肤").font(.system(size: 15, weight: .medium)).foregroundStyle(KColor.ink)
                            Text("特别的装扮，还在路上。")
                                .font(.system(size: 12)).foregroundStyle(KColor.muted)
                        }.frame(maxWidth: .infinity).padding(.vertical, 38).background(.white.opacity(0.75), in: RoundedRectangle(cornerRadius: 20))
                            .overlay(RoundedRectangle(cornerRadius: 20).stroke(tileLine))
                    } else {
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                            ForEach(outfits) { item in outfitTile(item) }
                        }
                    }
                }.padding(.horizontal, 16).padding(.top, 7).padding(.bottom, 16)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                FeaturePrimaryButton(title: "回家看看") { store.presentedSheet = nil }
                    .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 18)
                    .background(LinearGradient(colors: [.white.opacity(0.55), Color(red: 0.94, green: 0.97, blue: 1)], startPoint: .top, endPoint: .bottom))
            }
        }.onAppear { previewID = store.equippedItemID }
    }
    private func outfitTile(_ item: ShopItem) -> some View {
        let owned = (store.inventory[item.id] ?? 0) > 0
        return Button {
            withAnimation(.easeInOut(duration: 0.22)) { previewID = item.id }
            if item.tripOnly && !owned {
                store.showToast(item.id == "swiss_sweater" ? "去瑞士旅行后，看山会把它带回来。" : "去大理走走，看山会把它带回来。", symbol: "suitcase.rolling")
            }
        } label: {
            VStack(spacing: 7) {
                Image(item.artName).resizable().scaledToFit().frame(width: 54, height: 54)
                    .background(Color(red: 0.95, green: 0.96, blue: 0.97), in: Circle())
                Text(item.name).font(.system(size: 12)).foregroundStyle(KColor.ink).lineLimit(1)
                Text(store.equippedItemID == item.id ? "已穿上" : owned ? "已拥有" : item.tripOnly ? (item.id == "swiss_sweater" ? "去瑞士解锁" : "大理带回") : "\(item.price) 雪花")
                    .font(.system(size: 10)).foregroundStyle(store.equippedItemID == item.id ? KColor.blue : KColor.muted)
            }.padding(.vertical, 11).padding(.horizontal, 6).frame(maxWidth: .infinity).frame(height: 107)
                .background(.white, in: RoundedRectangle(cornerRadius: 17))
                .overlay(RoundedRectangle(cornerRadius: 17).stroke(previewID == item.id ? Color(red: 0.49, green: 0.71, blue: 0.94) : tileLine, lineWidth: previewID == item.id ? 2 : 1))
        }.buttonStyle(.plain).accessibilityIdentifier("outfit-\(item.id)")
    }
}
