import SwiftUI

struct TasksView: View {
    @EnvironmentObject private var store: AppStore
    @State private var showQuestion = false
    private var week: [Date] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let offset = (cal.component(.weekday, from: today) + 5) % 7
        let monday = cal.date(byAdding: .day, value: -offset, to: today) ?? today
        return (0..<7).compactMap { cal.date(byAdding: .day, value: $0, to: monday) }
    }
    var body: some View {
        FeatureScreen(title: "今日的小约定") {
            ScrollView {
                VStack(alignment: .leading, spacing: 23) {
                    HStack {
                        FeatureHeading(title: "雪花，一点点攒起来。", subtitle: "今天已收下 \(store.todayTaskReward) 片雪花")
                        SnowflakeBadge(count: store.snowflakes)
                    }
                    PaperPanel {
                        VStack(alignment: .leading, spacing: 20) {
                            HStack {
                                Text("今天也来看看山").font(.system(size: 19, weight: .medium, design: .serif)).foregroundStyle(KColor.ink)
                                Spacer()
                                Text("签到").font(.system(size: 10)).foregroundStyle(KColor.muted).padding(.horizontal, 10).padding(.vertical, 6).background(KColor.cream, in: Capsule())
                            }
                            HStack(spacing: 0) {
                                ForEach(Array(week.enumerated()), id: \.offset) { index, date in
                                    let signed = store.checkedInDays.contains(date.dayKey)
                                    let today = Calendar.current.isDateInToday(date)
                                    VStack(spacing: 9) {
                                        Image(systemName: signed ? "checkmark" : "snowflake").font(.system(size: 16, weight: .light))
                                            .foregroundStyle(signed ? .white : KColor.blue)
                                            .frame(width: 33, height: 37)
                                            .background(signed ? KColor.blue.opacity(0.9) : KColor.blue.opacity(today ? 0.17 : 0.06), in: RoundedRectangle(cornerRadius: 12))
                                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(today ? KColor.blue.opacity(0.7) : .clear))
                                        Text(today ? "今天" : ["一", "二", "三", "四", "五", "六", "日"][index]).font(.system(size: 10)).foregroundStyle(today ? KColor.ink : KColor.muted)
                                    }.frame(maxWidth: .infinity)
                                }
                            }
                            FeaturePrimaryButton(title: store.hasCheckedInToday ? "今天已经见过啦 · +10 雪花" : "签到，收下 10 雪花", symbol: store.hasCheckedInToday ? "checkmark" : "snowflake", disabled: store.hasCheckedInToday) { store.checkIn() }
                                .accessibilityIdentifier("daily-check-in")
                        }
                    }
                    Text("小小的日常，也值得奖励").font(.system(size: 17, weight: .medium, design: .serif)).foregroundStyle(KColor.ink)
                    VStack(spacing: 0) {
                        ForEach(Array(store.dailyTasks.enumerated()), id: \.element.id) { index, task in
                            taskRow(task)
                            if index < store.dailyTasks.count - 1 { Divider().overlay(KColor.line.opacity(0.4)).padding(.leading, 62) }
                        }
                    }.padding(.horizontal, 17).background(.white.opacity(0.78), in: RoundedRectangle(cornerRadius: 23)).overlay(RoundedRectangle(cornerRadius: 23).stroke(KColor.line.opacity(0.6)))
                    PaperPanel(tint: KColor.cream) {
                        HStack(spacing: 14) {
                            Image(systemName: "gift").font(.system(size: 28, weight: .ultraLight)).foregroundStyle(KColor.ink)
                            VStack(alignment: .leading, spacing: 6) {
                                Text("给小屋添一点喜欢").font(.system(size: 15, weight: .medium)).foregroundStyle(KColor.ink)
                                Text("雪花可以买食物和小装扮。").font(.system(size: 11)).foregroundStyle(KColor.muted)
                            }
                            Spacer()
                            Button("去商店") { routeFromFeature(.shop, store: store) }.font(.system(size: 11)).foregroundStyle(KColor.ink)
                        }
                    }
                    Text("不必赶进度。看山喜欢的，是你来过。")
                        .font(.system(size: 11, design: .serif)).foregroundStyle(KColor.muted).frame(maxWidth: .infinity)
                }.padding(22).padding(.bottom, 20)
            }.sheet(isPresented: $showQuestion) { CommunityQuestionView().environmentObject(store) }
        }
    }
    private func taskRow(_ task: DailyTask) -> some View {
        let claimed = store.isTaskClaimed(task.id)
        let ready = store.canClaimTask(task.id)
        return HStack(spacing: 12) {
            Image(systemName: task.symbol).font(.system(size: 21, weight: .light)).foregroundStyle(KColor.ink).frame(width: 32)
            VStack(alignment: .leading, spacing: 6) {
                Text(task.title).font(.system(size: 13, weight: .medium)).foregroundStyle(KColor.ink)
                Text(claimed ? "今天的雪花已经收好" : "+\(task.reward) 雪花 · \(task.subtitle)").font(.system(size: 10)).foregroundStyle(KColor.muted).lineLimit(2)
            }
            Spacer(minLength: 4)
            Button { if ready { store.claimTask(task.id) } else if !claimed { perform(task.id) } } label: {
                Text(claimed ? "已收下" : ready ? "收下" : actionTitle(task.id))
                    .font(.system(size: 11, weight: ready ? .semibold : .regular)).foregroundStyle(claimed ? KColor.muted : KColor.ink)
                    .padding(.horizontal, 11).padding(.vertical, 9).background(ready ? KColor.blue.opacity(0.34) : KColor.blue.opacity(claimed ? 0.03 : 0.12), in: Capsule())
            }.disabled(claimed).accessibilityIdentifier("daily-task-\(task.id)")
        }.padding(.vertical, 20)
    }
    private func actionTitle(_ id: String) -> String { switch id { case "chat": return "去聊天"; case "feed": return "去喂食"; case "read": return "去看信"; default: return "去回答" } }
    private func perform(_ id: String) {
        switch id {
        case "chat": routeFromFeature(.chat, store: store)
        case "read": routeFromFeature(.mailbox, store: store)
        case "feed": store.presentedSheet = nil; store.showToast("看山等着和你一起吃点好吃的。", symbol: "carrot")
        default: showQuestion = true
        }
    }
}
