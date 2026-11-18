import SwiftUI

struct CalendarView: View {
    @EnvironmentObject private var store: AppStore
    @State private var displayedMonth = Date()
    @State private var selectedDay = Date()
    private let calendar = Calendar.current
    private let weekdays = ["一", "二", "三", "四", "五", "六", "日"]
    private var monthStart: Date { calendar.date(from: calendar.dateComponents([.year, .month], from: displayedMonth)) ?? displayedMonth }
    private var monthKey: String { String(monthStart.dayKey.prefix(7)) }
    private var checkedInCount: Int { store.checkedInDays.filter { $0.hasPrefix(monthKey) }.count }
    private var cells: [Date?] {
        let leading = (calendar.component(.weekday, from: monthStart) + 5) % 7
        let count = calendar.range(of: .day, in: .month, for: monthStart)?.count ?? 30
        let used = leading + count
        let total = Int(ceil(Double(used) / 7)) * 7
        return (0..<total).map { index in
            guard index >= leading && index < used else { return nil }
            return calendar.date(byAdding: .day, value: index - leading, to: monthStart)
        }
    }
    private var selectedLetters: [Letter] { store.letters.filter { calendar.isDate($0.date, inSameDayAs: selectedDay) }.sorted { $0.date < $1.date } }
    var body: some View {
        FeatureScreen(title: "看山的日历") {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    HStack {
                        FeatureHeading(title: "一起过的小日子", subtitle: "不必每天都精彩，被记住就很好。")
                        SnowflakeBadge(count: store.snowflakes)
                    }
                    PaperPanel {
                        VStack(spacing: 21) {
                            HStack {
                                Button { moveMonth(-1) } label: { Image(systemName: "chevron.left").font(.system(size: 12, weight: .medium)).frame(width: 28, height: 30) }.accessibilityLabel("上个月")
                                Spacer()
                                VStack(spacing: 6) {
                                    Text(monthStart.formatted(.dateTime.year().month(.wide)).replacingOccurrences(of: "年", with: " · ")).font(.system(size: 18, weight: .medium, design: .serif))
                                    Text("本月签到 \(checkedInCount) 天").font(.system(size: 10)).foregroundStyle(KColor.muted)
                                }
                                Spacer()
                                Button { moveMonth(1) } label: { Image(systemName: "chevron.right").font(.system(size: 12, weight: .medium)).frame(width: 28, height: 30) }.accessibilityLabel("下个月")
                            }.foregroundStyle(KColor.ink)
                            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 7), spacing: 10) {
                                ForEach(weekdays, id: \.self) { day in Text(day).font(.system(size: 11)).foregroundStyle(KColor.muted).frame(maxWidth: .infinity).padding(.bottom, 4) }
                                ForEach(Array(cells.enumerated()), id: \.offset) { _, date in
                                    if let date { dayCell(date) }
                                    else { Color.clear.frame(height: 43) }
                                }
                            }
                            HStack(spacing: 16) {
                                legend("已签到", color: KColor.blue)
                                legend("收到来信", color: Color(red: 0.80, green: 0.60, blue: 0.44))
                                Spacer(minLength: 0)
                                Button("回到今天") { withAnimation { displayedMonth = Date(); selectedDay = Date() } }
                                    .font(.system(size: 10)).foregroundStyle(KColor.muted)
                            }
                        }
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Text(selectedDay.formatted(.dateTime.month().day().weekday(.wide)) + " · 看山的一天")
                            .font(.system(size: 18, weight: .medium, design: .serif)).foregroundStyle(KColor.ink)
                        Text("只记下真正发生过的小事。")
                            .font(.system(size: 11)).foregroundStyle(KColor.muted)
                    }
                    VStack(alignment: .leading, spacing: 19) {
                        if calendar.isDate(selectedDay, inSameDayAs: store.profile.joinedAt) {
                            timelineRow(symbol: "house", time: store.profile.joinedAt.formatted(.dateTime.hour().minute()), title: "第一次和看山见面", detail: "小屋从这一天开始，住进了惦记。")
                        }
                        if store.checkedInDays.contains(selectedDay.dayKey) {
                            timelineRow(symbol: "snowflake", time: "这一天", title: "一起签了到", detail: "又攒下一点小小的温暖。")
                        }
                        if let journey = store.journey, calendar.isDate(journey.startedAt, inSameDayAs: selectedDay) {
                            timelineRow(symbol: "suitcase.rolling", time: journey.startedAt.formatted(.dateTime.hour().minute()), title: "看山出门了", detail: journey.isSurprise ? "目的地暂时保密" : store.currentDestination?.name ?? "一次小旅行")
                        }
                        ForEach(selectedLetters) { letter in
                            timelineRow(symbol: "envelope", time: letter.date.formatted(.dateTime.hour().minute()), title: isFirstLetter(letter) ? "收到初见来信" : letter.isSample ? "收到一封原创小信" : "收到看山的来信", detail: letter.title)
                        }
                        if calendar.isDateInToday(selectedDay), store.journey == nil {
                            timelineRow(symbol: "pawprint", time: "此刻", title: "在家陪你", detail: "想说点什么，随时都可以。")
                        }
                        if selectedLetters.isEmpty && !store.checkedInDays.contains(selectedDay.dayKey) && !calendar.isDateInToday(selectedDay) && !calendar.isDate(selectedDay, inSameDayAs: store.profile.joinedAt) {
                            EmptyMoment(symbol: "leaf", title: "安静的一页", subtitle: selectedDay > Date() ? "这一天，还在慢慢向我们走来。" : "这天没有留下记录，\n但平常日子也很珍贵。")
                        }
                    }.padding(20).frame(maxWidth: .infinity, alignment: .leading)
                        .background(.white.opacity(0.64), in: RoundedRectangle(cornerRadius: 24))
                    if calendar.isDateInToday(selectedDay) && !store.hasCheckedInToday {
                        FeaturePrimaryButton(title: "今天也来过 · 签到领 10 雪花", symbol: "snowflake") { store.checkIn() }
                    }
                }.padding(22).padding(.bottom, 20)
            }
        }
    }
    private func moveMonth(_ delta: Int) {
        guard let next = calendar.date(byAdding: .month, value: delta, to: displayedMonth) else { return }
        withAnimation(.easeInOut(duration: 0.2)) { displayedMonth = next }
    }
    private func dayCell(_ date: Date) -> some View {
        let selected = calendar.isDate(date, inSameDayAs: selectedDay)
        let signed = store.checkedInDays.contains(date.dayKey)
        let hasLetter = store.letters.contains { calendar.isDate($0.date, inSameDayAs: date) }
        return Button { withAnimation(.easeInOut(duration: 0.18)) { selectedDay = date } } label: {
            VStack(spacing: 5) {
                Text("\(calendar.component(.day, from: date))").font(.system(size: 13, weight: calendar.isDateInToday(date) ? .bold : .regular, design: .rounded)).foregroundStyle(KColor.ink)
                HStack(spacing: 3) {
                    Circle().fill(signed ? KColor.blue : .clear).frame(width: 3, height: 3)
                    Circle().fill(hasLetter ? Color(red: 0.80, green: 0.60, blue: 0.44) : .clear).frame(width: 3, height: 3)
                }
            }.frame(maxWidth: .infinity).frame(height: 43)
                .background(selected ? KColor.blue.opacity(0.23) : .clear, in: RoundedRectangle(cornerRadius: 13))
                .overlay(RoundedRectangle(cornerRadius: 13).stroke(selected ? KColor.blue.opacity(0.65) : calendar.isDateInToday(date) ? KColor.line : .clear))
        }.buttonStyle(.plain).accessibilityLabel(date.formatted(date: .complete, time: .omitted))
    }
    private func legend(_ name: String, color: Color) -> some View {
        HStack(spacing: 4) { Circle().fill(color).frame(width: 4, height: 4); Text(name).font(.system(size: 9)).foregroundStyle(KColor.muted) }
    }
    private func timelineRow(symbol: String, time: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 13) {
            Image(systemName: symbol).font(.system(size: 15, weight: .light)).foregroundStyle(KColor.blue).frame(width: 28, height: 29).background(.white.opacity(0.8), in: Circle())
            VStack(alignment: .leading, spacing: 6) {
                HStack { Text(time).font(.system(size: 10, weight: .medium, design: .rounded)).foregroundStyle(KColor.muted); Text(title).font(.system(size: 13, weight: .medium)).foregroundStyle(KColor.ink) }
                Text(detail).font(.system(size: 11)).foregroundStyle(KColor.muted).lineSpacing(4)
            }
            Spacer(minLength: 0)
        }
    }
}
