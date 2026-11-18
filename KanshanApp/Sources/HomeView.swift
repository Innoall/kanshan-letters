import SwiftUI
import SpriteKit

struct HomeView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.scenePhase) private var scenePhase
    @State private var characterX: CGFloat = 0.47
    @State private var room = RoomScene(size: CGSize(width:390,height:844))
    @State private var showCare = false
    @State private var showArrival = false
    @State private var currentDate = Date()
    private let clock = Timer.publish(every:1,on:.main,in:.common).autoconnect()

    var body: some View {
        GeometryReader { geo in
            ZStack {
                RoomRenderer(scene:room,isActive:scenePhase == .active)
                    .dropDestination(for:String.self){items,_ in
                        guard let itemID=items.first,store.item(itemID)?.category == .food else{return false}
                        store.feed(itemID);withAnimation{showCare=false};return true
                    }
                    .ignoresSafeArea().accessibilityLabel("看山的雪原小屋，点击角色可以摸摸")
                VStack(spacing:0) {
                    header
                    Spacer()
                    bottomBar
                }.padding(.horizontal,20).padding(.top,8).padding(.bottom,12)
                if store.journey == nil && !showCare && !showArrival {
                    speechBubble
                        .frame(maxWidth:245)
                        .position(x:geo.size.width*min(max(characterX,0.31),0.68),y:geo.size.height*0.585)
                }
                if store.journey != nil { travelNote.position(x:geo.size.width*0.48,y:geo.size.height*0.60) }
                if showCare {careTray.transition(.move(edge:.bottom).combined(with:.opacity)).zIndex(10)}
                if showArrival {
                    VStack { arrivalCard.padding(.top, 80); Spacer() }
                        .padding(.horizontal, 16).transition(.move(edge: .top).combined(with: .opacity)).zIndex(12)
                }
            }
            .onAppear {
                room.isPaused=false
                room.onPet={pet()}
                room.onObject={objectTapped($0)}
                room.onCharacterXChange={x in if abs(characterX-x)>0.003{characterX=x}}
                SoundPlayer.shared.setAmbient(enabled:store.soundEnabled)
                syncRoom()
            }
            .onChange(of:scenePhase){_,phase in room.isPaused = phase != .active}
            .onChange(of:store.isNight){_,_ in syncRoom()}
            .onChange(of:store.petReaction){_,reaction in
                syncRoom()
                if reaction == .feeding {SoundPlayer.shared.play("feed",enabled:store.soundEnabled)}
            }
            .onChange(of:store.equippedItemID){_,_ in syncRoom()}
            .onChange(of:store.journey?.id){_,_ in syncRoom()}
            .onChange(of:store.letters.count){old,new in
                if new>old {withAnimation(.spring(response:0.6,dampingFraction:0.75)){showArrival=true}}
            }
            .onReceive(clock) {date in currentDate=date;store.finishJourneyIfNeeded(now:date)}
        }
    }
    private var header: some View {
        HStack(alignment:.top,spacing:10) {
            Button {store.open(.tasks)} label:{SnowflakeBadge(count:store.snowflakes)}
                .buttonStyle(BouncyButtonStyle()).accessibilityLabel("雪花与今日任务").accessibilityIdentifier("home.tasks")
            Spacer(minLength:8)
            homeTile("house","家园") {withAnimation(.spring(response:0.4,dampingFraction:0.8)){showCare.toggle()}}
                .accessibilityIdentifier("home.care")
            homeTile("storefront","商店") {store.open(.shop)}.accessibilityIdentifier("home.shop")
            homeTile("calendar","日历") {store.open(.calendar)}.accessibilityIdentifier("home.calendar")
        }
    }
    private func homeTile(_ symbol:String,_ title:String,action:@escaping()->Void)->some View {
        Button {Haptic.tap(enabled:store.hapticsEnabled);action()} label:{
            VStack(spacing:5) {
                FigmaIcon(name: ["house":"home", "storefront":"shop", "calendar":"calendar", "envelope":"mail", "suitcase.rolling":"travel"][symbol] ?? symbol, size:24, color:Color(red:0.431373,green:0.415686,blue:0.4))
                Text(title).font(.system(size:10,weight:.medium))
            }.foregroundStyle(KColor.ink).frame(width:52,height:56)
                .background(.white,in:RoundedRectangle(cornerRadius:17))
                .overlay(RoundedRectangle(cornerRadius:17).stroke(KColor.line.opacity(0.65),lineWidth:1))
        }.buttonStyle(BouncyButtonStyle())
    }
    private var bottomBar: some View {
        HStack(alignment:.bottom) {
            VStack(alignment:.leading,spacing:10) {
                Button { store.open(.settings) } label: {
                    Image(systemName:"slider.horizontal.3").font(.system(size:15)).foregroundStyle(KColor.ink)
                        .frame(width:32,height:32).background(.white.opacity(0.9),in:Circle())
                }.accessibilityLabel("小屋设置").accessibilityIdentifier("home.settings").padding(.leading,12)
                Button {store.open(.chat);Haptic.tap(enabled:store.hapticsEnabled)} label:{
                    FigmaIcon(name:"chat",size:24,color:.white).frame(width:56,height:56)
                        .background(KColor.blue,in:Circle())
                }.buttonStyle(BouncyButtonStyle()).accessibilityLabel("和看山聊天").accessibilityIdentifier("home.chat")
            }
            Spacer()
            VStack(spacing:12) {
                ZStack(alignment:.topTrailing) {
                    homeTile("envelope","信箱") {store.open(.mailbox)}.accessibilityIdentifier("home.mailbox")
                    if store.unreadCount>0 {
                        Text("\(store.unreadCount)").font(.system(size:10,weight:.bold)).foregroundStyle(.white)
                            .frame(minWidth:17,minHeight:17).background(Color(red:0.80,green:0.48,blue:0.43),in:Circle()).offset(x:3,y:-4)
                    }
                }
                homeTile("suitcase.rolling","旅行") {store.open(.journey)}.accessibilityIdentifier("home.journey")
            }
        }
    }
    private var speechBubble: some View {
        Button {pet()} label:{
            VStack(spacing:-1) {
                Text(store.homeSpeech ?? (store.isNight ? "灯还亮着，我在这儿呢。":"今天想去哪儿走走？"))
                    .font(.system(size:12,weight:.medium)).foregroundStyle(KColor.ink).multilineTextAlignment(.center)
                    .lineSpacing(4).padding(.horizontal,12).padding(.vertical,8)
                    .background(.white,in:RoundedRectangle(cornerRadius:13))
                    .overlay(RoundedRectangle(cornerRadius:13).stroke(KColor.ink.opacity(0.6),lineWidth:1.3))
                SpeechTail().fill(.white.opacity(0.96)).frame(width:14,height:11)
            }.shadow(color:.black.opacity(0.03),radius:6,y:3)
        }.buttonStyle(BouncyButtonStyle()).accessibilityIdentifier("home.pet")
    }
    private var travelNote: some View {
        VStack(spacing:13) {
            Image(systemName:"pin.fill").foregroundStyle(KColor.blue).rotationEffect(.degrees(-16))
            Text("我出门走走，\n把想念留在小屋里。")
                .font(.system(size:17,weight:.medium,design:.serif)).lineSpacing(7).multilineTextAlignment(.center)
            Text(store.journey?.isSurprise == true ? "目的地先保密" : (store.currentDestination?.name ?? "旅行中"))
                .font(.system(size:12)).foregroundStyle(KColor.muted)
            if let journey=store.journey {
                Text(journey.returnsAt,style:.relative).font(.system(size:13,weight:.medium,design:.rounded)).monospacedDigit()
                Text("后带信回家").font(.system(size:11)).foregroundStyle(KColor.muted)
            }
            HStack(spacing:16) {
                Button("留言") {store.open(.chat)}
                Button("叫他回来") {store.recallJourney()}
            }.font(.system(size:12,weight:.medium)).tint(KColor.ink).padding(.top,5)
        }.foregroundStyle(KColor.ink).padding(22).frame(width:228)
            .background(KColor.cream.opacity(0.97),in:RoundedRectangle(cornerRadius:8))
            .overlay(RoundedRectangle(cornerRadius:8).stroke(KColor.ink.opacity(0.16)))
            .rotationEffect(.degrees(-3)).shadow(color:.black.opacity(0.10),radius:16,y:7)
    }
    private var careTray: some View {
        VStack {
            Spacer()
            VStack(alignment:.leading,spacing:18) {
                HStack {
                    VStack(alignment:.leading,spacing:4){Text("照顾一下小小的他").font(.system(size:20,weight:.medium,design:.serif));Text("一顿热饭，一件喜欢的衣服。").font(.system(size:12)).foregroundStyle(KColor.muted)}
                    Spacer();Button{withAnimation{showCare=false}}label:{Image(systemName:"xmark.circle.fill").font(.system(size:24)).foregroundStyle(KColor.muted.opacity(0.5))}
                }
                HStack(spacing:12) {
                    ForEach(store.items.filter{$0.category == .food && store.inventory[$0.id,default:0]>0}.prefix(4)) {item in
                        Button {
                            store.feed(item.id);Haptic.tap(enabled:store.hapticsEnabled)
                            withAnimation{showCare=false}
                        } label:{
                            VStack(spacing:8){Image(item.artName).resizable().scaledToFit().frame(height:48);Text(item.name).font(.system(size:12));Text("×\(store.inventory[item.id,default:0])").font(.system(size:11,weight:.medium,design:.rounded)).foregroundStyle(KColor.muted)}
                                .frame(maxWidth:.infinity).padding(.vertical,12).background(.white.opacity(0.7),in:RoundedRectangle(cornerRadius:17))
                        }.buttonStyle(BouncyButtonStyle()).draggable(item.id).accessibilityIdentifier("home.feed.\(item.id)")
                    }
                }
                HStack(spacing:12) {
                    KButton(title:"打开衣柜",symbol:"hanger"){showCare=false;store.open(.wardrobe)}
                    KButton(title:"补充食物",symbol:"basket"){showCare=false;store.open(.shop)}
                }
            }.foregroundStyle(KColor.ink).padding(22)
                .background(.regularMaterial,in:RoundedRectangle(cornerRadius:29))
                .overlay(RoundedRectangle(cornerRadius:29).stroke(.white.opacity(0.85)))
                .shadow(color:.black.opacity(0.08),radius:22,y:-3).padding(14)
        }
    }
    private var arrivalCard: some View {
        HStack(spacing:12) {
            FigmaIcon(name:"mail",size:19,color:KColor.blue).frame(width:36,height:36)
                .background(KColor.paper,in:Circle())
            VStack(alignment:.leading,spacing:4) {
                Text("收到一封信").font(.system(size:14,weight:.medium))
                Text("看山刚回到家").font(.system(size:10)).foregroundStyle(KColor.muted)
            }
            Spacer(minLength:8)
            Button("打开") { withAnimation{showArrival=false};store.open(.mailbox) }
                .font(.system(size:12,weight:.medium)).foregroundStyle(.white)
                .padding(.horizontal,15).padding(.vertical,8).background(KColor.blue,in:Capsule())
                .accessibilityLabel("拆开看看")
        }.foregroundStyle(KColor.ink).padding(12).frame(maxWidth:.infinity)
            .background(.white,in:RoundedRectangle(cornerRadius:22))
            .overlay(RoundedRectangle(cornerRadius:22).stroke(KColor.line,lineWidth:1))
    }
    private func syncRoom(){room.sync(night:store.isNight,away:store.journey != nil,reaction:store.petReaction,outfit:store.equippedItem?.artName,food:store.lastFedItemID.flatMap{store.item($0)?.artName})}
    private func pet(){guard store.journey == nil else{return};store.pet();Haptic.tap(enabled:store.hapticsEnabled);SoundPlayer.shared.play("pet",enabled:store.soundEnabled)}
    private func objectTapped(_ object:String) {
        Haptic.tap(enabled:store.hapticsEnabled)
        switch object {
        case "window","lamp":store.forceNight = !store.isNight;store.showToast(store.isNight ? "把夜色调柔一点，灯会一直亮着":"窗外亮起来啦，今天也慢慢过",symbol:store.isNight ? "moon.stars":"sun.max")
        case "wardrobe":store.open(.wardrobe)
        case "calendar":store.open(.calendar)
        case "food","table":withAnimation{showCare=true}
        case "desk":store.open(.mailbox)
        case "door":store.open(.journey)
        case "bed":store.homeSpeech="被子晒得软软的，困了就歇一会儿。"
        case "fireplace":store.homeSpeech="炉火正暖，心事也可以慢慢融化。"
        case "books":store.homeSpeech="今天翻到一句话：小小的一步，也算出发。"
        case "cushion":store.homeSpeech="这个位置软乎乎的，给你留着。";room.walk(to:135)
        default:store.homeSpeech="这里的小东西，都有我们一起生活的痕迹。"
        }
    }
}
private struct SpeechTail:Shape {
    func path(in rect:CGRect)->Path {var p=Path();p.move(to:CGPoint(x:0,y:0));p.addLine(to:CGPoint(x:rect.midX,y:rect.maxY));p.addLine(to:CGPoint(x:rect.maxX,y:0));p.closeSubpath();return p}
}
