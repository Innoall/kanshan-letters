import SwiftUI

struct MailboxView: View {
    @EnvironmentObject private var store: AppStore
    @State private var selected: Letter?
    @State private var filter = "全部"
    @State private var showQuestion = false
    private var filtered: [Letter] {
        store.letters.filter { letter in
            guard filter != "全部" else { return true }
            return store.destination(letter.destinationID)?.kind == (filter == "话题" ? .topic : .place)
        }.sorted { $0.date > $1.date }
    }
    var body: some View {
        FeatureScreen(title: "信箱", showBackButton: true, badge: "\(store.letters.count) 封 · \(store.unreadCount) 未读") {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Button { showQuestion = true } label: {
                        HStack(spacing: 12) {
                            KanshanAvatar(size: 40)
                            VStack(alignment: .leading, spacing: 5) {
                                Text("看山带回一个问题")
                                    .font(.system(size: 15, weight: .medium)).foregroundStyle(KColor.ink)
                                Text("想听听你的回答").font(.system(size: 12)).foregroundStyle(KColor.muted)
                            }
                            Spacer(minLength: 3)
                            Text("去回答").font(.system(size: 12, weight: .medium)).foregroundStyle(.white)
                                .padding(.horizontal, 16).padding(.vertical, 9)
                                .background(Color(red: 0.35, green: 0.58, blue: 0.76), in: Capsule())
                        }.padding(.horizontal, 13).padding(.vertical, 14)
                            .background(Color(red: 0.92, green: 0.96, blue: 0.99).opacity(0.9), in: RoundedRectangle(cornerRadius: 23))
                    }.buttonStyle(.plain).accessibilityIdentifier("answer-question")
                    HStack {
                        Text("按时间排列").font(.system(size: 12)).foregroundStyle(KColor.muted)
                        Spacer()
                        Menu {
                            ForEach(["全部", "话题", "地点"], id: \.self) { value in
                                Button { withAnimation { filter = value } } label: {
                                    if filter == value { Label(value, systemImage: "checkmark") }
                                    else { Text(value) }
                                }
                            }
                        } label: {
                            HStack(spacing: 5) { Text(filter); Image(systemName: "chevron.down").font(.system(size: 9)) }
                                .font(.system(size: 11)).foregroundStyle(KColor.muted).padding(.vertical, 7)
                        }.accessibilityLabel("筛选来信，当前\(filter)")
                    }.padding(.horizontal, 4).padding(.top, 2)
                    if filtered.isEmpty {
                        EmptyMoment(symbol: "envelope", title: "信还在路上", subtitle: "送看山出去走走吧。\n它会把见闻，小心地写给你。")
                        FeaturePrimaryButton(title: "去选一次旅行", symbol: "suitcase.rolling") { routeFromFeature(.journey, store: store) }
                    } else {
                        LazyVStack(spacing: 11) {
                            ForEach(filtered) { letter in
                                Button { store.markRead(letter.id); selected = letter } label: { envelope(letter) }
                                    .buttonStyle(.plain).accessibilityIdentifier("letter-\(letter.id.uuidString)")
                            }
                        }
                    }
                    Text("路上的相遇\n还没有山友托看山带话。有相遇的那一天，这里会留下一句话。")
                        .font(.system(size: 11)).foregroundStyle(KColor.muted.opacity(0.8)).lineSpacing(5)
                        .padding(.horizontal, 5).padding(.top, 12)
                }.padding(.horizontal, 16).padding(.bottom, 26)
            }
            .sheet(item: $selected) { letter in LetterDetailView(letter: letter).environmentObject(store) }
            .sheet(isPresented: $showQuestion) { CommunityQuestionView().environmentObject(store) }
        }
    }
    private func listTitle(_ letter: Letter) -> String {
        if isFirstLetter(letter) { return "初见来信" }
        if letter.presetKind == "interview" { return "面试小镇" }
        return store.destination(letter.destinationID)?.name
            ?? letter.title.replacingOccurrences(of: "来自", with: "").replacingOccurrences(of: "的信", with: "")
    }
    private func envelope(_ letter: Letter) -> some View {
        let destination = store.destination(letter.destinationID)
        return HStack(spacing: 12) {
            ZStack(alignment: .topTrailing) {
                Group {
                    if let photo = destination?.photoName {
                        Image(photo).resizable().scaledToFill()
                    } else {
                        RoundedRectangle(cornerRadius: 14).fill(Color(red: 0.93, green: 0.97, blue: 1.0))
                            .overlay(FigmaIcon(name: "mail", size: 21, color: Color(red: 0.35, green: 0.58, blue: 0.76)))
                    }
                }.frame(width: 51, height: 51).clipShape(RoundedRectangle(cornerRadius: 14))
                if !letter.isRead {
                    Circle().fill(Color(red: 0.96, green: 0.64, blue: 0.49)).frame(width: 8, height: 8).offset(x: 3, y: -3)
                }
            }
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 6) {
                    Text(listTitle(letter)).font(.system(size: 15, weight: .semibold)).foregroundStyle(KColor.ink).lineLimit(1)
                    Text(isFirstLetter(letter) ? "初见" : destination?.kind == .place ? "地点" : "话题")
                        .font(.system(size: 10)).foregroundStyle(Color(red: 0.35, green: 0.58, blue: 0.76))
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(Color(red: 0.94, green: 0.97, blue: 0.99), in: Capsule())
                        .overlay(Capsule().stroke(KColor.line.opacity(0.5), lineWidth: 0.8))
                }
                Text(letter.body.replacingOccurrences(of: "\n", with: " "))
                    .font(.system(size: 12)).foregroundStyle(KColor.muted).lineLimit(1)
            }.frame(maxWidth: .infinity, alignment: .leading)
            Text(letter.date.formatted(.dateTime.month(.twoDigits).day(.twoDigits)))
                .font(.system(size: 10)).foregroundStyle(KColor.muted.opacity(0.75)).monospacedDigit()
        }.padding(12).frame(maxWidth: .infinity, minHeight: 74, alignment: .leading)
            .background(.white.opacity(0.89), in: RoundedRectangle(cornerRadius: 19))
            .overlay(RoundedRectangle(cornerRadius: 19).stroke(KColor.line.opacity(0.78), lineWidth: 1))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(listTitle(letter))，\(letterCollectionLabel(letter, destination: destination))，\(letter.isRead ? "已读" : "未读")")
    }
}

struct LetterDetailView: View {
    let letter: Letter
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var unfolded = false
    private var destination: Destination? { store.destination(letter.destinationID) }
    private var displayedBody: String {
        let text = letter.body.trimmingCharacters(in: .whitespacesAndNewlines)
        let endings = Set<Character>("。！？!?….")
        let closingMarks = Set<Character>("\"'”’」』）)]】")
        let lastLines = text.split(separator: "\n").suffix(3)
        let hasSignature = lastLines.contains { raw in
            let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            return line.count <= 50 && line.contains("看山") && (line.hasPrefix("—") || line.hasPrefix("-") || line == "看山")
        }
        guard text.count >= 118, !hasSignature else { return text }
        let endingProbe = text.reversed().drop(while: { closingMarks.contains($0) || $0.isWhitespace }).first
        guard let endingProbe, !endings.contains(endingProbe) else { return text }
        guard let boundary = text.lastIndex(where: { endings.contains($0) }) else { return text }
        var end = text.index(after: boundary)
        while end < text.endIndex, closingMarks.contains(text[end]) { end = text.index(after: end) }
        let complete = String(text[..<end]).trimmingCharacters(in: .whitespacesAndNewlines)
        return complete.count >= 40 ? complete : text
    }
    private var greeting: String {
        if let first = displayedBody.split(separator: "\n").first?.trimmingCharacters(in: .whitespacesAndNewlines),
           first.count <= 30, first.hasSuffix("：") || first.hasSuffix(":") { return first }
        return "\(store.displayName)："
    }
    private var signature: String {
        displayedBody.split(separator: "\n").suffix(3).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .last { $0.count <= 50 && $0.contains("看山") && ($0.hasPrefix("—") || $0.hasPrefix("-") || $0 == "看山") } ?? "— 看山"
    }
    private var narrative: String {
        var lines = displayedBody.components(separatedBy: "\n")
        if lines.first?.trimmingCharacters(in: .whitespacesAndNewlines) == greeting { lines.removeFirst() }
        if let index = lines.lastIndex(where: { $0.trimmingCharacters(in: .whitespacesAndNewlines) == signature }) { lines.remove(at: index) }
        return lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }
    private var screenTitle: String {
        if letter.presetKind == "interview" { return "来自面试小镇的信" }
        if isFirstLetter(letter) { return "写给第一次见面的你" }
        if let destination {
            let name = destination.kind == .place ? destination.name.components(separatedBy: " · ").first ?? destination.name : destination.name
            return "来自\(name)的信"
        }
        return letter.title
    }
    private var authorshipLabel: String {
        if isFirstLetter(letter) { return "这是看山写给你的第一封信" }
        if letter.presetKind != nil { return destination?.kind == .place ? "想象旅行小信 · 预设故事" : "预设陪伴信" }
        if letter.isSample { return destination?.kind == .place ? "想象旅行小信 · 原创故事" : "离线陪伴小信 · 原创内容" }
        return "看山写给你的陪伴小信"
    }
    var body: some View {
        FeatureScreen(title: screenTitle, showBackButton: true) {
            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        if let photo = destination?.photoName {
                            Image(photo).resizable().scaledToFill().frame(height: 145).frame(maxWidth: .infinity).clipped()
                                .clipShape(RoundedRectangle(cornerRadius: 3)).padding(.bottom, 17)
                        }
                        Text(greeting).font(.system(size: 14, weight: .medium)).foregroundStyle(KColor.ink).padding(.bottom, 13)
                        Text(narrative).font(.system(size: 16, design: .serif)).foregroundStyle(Color(red: 0.13, green: 0.15, blue: 0.16))
                            .lineSpacing(8).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
                        Text("\(signature) · \(letter.date.formatted(.dateTime.month(.twoDigits).day(.twoDigits)))")
                            .font(.system(size: 11)).foregroundStyle(KColor.muted).frame(maxWidth: .infinity, alignment: .trailing)
                            .padding(.top, 17)
                        Text(authorshipLabel).font(.system(size: 10)).foregroundStyle(KColor.muted.opacity(0.88)).padding(.top, 13)
                        if let rewardID = letter.rewardItemID, let reward = store.item(rewardID) {
                            rewardSection(reward).padding(.top, 26)
                        }
                        if let sourceTitle = letter.sourceTitle, let link = letter.sourceURL, let url = URL(string: link) {
                            sourceSection(title: sourceTitle, url: url).padding(.top, 25)
                        }
                        if letter.destinationID != "reality" || displayedBody.contains("面试") {
                            readingSection.padding(.top, 25)
                        }
                    }.padding(.horizontal, 23).padding(.top, 24).padding(.bottom, 33)
                        .frame(maxWidth: .infinity, minHeight: 505, alignment: .topLeading)
                        .background {
                            Image("letter_paper").resizable().interpolation(.high)
                                .accessibilityHidden(true)
                        }
                        .rotationEffect(.degrees(unfolded ? 0 : -1.5)).scaleEffect(unfolded ? 1 : 0.97)
                        .opacity(unfolded ? 1 : 0)
                        .padding(.horizontal, 16).padding(.top, 15).padding(.bottom, 18)
                }
                FeaturePrimaryButton(title: "和看山聊聊这封信") {
                    dismiss()
                    routeFromFeature(.chat, store: store)
                }.padding(.horizontal, 16).padding(.top, 10).padding(.bottom, 12)
            }.onAppear {
                store.markRead(letter.id)
                SoundPlayer.shared.play("paper", enabled: store.soundEnabled)
                withAnimation(.spring(response: 0.7, dampingFraction: 0.8).delay(0.12)) { unfolded = true }
            }
        }
    }
    private func sectionHeading(_ title: String) -> some View {
        Text(title).font(.system(size: 12)).foregroundStyle(Color(red: 0.35, green: 0.58, blue: 0.76))
    }
    private func rewardSection(_ reward: ShopItem) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeading("带回的衣服")
            HStack(spacing: 13) {
                Image(reward.artName).resizable().scaledToFit().frame(width: 42, height: 42)
                VStack(alignment: .leading, spacing: 4) {
                    Text(reward.name).font(.system(size: 15, weight: .medium)).foregroundStyle(KColor.ink)
                    Text("已放进衣柜").font(.system(size: 10)).foregroundStyle(KColor.muted)
                }
                Spacer(minLength: 4)
                Button { dismiss(); routeFromFeature(.wardrobe, store: store) } label: {
                    HStack(spacing: 4) { Text("去试穿"); Image(systemName: "chevron.right").font(.system(size: 10)) }
                        .font(.system(size: 12)).foregroundStyle(Color(red: 0.35, green: 0.58, blue: 0.76))
                }.buttonStyle(.plain)
            }
        }
    }
    private func sourceSection(title: String, url: URL) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            sectionHeading("故事的出处")
            Label("知识卡片 · 来自知乎", systemImage: "book.closed").font(.system(size: 11)).foregroundStyle(Color(red: 0.35, green: 0.58, blue: 0.76))
            Text(title).font(.system(size: 15, weight: .medium)).foregroundStyle(KColor.ink)
            if let excerpt = letter.sourceExcerpt?.trimmingCharacters(in: .whitespacesAndNewlines), !excerpt.isEmpty {
                Text(excerpt).font(.system(size: 12)).foregroundStyle(KColor.muted).lineSpacing(5).textSelection(.enabled)
            }
            Link(destination: url) { Label("去知乎看原文", systemImage: "arrow.up.right").font(.system(size: 12)).foregroundStyle(Color(red: 0.35, green: 0.58, blue: 0.76)) }
        }
    }
    @ViewBuilder private var readingSection: some View {
        let references = CharacterContent.readingLinks(for: letter.destinationID)
        if !references.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                sectionHeading("延伸阅读")
                ForEach(references) { reference in
                    if let url = reference.url {
                        Link(destination: url) {
                            HStack(alignment: .top, spacing: 7) {
                                Image(systemName: "book.closed").font(.system(size: 12))
                                Text(reference.title).font(.system(size: 13)).multilineTextAlignment(.leading)
                                Spacer(minLength: 3)
                                Image(systemName: "arrow.up.right").font(.system(size: 10))
                            }.foregroundStyle(Color(red: 0.35, green: 0.58, blue: 0.76))
                        }.accessibilityIdentifier("reading-\(reference.id)")
                    }
                }
                Text("跳转到知乎阅读，部分内容可能需要登录。")
                    .font(.system(size: 10)).foregroundStyle(KColor.muted)
            }
        }
    }
}

struct CommunityQuestionView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dismiss) private var dismiss
    @State private var answer = ""
    @State private var delivered = false
    @State private var unlockedNewDestination = false
    var body: some View {
        FeatureScreen(title: "看山的小本子") {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    Image(systemName: delivered ? "mountain.2" : "heart.text.clipboard").font(.system(size: 40, weight: .ultraLight)).foregroundStyle(KColor.blue).padding(.top, 15)
                    if delivered {
                        FeatureHeading(title: "温柔，已经记下来了。", subtitle: "你让这个世界，多了一点点暖意。")
                        PaperPanel(tint: KColor.cream) {
                            VStack(spacing: 20) {
                                FeatureArt(name: "character_sweater", height: 180)
                                Text(unlockedNewDestination ? "新地区解锁 · 瑞士" : "又留下一份温柔")
                                    .font(.system(size: 22, weight: .medium, design: .serif)).foregroundStyle(KColor.ink)
                                Text(unlockedNewDestination ? "下次想让我去阿尔卑斯山看看吗？" : "看山会把你的话，好好收起来。")
                                    .font(.system(size: 13)).foregroundStyle(KColor.muted)
                            }.frame(maxWidth: .infinity)
                        }
                        FeaturePrimaryButton(title: "去旅行看看", symbol: "arrow.up.right") { dismiss(); routeFromFeature(.journey, store: store) }
                        Button("先收好这份心意") { dismiss() }.font(.system(size: 13)).foregroundStyle(KColor.muted).frame(maxWidth: .infinity)
                    } else {
                        FeatureHeading(title: "想听听，你的答案。", subtitle: "给还在路上的人，留一盏小小的灯。")
                        PaperPanel(tint: KColor.cream) {
                            VStack(alignment: .leading, spacing: 13) {
                                Text("今天的小问题").font(.system(size: 10)).foregroundStyle(KColor.muted)
                                Text("刚到一个陌生的地方，\n怎样让自己慢慢安定下来？")
                                    .font(.system(size: 21, weight: .medium, design: .serif)).foregroundStyle(KColor.ink).lineSpacing(9)
                            }
                        }
                        ZStack(alignment: .topLeading) {
                            if answer.isEmpty { Text("可以是一段经验，也可以只是一句鼓励。")
                                .font(.system(size: 14)).foregroundStyle(KColor.muted.opacity(0.65)).padding(.top, 17).padding(.leading, 16) }
                            TextEditor(text: $answer).scrollContentBackground(.hidden).font(.system(size: 15)).foregroundStyle(KColor.ink).frame(height: 145).padding(10)
                        }.background(.white.opacity(0.85), in: RoundedRectangle(cornerRadius: 20)).overlay(RoundedRectangle(cornerRadius: 20).stroke(KColor.line))
                            .onChange(of: answer) { _, value in if value.count > 180 { answer = String(value.prefix(180)) } }
                        HStack { Text("先存进本机的小本子；真实传信开放后，再由你确认寄出。").lineSpacing(4); Spacer(minLength: 5); Text("\(answer.count)/180").monospacedDigit() }.font(.system(size: 10)).foregroundStyle(KColor.muted)
                        FeaturePrimaryButton(title: "交给看山记下来", symbol: "heart", disabled: answer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) {
                            unlockedNewDestination = !store.isDestinationUnlocked("swiss")
                            store.answerCommunityQuestion(answer)
                            SoundPlayer.shared.play("paper", enabled: store.soundEnabled)
                            withAnimation { delivered = true }
                        }.accessibilityIdentifier("save-community-answer")
                        if !store.savedAnswers.isEmpty {
                            Text("小本子里，已经有你留下的 \(store.savedAnswers.count) 份温柔。")
                                .font(.system(size: 11)).foregroundStyle(KColor.muted).frame(maxWidth: .infinity)
                        }
                    }
                }.padding(25)
            }
            .task(id: delivered) {
                guard delivered, unlockedNewDestination else { return }
                try? await Task.sleep(for: .milliseconds(750))
                guard !Task.isCancelled, scenePhase == .active, store.isDestinationUnlocked("swiss") else { return }
                SoundPlayer.shared.play("sparkle", enabled: store.soundEnabled)
            }
        }
    }
}
