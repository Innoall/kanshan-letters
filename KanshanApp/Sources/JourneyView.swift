import SwiftUI

struct JourneyView: View {
    @EnvironmentObject private var store: AppStore
    @State private var surprise = false
    @State private var selectedPlace = "dali"
    @State private var topic: Destination?
    @State private var footprints = false
    @State private var recall = false
    @State private var note = ""
    @State private var showNote = false
    private let clock = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    private var visitedPlaces: [Destination] { store.visitedDestinationIDs.compactMap { store.destination($0) }.filter { $0.kind == .place } }

    var body: some View {
        FeatureScreen(title: "看山的旅行") {
            ScrollView {
                VStack(alignment: .leading, spacing: 25) {
                    HStack {
                        Text("T R A V E L").font(.system(size: 10, weight: .medium)).tracking(3).foregroundStyle(KColor.muted)
                        Spacer()
                        SnowflakeBadge(count: store.snowflakes)
                    }
                    if let journey = store.journey { currentJourney(journey) }
                    else if store.isCompletingJourney {
                        PaperPanel {
                            VStack(spacing: 18) {
                                Image(systemName: "envelope.badge").font(.system(size: 34, weight: .light)).foregroundStyle(KColor.blue)
                                Text("看山正把见闻写进信里…").font(.system(size: 18, design: .serif)).foregroundStyle(KColor.ink)
                                ProgressView()
                            }.frame(maxWidth: .infinity).padding(.vertical, 28)
                        }
                    } else {
                        FeatureHeading(title: "这次去哪儿走走？", subtitle: "把一点好奇，一点心事，交给看山。")
                        HStack(spacing: 8) {
                            FeatureChip(text: "我来选", symbol: "hand.point.up", selected: !surprise) { withAnimation { surprise = false } }
                            FeatureChip(text: "让看山自己决定", symbol: "sparkles", selected: surprise) { withAnimation { surprise = true } }
                            Spacer(minLength: 0)
                        }
                        if surprise { surpriseCard }
                        else {
                            HStack {
                                VStack(alignment: .leading, spacing: 5) {
                                    Text("话题小镇").font(.system(size: 17, weight: .medium, design: .serif)).foregroundStyle(KColor.ink)
                                    Text("替你打听，也替你惦记").font(.system(size: 12)).foregroundStyle(KColor.muted)
                                }
                                Spacer()
                                Text("很快带信回来").font(.system(size: 10)).foregroundStyle(KColor.muted).padding(8).background(.white.opacity(0.6), in: Capsule())
                            }
                            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                                ForEach(store.destinations.filter { $0.kind == .topic }) { destination in
                                    Button { topic = destination } label: { topicCard(destination) }.buttonStyle(.plain)
                                        .accessibilityIdentifier("destination-\(destination.id)")
                                }
                            }
                            HStack {
                                Text("真实地点").font(.system(size: 17, weight: .medium, design: .serif)).foregroundStyle(KColor.ink)
                                Spacer()
                                Button { footprints = true } label: { Label("足迹", systemImage: "map").font(.system(size: 12)).foregroundStyle(KColor.muted) }
                            }.padding(.top, 3)
                            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                                ForEach(store.destinations.filter { $0.kind == .place }) { destination in
                                    Button {
                                        if store.isDestinationUnlocked(destination.id) { withAnimation { selectedPlace = destination.id } }
                                        else { store.showToast("留下一句温柔的话，就能解锁瑞士。", symbol: "lock.open") }
                                    } label: { placeCard(destination) }.buttonStyle(.plain)
                                }
                            }
                            if let place = store.destination(selectedPlace) {
                                PaperPanel(tint: KColor.cream) {
                                    VStack(alignment: .leading, spacing: 13) {
                                        HStack {
                                            Label("慢旅行", systemImage: "clock").font(.system(size: 13, weight: .medium))
                                            Spacer()
                                            Text("约 30 分钟").font(.system(size: 12)).foregroundStyle(KColor.muted)
                                        }.foregroundStyle(KColor.ink)
                                        Text("它会在真实时间里慢慢走一走。离开 App 也没关系，回来时进度会接着走。")
                                            .font(.system(size: 12)).foregroundStyle(KColor.muted).lineSpacing(5)
                                        FeaturePrimaryButton(title: "送看山去\(place.name.components(separatedBy: " · ").first ?? place.name)", symbol: "arrow.up.right") {
                                            store.startJourney(destinationID: place.id)
                                        }.accessibilityIdentifier("start-place-journey")
                                        CharacterReadingPanel(destinationID: place.id)
                                    }
                                }
                            }
                        }
                    }
                    if !visitedPlaces.isEmpty {
                        Button { footprints = true } label: {
                            HStack { Image(systemName: "map"); Text("看看山留下的足迹"); Spacer(); Text("\(visitedPlaces.count) 处"); Image(systemName: "chevron.right") }
                                .font(.system(size: 13)).foregroundStyle(KColor.muted).padding(18)
                                .background(.white.opacity(0.55), in: RoundedRectangle(cornerRadius: 18))
                        }
                    }
                }.padding(22).padding(.bottom, 24)
            }
            .onReceive(clock) { date in store.finishJourneyIfNeeded(now: date) }
            .sheet(item: $topic) { destination in TopicVisitView(destination: destination).environmentObject(store) }
            .sheet(isPresented: $footprints) { FootprintsView().environmentObject(store) }
            .alert("要叫看山现在回来吗？", isPresented: $recall) {
                Button("再等等", role: .cancel) { }
                Button("叫它回来") { store.recallJourney() }
            } message: { Text("这次旅行会中断，它会直接回家陪你。") }
            .alert("给看山留言", isPresented: $showNote) {
                TextField("路上小心，早点回来。", text: $note)
                Button("贴在门口") { if !note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { store.leaveMessage(note); note = "" } else { store.showToast("写下一句话，再贴到门口吧。", symbol: "square.and.pencil") } }
                Button("先不留了", role: .cancel) { }
            } message: { Text("它回家后会看到。") }
        }
    }
    private var surpriseCard: some View {
        PaperPanel {
            VStack(alignment: .leading, spacing: 20) {
                HStack { FeatureArt(name: "character_hat", height: 145); VStack(alignment: .leading, spacing: 10) {
                    Text("这次我来挑！").font(.system(size: 23, weight: .medium, design: .serif)).foregroundStyle(KColor.ink)
                    Text("带着你的近况，\n和我的一点点好奇。")
                        .font(.system(size: 13)).foregroundStyle(KColor.muted).lineSpacing(6)
                } }
                if !store.travelPlans.isEmpty {
                    Text("小本子里还记着").font(.system(size: 11)).foregroundStyle(KColor.muted)
                    ForEach(Array(store.travelPlans.prefix(3)), id: \.self) { Text("· \($0)").font(.system(size: 13)).foregroundStyle(KColor.ink) }
                }
                FeaturePrimaryButton(title: "送看山出门", symbol: "sparkles") {
                    let candidates = store.destinations.filter { store.isDestinationUnlocked($0.id) }
                    if let chosen = candidates.randomElement() { store.startJourney(destinationID: chosen.id, surprise: true) }
                }
                Text("目的地先保密，等它带信回来告诉你。")
                    .font(.system(size: 11)).foregroundStyle(KColor.muted).frame(maxWidth: .infinity)
            }
        }
    }
    private func topicCard(_ destination: Destination) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Image(systemName: destination.symbol).font(.system(size: 23, weight: .light)).foregroundStyle(KColor.ink)
                .frame(width: 43, height: 43).background(KColor.blue.opacity(0.16), in: Circle())
            Text(destination.name.replacingOccurrences(of: "小镇", with: "")).font(.system(size: 16, weight: .medium, design: .serif)).foregroundStyle(KColor.ink)
            Text(destination.subtitle).font(.system(size: 10)).foregroundStyle(KColor.muted).lineLimit(1).minimumScaleFactor(0.8)
        }.padding(17).frame(maxWidth: .infinity, alignment: .leading)
            .background(.white.opacity(0.75), in: RoundedRectangle(cornerRadius: 22))
            .overlay(RoundedRectangle(cornerRadius: 22).stroke(KColor.line.opacity(0.7)))
    }
    private func placeCard(_ destination: Destination) -> some View {
        let unlocked = store.isDestinationUnlocked(destination.id)
        return VStack(alignment: .leading, spacing: 0) {
            ZStack {
                if let photo = destination.photoName { Image(photo).resizable().scaledToFill() }
                else { LinearGradient(colors: [KColor.blue.opacity(0.4), KColor.cream], startPoint: .top, endPoint: .bottom); Image(systemName: "mountain.2").font(.system(size: 44, weight: .ultraLight)).foregroundStyle(.white) }
            }.frame(height: 108).frame(maxWidth: .infinity).clipped()
                .overlay(alignment: .topTrailing) {
                    if !unlocked { Image(systemName: "lock.fill").font(.system(size: 11)).padding(8).background(.ultraThinMaterial, in: Circle()).padding(8) }
                    else if selectedPlace == destination.id { Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).padding(7).background(.white, in: Circle()).padding(8) }
                }
            VStack(alignment: .leading, spacing: 5) {
                Text(destination.name).font(.system(size: 13, weight: .medium)).foregroundStyle(KColor.ink)
                Text(unlocked ? destination.subtitle : "留下温柔的话后解锁").font(.system(size: 10)).foregroundStyle(KColor.muted).lineLimit(1)
            }.padding(12)
        }.background(.white.opacity(0.8)).clipShape(RoundedRectangle(cornerRadius: 19))
            .overlay(RoundedRectangle(cornerRadius: 19).stroke(selectedPlace == destination.id && unlocked ? KColor.blue : KColor.line.opacity(0.6), lineWidth: selectedPlace == destination.id && unlocked ? 2 : 1))
            .opacity(unlocked ? 1 : 0.65)
    }
    private func currentJourney(_ journey: Journey) -> some View {
        TimelineView(.periodic(from: .now, by: 1)) { timeline in
            let remaining = max(0, journey.returnsAt.timeIntervalSince(timeline.date))
            let total = max(1, journey.returnsAt.timeIntervalSince(journey.startedAt))
            let progress = min(1, max(0, 1 - remaining / total))
            VStack(spacing: 24) {
                FeatureHeading(title: "看山正在路上", subtitle: journey.isSurprise ? "目的地先保密，回来时讲给你听。" : (store.currentDestination?.name ?? "一次小小的旅行"))
                ZStack {
                    Circle().stroke(KColor.blue.opacity(0.16), lineWidth: 8)
                    Circle().trim(from: 0, to: progress).stroke(KColor.blue.opacity(0.8), style: StrokeStyle(lineWidth: 8, lineCap: .round)).rotationEffect(.degrees(-90))
                    VStack(spacing: 10) {
                        Image(systemName: "suitcase.rolling").font(.system(size: 37, weight: .ultraLight)).foregroundStyle(KColor.ink)
                        Text(remaining >= 60 ? "\(Int(ceil(remaining / 60))) 分钟" : "\(Int(ceil(remaining))) 秒")
                            .font(.system(size: 26, weight: .medium, design: .rounded)).monospacedDigit().foregroundStyle(KColor.ink)
                        Text("之后，带信回家").font(.system(size: 11)).foregroundStyle(KColor.muted)
                    }
                }.frame(width: 206, height: 206).padding(.vertical, 12)
                PaperPanel(tint: KColor.cream) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("NOTE").font(.system(size: 9, weight: .medium)).tracking(3).foregroundStyle(KColor.muted)
                        Text(journey.isSurprise ? "这次去哪儿先不告诉你。\n记得给我留一点晚饭呀。" : "我去\(store.currentDestination?.name ?? "远处")走一走。\n小屋先交给你啦。")
                            .font(.system(size: 19, design: .serif)).lineSpacing(8).foregroundStyle(KColor.ink)
                        Text("— 看山").font(.system(size: 12, design: .serif)).foregroundStyle(KColor.muted).frame(maxWidth: .infinity, alignment: .trailing)
                    }
                }
                HStack(spacing: 12) {
                    FeaturePrimaryButton(title: "留一句话", symbol: "square.and.pencil") { showNote = true }
                    Button("叫它回来") { recall = true }.font(.system(size: 13)).foregroundStyle(KColor.muted).padding(15)
                }
            }
        }
    }
}

private struct TopicVisitView: View {
    let destination: Destination
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var question = ""
    var body: some View {
        FeatureScreen(title: destination.name) {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Image(systemName: destination.symbol).font(.system(size: 40, weight: .ultraLight)).foregroundStyle(KColor.blue).padding(.top, 14)
                    FeatureHeading(title: "选一个想问的问题", subtitle: "看山会去转一小圈，很快就带信回来。")
                    ForEach(destination.prompts, id: \.self) { prompt in
                        Button { start(prompt) } label: {
                            HStack(spacing: 14) {
                                Text(prompt).font(.system(size: 15)).foregroundStyle(KColor.ink).multilineTextAlignment(.leading)
                                Spacer(minLength: 6)
                                Image(systemName: "arrow.up.right").font(.system(size: 12)).foregroundStyle(KColor.muted)
                            }.padding(19).background(.white.opacity(0.8), in: RoundedRectangle(cornerRadius: 18))
                                .overlay(RoundedRectangle(cornerRadius: 18).stroke(KColor.line.opacity(0.6)))
                        }.buttonStyle(.plain)
                    }
                    Text("也可以带上你自己的问题").font(.system(size: 12)).foregroundStyle(KColor.muted).padding(.top, 6)
                    TextField("最近有什么放不下的事？", text: $question, axis: .vertical).lineLimit(2...4).font(.system(size: 14)).padding(17).background(.white, in: RoundedRectangle(cornerRadius: 18))
                        .onChange(of: question) { _, value in if value.count > 200 { question = String(value.prefix(200)) } }
                    FeaturePrimaryButton(title: "交给看山带去", symbol: "paperplane", disabled: question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) { start(question) }
                    CharacterReadingPanel(destinationID: destination.id)
                }.padding(24)
            }
        }
    }
    private func start(_ prompt: String) { store.startJourney(destinationID: destination.id, question: prompt); dismiss() }
}

struct FootprintsView: View {
    @EnvironmentObject private var store: AppStore
    @State private var selected: String?
    private var visited: [Destination] { store.visitedDestinationIDs.compactMap { store.destination($0) }.filter { $0.kind == .place } }
    var body: some View {
        FeatureScreen(title: "足迹地图") {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    FeatureHeading(title: "小小的脚印，慢慢变多", subtitle: "每一个去过的地方，都有一封信记得。")
                    ZStack {
                        RoundedRectangle(cornerRadius: 30).fill(KColor.blue.opacity(0.14))
                        Canvas { context, size in
                            var path = Path()
                            path.move(to: CGPoint(x: size.width * 0.13, y: size.height * 0.72))
                            path.addCurve(to: CGPoint(x: size.width * 0.85, y: size.height * 0.26), control1: CGPoint(x: size.width * 0.8, y: size.height * 0.9), control2: CGPoint(x: size.width * 0.25, y: size.height * 0.13))
                            context.stroke(path, with: .color(KColor.blue.opacity(0.6)), style: StrokeStyle(lineWidth: 2, dash: [3, 7]))
                        }.padding(15)
                        Image(systemName: "mountain.2").font(.system(size: 80, weight: .ultraLight)).foregroundStyle(.white.opacity(0.75)).offset(x: 50, y: -25)
                        if visited.isEmpty {
                            VStack(spacing: 10) {
                                Image(systemName: "pawprint").font(.system(size: 25)).foregroundStyle(KColor.blue)
                                Text("第一枚脚印，还在等你。")
                                    .font(.system(size: 14, design: .serif)).foregroundStyle(KColor.ink)
                            }
                        } else {
                            ForEach(Array(visited.enumerated()), id: \.element.id) { index, place in
                                Button { selected = place.id } label: {
                                    VStack(spacing: 4) {
                                        Image(systemName: "mappin.circle.fill").font(.system(size: 28)).foregroundStyle(selected == place.id ? KColor.ink : KColor.blue)
                                        Text(place.name.components(separatedBy: " · ").first ?? place.name).font(.system(size: 10, weight: .medium)).foregroundStyle(KColor.ink)
                                    }.padding(6).background(.white.opacity(0.8), in: RoundedRectangle(cornerRadius: 13))
                                }.offset(x: CGFloat((index % 3) - 1) * 88, y: CGFloat(index % 2 == 0 ? 45 : -45))
                            }
                        }
                    }.frame(height: 235)
                    if let selected, let place = store.destination(selected) {
                        PaperPanel(tint: KColor.cream) {
                            HStack(spacing: 13) {
                                Image(systemName: place.symbol).font(.system(size: 23, weight: .light)).foregroundStyle(KColor.blue)
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(place.name).font(.system(size: 15, weight: .medium, design: .serif)).foregroundStyle(KColor.ink)
                                    Text("那里的风景，收在来信里。").font(.system(size: 11)).foregroundStyle(KColor.muted)
                                }
                                Spacer()
                                Button("去看信") { routeFromFeature(.mailbox, store: store) }.font(.system(size: 12)).foregroundStyle(KColor.ink)
                            }
                        }
                    }
                    Text("去过的地方 · \(visited.count)").font(.system(size: 14, weight: .medium)).foregroundStyle(KColor.ink)
                    ForEach(visited) { place in
                        HStack(spacing: 13) {
                            Image(systemName: place.symbol).font(.system(size: 22, weight: .light)).foregroundStyle(KColor.blue).frame(width: 38)
                            VStack(alignment: .leading, spacing: 5) {
                                Text(place.name).font(.system(size: 15)).foregroundStyle(KColor.ink)
                                if let letter = store.letters.first(where: { $0.destinationID == place.id }) {
                                    Text(letter.date.formatted(date: .abbreviated, time: .shortened)).font(.system(size: 11)).foregroundStyle(KColor.muted)
                                }
                            }
                            Spacer()
                            Button("去信箱") { routeFromFeature(.mailbox, store: store) }.font(.system(size: 12)).foregroundStyle(KColor.muted)
                        }.padding(17).background(.white.opacity(0.7), in: RoundedRectangle(cornerRadius: 19))
                    }
                    Text("地图用来收藏足迹，位置为示意。")
                        .font(.system(size: 10)).foregroundStyle(KColor.muted).frame(maxWidth: .infinity)
                }.padding(24)
            }
        }
    }
}
