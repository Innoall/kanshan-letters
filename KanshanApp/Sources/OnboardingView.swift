import SwiftUI

struct OnboardingView: View {
    @EnvironmentObject private var store: AppStore
    @State private var page = 0
    @State private var name = ""
    @State private var floating = false
    @FocusState private var nameFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let accent = Color(red: 0.36, green: 0.58, blue: 0.77)
    private let introductions = [
        ("看山住在小屋里", "它的时间和你同步，随时可以聊天。\n摸摸它，喂点好吃的，慢慢说说今天。"),
        ("它会替你去看世界", "聊到的心事，会变成它的目的地。\n去话题小镇，也去远方看看风景。"),
        ("回来时，带一封信给你", "收下一点见闻，也收下一点惦记。\n有可靠资料时，信里还会附上知乎出处。")
    ]

    var body: some View {
        GeometryReader { geo in
            ZStack {
                OnboardingBackdrop().ignoresSafeArea()
                ScrollView {
                    Group {
                        if page == 0 { welcome }
                        else if page == 4 { naming }
                        else { introductionPage(page - 1, width: geo.size.width) }
                    }
                    .frame(minHeight: max(geo.size.height, page == 0 ? 660 : page == 4 ? 700 : 715))
                    .frame(maxWidth: 470).frame(maxWidth: .infinity)
                }.scrollDismissesKeyboard(.interactively)
            }
        }
        .onAppear {
            if !reduceMotion {
                withAnimation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true)) { floating = true }
            }
        }
    }

    private var welcome: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 100)
            Image("app_icon").resizable().scaledToFit().frame(width: 112, height: 112)
                .clipShape(RoundedRectangle(cornerRadius: 24))
                .offset(y: floating ? -3 : 3).padding(.bottom, 25)
            Text("看山来信").font(.system(size: 28, design: .serif)).foregroundStyle(KColor.ink)
            Text("LETTERS FROM KANSHAN").font(.system(size: 10, design: .serif))
                .tracking(1.6).foregroundStyle(KColor.muted).padding(.top, 10)
            Text("它在小屋里陪你聊天，\n也替你去看世界，带一封信回来。")
                .font(.system(size: 14)).foregroundStyle(KColor.muted).multilineTextAlignment(.center)
                .lineSpacing(7).padding(.top, 29)
            Spacer(minLength: 74)
            primaryButton("和看山见面") { advance() }.padding(.horizontal, 16)
            Button("用知乎账号继续") {
                store.showToast("知乎登录暂不可用，先和看山见面吧。", symbol: "person.crop.circle")
            }.font(.system(size: 12)).foregroundStyle(KColor.muted).padding(.top, 18)
            Text("属于你的时间，慢慢来就好。")
                .font(.system(size: 10)).foregroundStyle(KColor.muted.opacity(0.7)).padding(.top, 20).padding(.bottom, 28)
        }
    }

    private func introductionPage(_ index: Int, width: CGFloat) -> some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button("跳过") { withAnimation(.easeInOut(duration: 0.3)) { page = 4 } }
                    .font(.system(size: 12)).foregroundStyle(KColor.muted)
            }.padding(.horizontal, 17).padding(.top, 12).padding(.bottom, 23)
            introductionPreview(index)
                .frame(width: min(width - 80, 330), height: min(width - 60, 330))
                .clipShape(RoundedRectangle(cornerRadius: 28))
            Text(introductions[index].0).font(.system(size: 25, design: .serif)).foregroundStyle(KColor.ink)
                .multilineTextAlignment(.center).padding(.top, 33)
            Text(introductions[index].1).font(.system(size: 13)).foregroundStyle(KColor.muted)
                .multilineTextAlignment(.center).lineSpacing(7).padding(.top, 17).padding(.horizontal, 18)
            Spacer(minLength: 30)
            HStack(spacing: 6) {
                ForEach(0..<3) { i in Capsule().fill(i == index ? accent : Color(red: 0.78, green: 0.89, blue: 0.98)).frame(width: i == index ? 18 : 6, height: 6) }
            }.padding(.bottom, 35)
            primaryButton(index == 2 ? "开始" : "下一步") { advance() }.padding(.horizontal, 16)
                .padding(.bottom, 47)
        }
    }

    @ViewBuilder
    private func introductionPreview(_ index: Int) -> some View {
        if index == 0 {
            GeometryReader { geo in
                ZStack {
                    Image("room_background").resizable().scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height).clipped()
                    Image("character_scarf").resizable().scaledToFit()
                        .frame(width: 68, height: 112).offset(x: -7, y: 65)
                    speech("今天过得怎么样？").frame(width: 134).offset(x: -7, y: -11)
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        } else if index == 1 {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    KanshanAvatar(size: 38)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("看山").font(.system(size: 16, design: .serif))
                        Text("今天过得怎么样？").font(.system(size: 11)).foregroundStyle(KColor.muted)
                    }
                }
                VStack(alignment: .leading, spacing: 9) {
                    Text("把一点心事，交给看山。")
                        .font(.system(size: 17, design: .serif)).foregroundStyle(KColor.ink)
                    Text("它会认真记下来，带着问题出门，\n再把见闻写进给你的信。")
                        .font(.system(size: 12)).foregroundStyle(KColor.muted).lineSpacing(6)
                }
                HStack(spacing: 6) {
                    ForEach(["面试", "睡眠", "独居"], id: \.self) { text in
                        Text(text).font(.system(size: 10)).foregroundStyle(KColor.ink).padding(.horizontal, 11).padding(.vertical, 7)
                            .background(.white, in: Capsule()).overlay(Capsule().stroke(Color(red: 0.84, green: 0.90, blue: 0.95)))
                    }
                }
                Image("photo_dali").resizable().scaledToFill().frame(height: 100).clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 15))
            }.padding(22).frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(red: 0.93, green: 0.97, blue: 1))
        } else {
            VStack(alignment: .leading, spacing: 17) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("写给未来的你：").font(.system(size: 12, weight: .medium))
                    Text("我把你说过的小事，认真记进了手帐。\n不用急着每次都找到答案，\n我一直在小屋里陪着你。")
                        .font(.system(size: 12, design: .serif)).lineSpacing(7)
                    Text("— 看山").font(.system(size: 10, design: .serif)).foregroundStyle(KColor.muted)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }.padding(18).frame(maxWidth: .infinity, alignment: .leading).background(.white, in: RoundedRectangle(cornerRadius: 17))
                    .overlay(RoundedRectangle(cornerRadius: 17).stroke(Color(red: 0.87, green: 0.92, blue: 0.97)))
                Text("带回的小小收获").font(.system(size: 10)).foregroundStyle(KColor.muted)
                HStack(spacing: 12) {
                    Image("outfit_bandana").resizable().scaledToFit().frame(width: 48, height: 48)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("大理扎染方巾").font(.system(size: 12))
                        Text("去旅行，带一份惦记回来。")
                            .font(.system(size: 10)).foregroundStyle(KColor.muted)
                    }
                }
                Text("看山的原创陪伴小信 · 功能示意").font(.system(size: 9)).foregroundStyle(KColor.muted)
            }.foregroundStyle(KColor.ink).padding(22).frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(red: 0.93, green: 0.97, blue: 1))
        }
    }

    private var naming: some View {
        VStack(spacing: 0) {
            Text("LETTERS FROM KANSHAN").font(.system(size: 10, design: .serif)).tracking(1.6)
                .foregroundStyle(KColor.muted).padding(.top, 24)
            Text("看山来信").font(.system(size: 28, design: .serif)).foregroundStyle(KColor.ink).padding(.top, 9)
            Spacer(minLength: 35)
            ZStack(alignment: .top) {
                Circle().fill(Color(red: 0.93, green: 0.97, blue: 1)).frame(width: 210, height: 210).offset(y: 43)
                Image("character_standing").resizable().scaledToFit().frame(width: 111, height: 184)
                    .offset(y: 60 + (floating ? -2 : 2))
                speech("你好呀，我是看山。\n我该怎么叫你？").frame(width: 137)
            }.frame(height: 256)
            Spacer(minLength: 30)
            HStack(spacing: 10) {
                TextField("写下你的名字", text: $name).font(.system(size: 16, weight: .medium))
                    .foregroundStyle(KColor.ink).focused($nameFocused).submitLabel(.done).onSubmit { begin() }
                    .accessibilityIdentifier("onboarding-name")
                    .onChange(of: name) { _, value in if value.count > 12 { name = String(value.prefix(12)) } }
                Text("\(name.count) / 12").font(.system(size: 11)).monospacedDigit().foregroundStyle(KColor.muted)
            }.padding(.horizontal, 20).frame(height: 52).background(.white, in: Capsule())
                .overlay(Capsule().stroke(Color(red: 0.49, green: 0.72, blue: 0.97), lineWidth: 1.5)).padding(.horizontal, 16)
            Text("看山以后都会这样叫你，之后可以再改")
                .font(.system(size: 11)).foregroundStyle(KColor.muted).padding(.top, 14)
            primaryButton("就叫这个") { begin() }.padding(.horizontal, 16).padding(.top, 28)
            Spacer(minLength: 70)
        }
    }

    private func primaryButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.system(size: 16, weight: .medium)).foregroundStyle(.white)
                .frame(maxWidth: .infinity).frame(height: 52).background(accent, in: Capsule())
        }.buttonStyle(BouncyButtonStyle()).accessibilityIdentifier("onboarding-continue")
    }
    private func speech(_ text: String) -> some View {
        Text(text).font(.system(size: 12)).lineSpacing(4).foregroundStyle(KColor.ink)
            .padding(.horizontal, 12).padding(.top, 10).padding(.bottom, 18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.white, in: OnboardingSpeechShape())
            .overlay(OnboardingSpeechShape().stroke(Color(red: 0.44, green: 0.43, blue: 0.41), lineWidth: 1.6))
    }
    private func advance() { withAnimation(.easeInOut(duration: 0.3)) { page += 1 } }
    private func begin() {
        nameFocused = false
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        withAnimation(.easeInOut(duration: 0.4)) { store.completeOnboarding(name: clean.isEmpty ? "小山友" : clean) }
    }
}

private struct OnboardingBackdrop: View {
    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.white
                RadialGradient(colors: [Color(red: 0.88, green: 0.94, blue: 0.99), .clear], center: .topLeading, startRadius: 0, endRadius: geo.size.height * 0.64)
                RadialGradient(colors: [Color(red: 0.96, green: 0.96, blue: 0.90).opacity(0.85), .clear], center: .topTrailing, startRadius: 0, endRadius: geo.size.width * 0.75)
                RadialGradient(colors: [Color(red: 0.84, green: 0.92, blue: 0.98).opacity(0.8), .clear], center: UnitPoint(x: -0.04, y: 0.84), startRadius: 0, endRadius: geo.size.width * 0.58)
                Image(systemName: "star.fill").font(.system(size: 11)).foregroundStyle(Color(red: 0.40, green: 0.41, blue: 0.41))
                    .rotationEffect(.degrees(17)).position(x: geo.size.width * 0.90, y: geo.size.height * 0.18)
                Image(systemName: "sparkle").font(.system(size: 10)).foregroundStyle(Color(red: 0.75, green: 0.88, blue: 0.97))
                    .position(x: geo.size.width * 0.06, y: geo.size.height * 0.82)
            }
        }.allowsHitTesting(false)
    }
}

private struct OnboardingSpeechShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let bottom = rect.height - 10
        path.move(to: CGPoint(x: 12, y: 1))
        path.addQuadCurve(to: CGPoint(x: rect.width - 13, y: 2), control: CGPoint(x: rect.width * 0.5, y: 3))
        path.addQuadCurve(to: CGPoint(x: rect.width - 1, y: 14), control: CGPoint(x: rect.width, y: 1))
        path.addQuadCurve(to: CGPoint(x: rect.width - 2, y: bottom - 10), control: CGPoint(x: rect.width + 1, y: rect.height * 0.45))
        path.addQuadCurve(to: CGPoint(x: rect.width - 14, y: bottom), control: CGPoint(x: rect.width - 1, y: bottom))
        path.addLine(to: CGPoint(x: rect.width * 0.56, y: bottom))
        path.addLine(to: CGPoint(x: rect.width * 0.51, y: rect.height - 1))
        path.addLine(to: CGPoint(x: rect.width * 0.49, y: bottom))
        path.addQuadCurve(to: CGPoint(x: 11, y: bottom - 1), control: CGPoint(x: rect.width * 0.25, y: bottom))
        path.addQuadCurve(to: CGPoint(x: 1, y: bottom - 13), control: CGPoint(x: 1, y: bottom))
        path.addQuadCurve(to: CGPoint(x: 2, y: 14), control: CGPoint(x: -1, y: rect.height * 0.4))
        path.addQuadCurve(to: CGPoint(x: 12, y: 1), control: CGPoint(x: 2, y: 1))
        path.closeSubpath()
        return path
    }
}
