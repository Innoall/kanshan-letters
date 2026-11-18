import SpriteKit
import UIKit
import SwiftUI

/// The home is built from the original individual illustration layers.
/// Frame textures use a common foot pivot, so changing actions never moves the feet.
@MainActor
final class RoomScene: SKScene {
    var onPet: (() -> Void)?
    var onObject: ((String) -> Void)?
    var onCharacterXChange: ((CGFloat) -> Void)?
    private var lastPositionReport: TimeInterval = 0
    private let world = SKNode()
    private let character = SKSpriteNode()
    private let walkingOutfit = SKSpriteNode()
    private var walkingOutfitFrames: [SKTexture] = []
    private var walkFrameEnds: [Int] = []
    private var displayedWalkFrame: Int?
    private let shadow = SKShapeNode(ellipseOf: CGSize(width: 54, height: 12))
    private let nightShade = SKSpriteNode(color: UIColor(red: 0.13, green: 0.20, blue: 0.38, alpha: 1), size: .zero)
    private let window = SKSpriteNode()
    private let halo = SKShapeNode(circleOfRadius: 35)
    private var dressedTexture: SKTexture?
    private var textures: [String: [SKTexture]] = [:]
    private var isAway = false
    private var night = false
    private var lastReaction: PetReaction = .idle
    private var outfitName: String?
    private var ready = false
    private var nextIdleWalk: TimeInterval = 0
    private var lastTouchTime: TimeInterval = 0
    private var reducedMotion = UIAccessibility.isReduceMotionEnabled
    private var groundX: CGFloat = 183
    private let referenceSize = CGSize(width: 390, height: 844)

    override func didMove(to view: SKView) {
        if ready { isPaused=false; buildRoom(); return }
        ready = true
        backgroundColor = .clear
        scaleMode = .resizeFill
        addChild(world)
        loadTextures()
        loadWalkTiming()
        buildRoom()
        nextIdleWalk = 5
    }
    override func didChangeSize(_ oldSize: CGSize) {
        guard ready else { return }
        buildRoom()
    }
    private func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        CGPoint(x: x * size.width / 390, y: (844-y) * size.height / 844)
    }
    private var scale: CGFloat { size.width / 390 }
    private func loadTextures() {
        for (key, count) in [("Walk",36),("Pet",32)] {
            let prefix = key.lowercased() == "walk" ? "walk" : "pet"
            textures[key] = (1...count).compactMap { i in
                guard let url = Bundle.main.url(forResource: String(format: "%@_%02d", prefix, i), withExtension: "png", subdirectory: "Animations/\(key)"),
                      let image = UIImage(contentsOfFile: url.path) else { return nil }
                let t = SKTexture(image: image); t.filteringMode = .linear; return t
            }
        }
    }
    /// The source pack has five short inbetweens. Use its millisecond timecodes
    /// so display refreshes never accumulate rounding error across the loop.
    private func loadWalkTiming() {
        struct Timing: Decodable { let frameDurationsMs: [Int] }
        guard let url = Bundle.main.url(forResource: "animation-manifest", withExtension: "json", subdirectory: "Animations/Walk"),
              let data = try? Data(contentsOf: url),
              let timing = try? JSONDecoder().decode(Timing.self, from: data),
              timing.frameDurationsMs.count == textures["Walk"]?.count,
              timing.frameDurationsMs.allSatisfy({ $0 > 0 }) else { return }
        var end = 0
        walkFrameEnds = timing.frameDurationsMs.map { end += $0; return end }
    }

    private func loadWalkingOutfit(_ name: String?) -> [SKTexture] {
        guard let name,
              let url = Bundle.main.url(forResource: name, withExtension: "png", subdirectory: "Animations/WearWalk"),
              let image = UIImage(contentsOfFile: url.path) else { return [] }
        let sheet = SKTexture(image: image)
        let tile: CGFloat = 1.0 / 6
        return (0..<36).map { index in
            // PNG rows start at the top, SpriteKit texture coordinates at the bottom.
            let rect = CGRect(x: CGFloat(index % 6) * tile, y: CGFloat(5 - index / 6) * tile,
                              width: tile, height: tile)
            let texture = SKTexture(rect: rect, in: sheet)
            texture.filteringMode = .linear
            return texture
        }
    }

    @discardableResult
    private func art(_ name: String, x: CGFloat, y: CGFloat, width: CGFloat, z: CGFloat, hotspot: String? = nil) -> SKSpriteNode {
        let texture = SKTexture(imageNamed: name)
        let node = SKSpriteNode(texture: texture)
        let ratio = texture.size().height / max(texture.size().width,1)
        node.size = CGSize(width: width * scale, height: width * scale * ratio)
        node.position = p(x,y); node.zPosition = z; node.name = hotspot
        world.addChild(node)
        return node
    }
    private func buildRoom() {
        world.removeAllChildren()
        let background = art("room_base", x: 195, y: 422, width: 390, z: 0)
        background.size = size
        window.texture = SKTexture(imageNamed: night ? "window_night" : "window_day")
        // The layer bounds below come from the final 390x844 Figma home frame.
        window.size = CGSize(width: 109.67*scale, height: 112*scale)
        window.position = p(224.17,211.33); window.zPosition = 2; window.name = "window"
        world.addChild(window)
        addWindowSnow()
        art("bookshelf",x:84.33,y:216.5,width:81.33,z:3,hotspot:"books")
        let lamp = art("lamp",x:144,y:162.5,width:35.33,z:4,hotspot:"lamp")
        if !reducedMotion {
            lamp.run(.repeatForever(.sequence([.rotate(toAngle: 0.018,duration: 2.8),.rotate(toAngle: -0.018,duration: 3.2)])))
        }
        art("bed",x:141.67,y:338.67,width:280.67,z:5,hotspot:"bed")
        art("wardrobe",x:63.17,y:442.17,width:91,z:6,hotspot:"wardrobe")
        art("door",x:148.5,y:428.17,width:68.33,z:4,hotspot:"door")
        art("boots",x:147.33,y:478.67,width:70,z:7)
        art("calendar",x:232.17,y:394,width:75,z:6,hotspot:"calendar")
        art("display_shelf",x:237.5,y:441.83,width:91,z:6,hotspot:"books")
        art("desk",x:256.33,y:511.17,width:95.33,z:8,hotspot:"desk")
        art("ladder",x:295.33,y:441.83,width:92,z:9)
        art("carpet",x:170,y:639.33,width:231.33,z:5)
        art("cushion",x:112.5,y:638.33,width:88.33,z:6,hotspot:"cushion")
        art("table",x:244.17,y:660.83,width:101.67,z:18,hotspot:"table")
        art("bench",x:176.67,y:743.17,width:80,z:7,hotspot:"bench")
        art("nightstand",x:282.5,y:770.83,width:48.33,z:7,hotspot:"books")
        art("fireplace",x:25.67,y:531.5,width:51.33,z:12,hotspot:"fireplace")
        art("food_bowl",x:30.83,y:631.67,width:61.67,z:14,hotspot:"food")
        addFirelight()
        addSteam()
        shadow.position = p(groundX,617)
        shadow.setScale(scale)
        shadow.fillColor = UIColor(white:0.18,alpha:0.11);shadow.strokeColor = .clear; shadow.zPosition = 13
        world.addChild(shadow)
        character.removeAllActions()
        character.texture = textures["Pet"]?.first ?? SKTexture(imageNamed: "character_standing_compact")
        character.anchorPoint = CGPoint(x:0.5,y:17.0/320)
        character.setScale(1)
        character.size = CGSize(width:108*scale,height:108*scale)
        character.position = p(groundX,617);character.zPosition = 15;character.name = "character"
        world.addChild(character)
        walkingOutfit.anchorPoint = character.anchorPoint
        walkingOutfit.size = character.size
        walkingOutfit.zPosition = 0.1
        if walkingOutfit.parent == nil { character.addChild(walkingOutfit) }
        applyClothing()
        nightShade.size = size;nightShade.position = CGPoint(x:size.width/2,y:size.height/2)
        nightShade.zPosition = 25;nightShade.alpha = night ? 0.23 : 0
        world.addChild(nightShade)
        halo.position = p(144,239);halo.zPosition = 26;halo.fillColor = UIColor(red:1,green:0.82,blue:0.48,alpha:0.13)
        halo.strokeColor = .clear;halo.glowWidth = 35*scale;halo.setScale(scale);halo.alpha = night ? 1 : 0.25
        world.addChild(halo)
        character.isHidden = isAway;shadow.isHidden = isAway
    }
    private func addWindowSnow() {
        let crop = SKCropNode()
        let mask = SKShapeNode(circleOfRadius: 46*scale)
        mask.fillColor = .white;mask.strokeColor = .clear;crop.maskNode=mask
        crop.position = p(224.17,211.33);crop.zPosition=3
        for i in 0..<18 {
            let dot = SKShapeNode(circleOfRadius: CGFloat(1+i%3)*0.65*scale)
            dot.fillColor=UIColor.white.withAlphaComponent(0.6);dot.strokeColor = .clear
            let x=CGFloat((i*37)%94-47)*scale
            dot.position=CGPoint(x:x,y:CGFloat((i*23)%100-50)*scale)
            if !reducedMotion {
                let duration=Double(6+i%5)
                dot.run(.repeatForever(.sequence([.moveBy(x:10*scale,y:-105*scale,duration:duration),.run { [weak dot, weak self] in guard let self else{return};dot?.position=CGPoint(x:x,y:55*self.scale)}])))
            }
            crop.addChild(dot)
        }
        world.addChild(crop)
    }
    private func addFirelight() {
        let glow = SKShapeNode(ellipseOf:CGSize(width:42*scale,height:55*scale))
        glow.position=p(25.67,553);glow.zPosition=16
        glow.fillColor=UIColor(red:1,green:0.59,blue:0.29,alpha:0.13);glow.strokeColor = .clear;glow.glowWidth=19*scale
        if !reducedMotion {glow.run(.repeatForever(.sequence([.fadeAlpha(to:0.42,duration:0.7),.fadeAlpha(to:0.9,duration:1.1)])))}
        world.addChild(glow)
    }
    private func addSteam() {
        guard !reducedMotion else {return}
        for i in 0..<3 {
            let path=CGMutablePath();path.move(to:.zero);path.addCurve(to:CGPoint(x:2,y:19),control1:CGPoint(x:-5,y:6),control2:CGPoint(x:7,y:12))
            let steam=SKShapeNode(path:path);steam.strokeColor=UIColor.white.withAlphaComponent(0.6);steam.lineWidth=1.5
            steam.position=p(25+CGFloat(i)*4,603);steam.zPosition=19;steam.alpha=0
            steam.run(.repeatForever(.sequence([.wait(forDuration:Double(i)*0.6),.group([.fadeIn(withDuration:0.7),.moveBy(x:0,y:12,duration:1)]),.group([.fadeOut(withDuration:1),.moveBy(x:2,y:14,duration:1)]),.run{[weak steam,weak self] in guard let self else{return};steam?.position=self.p(25+CGFloat(i)*4,603)}])))
            world.addChild(steam)
        }
    }
    func sync(night: Bool, away: Bool, reaction: PetReaction, outfit: String?, food: String? = nil) {
        if self.night != night {
            self.night=night
            window.texture=SKTexture(imageNamed:night ? "window_night":"window_day")
            nightShade.run(.fadeAlpha(to:night ? 0.23:0,duration:1.2))
            halo.run(.fadeAlpha(to:night ? 1:0.25,duration:1.2))
        }
        if outfitName != outfit {
            outfitName = outfit
            walkingOutfitFrames = loadWalkingOutfit(outfit)
            if ready { applyClothing() }
        }
        if isAway != away {
            isAway=away
            if away {
                stopCharacterMotion()
                idle()
                character.run(.fadeOut(withDuration:0.4));shadow.isHidden=true
            } else {
                character.isHidden=false;character.alpha=0;shadow.isHidden=false
                character.run(.sequence([.fadeIn(withDuration:0.5),.run{self.celebrate()}]))
            }
        }
        guard reaction != lastReaction else {return}
        lastReaction=reaction
        if !away {
            switch reaction {
            case .petting: pet()
            case .feeding: feed(food)
            case .happy: celebrate()
            default: break
            }
        }
    }
    private func applyClothing() {
        // The supplied worn costumes are complete illustrations. Product
        // thumbnails have different folds/proportions and are not costume layers.
        // Wardrobe and room use the same normalized image and the same foot pivot.
        dressedTexture = outfitName.map { SKTexture(image: CompanionArtwork.frame(for: $0)) }
        dressedTexture?.filteringMode = .linear
        stopCharacterMotion()
        idle()
    }
    private func stopCharacterMotion() {
        character.removeAllActions()
        character.setScale(1)
        character.zRotation = 0
        groundX = character.position.x / max(scale, 0.01)
        shadow.removeAllActions()
        shadow.position = character.position
        walkingOutfit.isHidden = true
        displayedWalkFrame = nil
    }
    private func petAction() -> SKAction {
        if dressedTexture != nil {
            return .sequence([.scaleY(to: 0.97, duration: 0.32), .scaleY(to: 1.01, duration: 0.36),
                              .scaleY(to: 0.98, duration: 0.32), .scaleY(to: 1, duration: 0.36),
                              .wait(forDuration: 1.2)])
        }
        guard let frames = textures["Pet"], !frames.isEmpty else { return .wait(forDuration: 0.1) }
        return .animate(with: frames, timePerFrame: 0.08, resize: false, restore: false)
    }
    private func idle() {
        character.removeAction(forKey: "breathing")
        walkingOutfit.isHidden = true
        displayedWalkFrame = nil
        character.texture = dressedTexture ?? textures["Pet"]?.first
        character.yScale = 1; character.zRotation = 0
        if !reducedMotion {
            character.run(.repeatForever(.sequence([.scaleY(to:1.012,duration:1.7),.scaleY(to:1,duration:1.8)])),withKey:"breathing")
        }
    }
    func pet() {
        guard !isAway else {return}
        stopCharacterMotion()
        character.texture = dressedTexture ?? textures["Pet"]?.first
        character.run(.sequence([petAction(),.run{self.idle()}]),withKey:"action")
        hearts(at:character.position)
    }
    func feed(_ foodArtName: String? = nil) {
        guard !isAway else {return}
        stopCharacterMotion()
        character.texture = dressedTexture ?? textures["Pet"]?.first
        character.run(.sequence([petAction(),.run{self.idle()}]),withKey:"action")
        hearts(at:character.position,color:UIColor(red:0.92,green:0.68,blue:0.35,alpha:1))
        if let foodArtName, !reducedMotion {
            let food=SKSpriteNode(imageNamed:foodArtName)
            food.size=CGSize(width:45*scale,height:45*scale);food.zPosition=32
            food.position=CGPoint(x:character.position.x+75*scale,y:character.position.y+30*scale)
            world.addChild(food)
            food.run(.sequence([.group([.move(to:CGPoint(x:character.position.x+16*scale,y:character.position.y+75*scale),duration:0.65),.rotate(byAngle:-0.25,duration:0.65)]),.group([.scale(to:0.2,duration:0.3),.fadeOut(withDuration:0.3)]),.removeFromParent()]))
        }
    }
    private func celebrate() {
        stopCharacterMotion()
        hearts(at: character.position)
        idle()
    }
    private func hearts(at point:CGPoint,color:UIColor=UIColor(red:0.88,green:0.59,blue:0.58,alpha:1)) {
        guard !reducedMotion else {return}
        for i in 0..<5 {
            let heart=SKLabelNode(text:i%2==0 ? "♡":"✦");heart.fontSize=CGFloat(15+i%3*3)*scale;heart.fontColor=color
            heart.position=CGPoint(x:point.x+CGFloat(i-2)*15*scale,y:point.y+105*scale);heart.zPosition=35;heart.alpha=0
            world.addChild(heart)
            heart.run(.sequence([.wait(forDuration:Double(i)*0.12),.fadeIn(withDuration:0.2),.group([.moveBy(x:CGFloat(i-2)*8*scale,y:55*scale,duration:1.2),.fadeOut(withDuration:1.2)]),.removeFromParent()]))
        }
    }
    func walk(to refX: CGFloat) {
        guard !isAway, character.action(forKey: "action") == nil,
              let frames = textures["Walk"], let cycleMs = walkFrameEnds.last else { return }
        let target = min(max(refX, 122), 240)
        let startX = character.position.x / scale
        let distance = target - startX
        guard abs(distance) >= 1 else { return }

        character.removeAction(forKey: "breathing")
        character.xScale = distance < 0 ? -1 : 1
        character.yScale = 1
        let duration = Double(abs(distance) / 29)
        walkingOutfit.isHidden = walkingOutfitFrames.count != frames.count
        let move = SKAction.customAction(withDuration: duration) { [weak self] _, elapsed in
            guard let self else { return }
            let phaseMs = Int(Double(elapsed) * 1000) % cycleMs
            let index = self.walkFrameEnds.firstIndex(where: { phaseMs < $0 }) ?? 0
            if self.displayedWalkFrame != index {
                self.character.texture = frames[index]
                if !self.walkingOutfit.isHidden { self.walkingOutfit.texture = self.walkingOutfitFrames[index] }
                self.displayedWalkFrame = index
            }
            let fraction = min(elapsed / CGFloat(duration), 1)
            self.groundX = startX + distance * fraction
            self.character.position = self.p(self.groundX, 617)
            self.shadow.position = self.character.position
        }
        character.run(.sequence([move, .run { [weak self] in
            guard let self else { return }
            self.groundX = target
            self.character.position = self.p(target, 617)
            self.shadow.position = self.character.position
            self.character.xScale = 1
            self.idle()
        }]), withKey: "action")
    }
    override func update(_ currentTime:TimeInterval) {
        if currentTime-lastPositionReport>0.15 {
            lastPositionReport=currentTime
            onCharacterXChange?(character.position.x/max(size.width,1))
        }
        guard !isAway,!reducedMotion else {return}
        if nextIdleWalk==5 {nextIdleWalk=currentTime+5}
        if currentTime>nextIdleWalk {
            nextIdleWalk=currentTime+Double.random(in:12...20)
            // Give an idle stroll enough distance for at least one complete stride.
            let target: CGFloat = groundX < 184 ? .random(in: 225...240) : .random(in: 125...142)
            walk(to: target)
        }
    }
    override func touchesBegan(_ touches:Set<UITouch>,with event:UIEvent?) {
        guard let touch=touches.first else {return}
        let location=touch.location(in:self)
        let refX=location.x/scale
        if !isAway,abs(location.x-character.position.x)<65*scale,
           location.y>character.position.y-12*scale,location.y<character.position.y+125*scale {
            lastTouchTime=Date.timeIntervalSinceReferenceDate;onPet?();return
        }
        let hit=nodes(at:location).first{node in node.name != nil}
        if let name=hit?.name {onObject?(name)}
        else if location.y<size.height*0.38 {walk(to:refX)}
    }
    override func touchesMoved(_ touches:Set<UITouch>,with event:UIEvent?) {
        guard Date.timeIntervalSinceReferenceDate-lastTouchTime>1.8,let touch=touches.first else{return}
        let location=touch.location(in:self)
        if abs(location.x-character.position.x)<60*scale,abs(location.y-character.position.y-70*scale)<65*scale {
            lastTouchTime=Date.timeIntervalSinceReferenceDate;onPet?()
        }
    }
}


/// Keep the SpriteKit renderer alive across full-screen SwiftUI presentations.
/// A reattached view explicitly resumes drawing and restores its scene size.
struct RoomRenderer: UIViewRepresentable {
    let scene: RoomScene
    var isActive = true
    func makeUIView(context: Context) -> RoomSKView {
        let view=RoomSKView()
        view.backgroundColor = .clear
        view.allowsTransparency=true
        view.preferredFramesPerSecond=60
        view.ignoresSiblingOrder=true
        view.presentScene(scene)
        return view
    }
    func updateUIView(_ view: RoomSKView, context: Context) {
        if view.scene !== scene {view.presentScene(scene)}
        if view.window != nil {view.isPaused = !isActive;scene.isPaused = !isActive}
    }
}
final class RoomSKView: SKView {
    override func layoutSubviews() {
        super.layoutSubviews()
        if bounds.width>0,bounds.height>0,scene?.size != bounds.size {scene?.size=bounds.size}
    }
    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil {isPaused=false;scene?.isPaused=false;setNeedsDisplay()}
    }
}
