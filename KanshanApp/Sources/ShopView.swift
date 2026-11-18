import SwiftUI

struct ShopView: View {
    @EnvironmentObject private var store: AppStore
    @State private var category: ItemCategory = .food
    @State private var buying: ShopItem?
    private var products: [ShopItem] { store.items.filter { item in (category == .food ? item.category == .food : item.category != .food) && !item.tripOnly } }
    var body: some View {
        FeatureScreen(title: "小屋商店") {
            ScrollView {
                VStack(alignment: .leading, spacing: 23) {
                    HStack {
                        FeatureHeading(title: "给平常日子，添点甜。", subtitle: "每一片雪花，都是一起度过的时间。")
                        SnowflakeBadge(count: store.snowflakes)
                    }
                    HStack(spacing: 9) {
                        FeatureChip(text: "食物", symbol: "carrot", selected: category == .food) { withAnimation { category = .food } }
                        FeatureChip(text: "装扮", symbol: "tshirt", selected: category != .food) { withAnimation { category = .accessory } }
                        Spacer()
                        Button { routeFromFeature(.tasks, store: store) } label: { Text("去攒雪花").font(.system(size: 11)).foregroundStyle(KColor.muted) }
                    }
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 15) {
                        ForEach(products) { item in productCard(item) }
                    }
                    HStack(spacing: 8) {
                        Image(systemName: "heart").font(.system(size: 12))
                        Text("好吃的不用一次买很多，它喜欢和你一起慢慢吃。")
                            .font(.system(size: 11)).lineSpacing(4)
                    }.foregroundStyle(KColor.muted).padding(.horizontal, 4)
                }.padding(22).padding(.bottom, 20)
            }
            .confirmationDialog(buying.map { "买下\($0.name)？" } ?? "要买下它吗？", isPresented: Binding(get: { buying != nil }, set: { if !$0 { buying = nil } }), titleVisibility: .visible) {
                if let item = buying {
                    Button("用 \(item.price) 雪花买下") { store.buy(item.id); buying = nil }
                    Button("再想想", role: .cancel) { buying = nil }
                }
            } message: { Text("会放进你的背包，随时都能拿出来。") }
        }
    }
    private func productCard(_ item: ShopItem) -> some View {
        let count = store.inventory[item.id] ?? 0
        let owned = item.category != .food && count > 0
        return VStack(alignment: .leading, spacing: 12) {
            ZStack(alignment: .topTrailing) {
                RoundedRectangle(cornerRadius: 17).fill(KColor.cream.opacity(0.45))
                Image(item.artName).resizable().scaledToFit().padding(16)
                if count > 0 { Text(item.category == .food ? "×\(count)" : "已拥有").font(.system(size: 9, weight: .medium)).foregroundStyle(KColor.muted).padding(.horizontal, 8).padding(.vertical, 5).background(.white.opacity(0.85), in: Capsule()).padding(8) }
            }.frame(height: 120)
            Text(item.name).font(.system(size: 16, weight: .medium, design: .serif)).foregroundStyle(KColor.ink)
            Text(item.subtitle).font(.system(size: 10)).foregroundStyle(KColor.muted).lineLimit(2).frame(height: 27, alignment: .top)
            HStack {
                Label("\(item.price)", systemImage: "snowflake").font(.system(size: 12, weight: .medium)).foregroundStyle(KColor.ink)
                Spacer()
                Button { if !owned { buying = item } } label: {
                    Text(owned ? "买过啦" : "购买").font(.system(size: 11, weight: .medium)).foregroundStyle(KColor.ink).padding(.horizontal, 13).padding(.vertical, 9).background(owned ? KColor.line.opacity(0.3) : KColor.blue.opacity(0.28), in: Capsule())
                }.disabled(owned).accessibilityIdentifier("buy-\(item.id)")
            }
        }.padding(14).background(.white.opacity(0.82), in: RoundedRectangle(cornerRadius: 23))
            .overlay(RoundedRectangle(cornerRadius: 23).stroke(KColor.line.opacity(0.6)))
    }
}
