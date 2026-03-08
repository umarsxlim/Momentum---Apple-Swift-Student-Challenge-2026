import SpriteKit
import AVFoundation

struct PhysicsCategory {
    static let none: UInt32 = 0
    static let car: UInt32 = 0b1
    static let dummy: UInt32 = 0b10
    static let obstacle: UInt32 = 0b100
    static let ground: UInt32 = 0b1000
}

@MainActor
class MomentumScene: SKScene, SKPhysicsContactDelegate {
    var tutorialLabel: SKLabelNode?
    var onCrashDetected: (@MainActor (Double, Double) -> Void)?
    var car: SKNode?
    var dummy: SKNode?
    var seatbeltJoint: SKPhysicsJoint?
    var cameraNode = SKCameraNode()
    var isSeatbeltOn: Bool = true
    var isWallMode: Bool = true
    var isLaunched: Bool = false
    var currentSpeed: Double = 8.0
    var obstacleNode: SKNode?
    var reportScheduled: Bool = false
    var dummyIsFlying: Bool = false
    var obstacleXPosition: CGFloat {
        return (CGFloat(currentSpeed) * 300)
    }
    
    // Sounds
    var carEngine: AVAudioPlayer?
    var windSound: AVAudioPlayer?
    var dummyHeartbeat: AVAudioPlayer?
    
    // Impact tracking for damage heatmap
    var headImpact: Double = 0.0
    var torsoImpact: Double = 0.0
    var armsImpact: Double = 0.0
    var legsImpact: Double = 0.0

    // Store references to body parts for tracking
    var headNode: SKNode?
    var torsoNode: SKNode?
    var armsNode: SKNode?
    var legsNode: SKNode?
    
    override func didMove(to view: SKView) {
        self.scaleMode = .resizeFill
        self.physicsWorld.contactDelegate = self
        self.physicsWorld.gravity = CGVector(dx: 0, dy: -9.8)
        setupScene()
    }
    
    func playSound(_ name: String, ext: String = "wav", volume: Float = 1.0, loop: Bool = false) -> AVAudioPlayer? {
        guard let url = Bundle.module.url(forResource: name, withExtension: ext) else {
            print("❌ Sound not found: \(name)")
            return nil
        }
        let player = try? AVAudioPlayer(contentsOf: url)
        player?.volume = volume
        player?.numberOfLoops = loop ? -1 : 0
        player?.play()
        return player
    }
    
    func setupScene() {
        self.removeAllChildren()
        
        self.addChild(cameraNode)
        self.camera = cameraNode
        cameraNode.position = CGPoint(x: 325, y: self.size.height / 2)
        cameraNode.setScale(0.6)
        
        let sceneWidth = self.size.width
        let sceneHeight = self.size.height
        
        let sky = SKSpriteNode(imageNamed: "Sky_Gradient")
        sky.size = CGSize(width: 5000, height: self.size.height)
        sky.position = .zero
        sky.zPosition = -100
        cameraNode.addChild(sky)

        let horizonY = sceneHeight / 2 - 100
        let carY = horizonY + 40
        let carX: CGFloat = 100
        
        // Launch Label
        let tutorialLabel = SKLabelNode(fontNamed: "ArialRoundedMTBold")
        tutorialLabel.fontSize = 32
        tutorialLabel.text = "Tap 'LAUNCH' to start!"
        tutorialLabel.fontColor = .white
        tutorialLabel.numberOfLines = 2
        tutorialLabel.horizontalAlignmentMode = .center
        tutorialLabel.position = CGPoint(x: carX + 225, y: carY + 120)
        tutorialLabel.zPosition = 10

        addChild(tutorialLabel)
        self.tutorialLabel = tutorialLabel
        
        for _ in 0...1000 {
            let randomX = CGFloat.random(in: -20000...10000)
            let randomY = CGFloat.random(in: (horizonY + 250)...2000)
            let randomScale = CGFloat.random(in: 0.6...2.0)
            createCloud(at: CGPoint(x: randomX, y: randomY), scale: randomScale)
        }
        
        let grassWidth: CGFloat = 30000
        let grassHeight = sceneHeight / 2 - 100
        let grass = SKShapeNode(rectOf: CGSize(width: grassWidth, height: grassHeight))
        grass.fillColor = SKColor(red: 0.2, green: 0.6, blue: 0.2, alpha: 1.0)
        grass.strokeColor = .clear
        grass.position = CGPoint(x: sceneWidth / 2, y: sceneHeight / 4 - 50)
        grass.zPosition = 0.5
        grass.physicsBody?.isDynamic = false

        for _ in 0...4000 {
            let tuftWidth = CGFloat.random(in: 20...40)
            let tuft = SKShapeNode(rectOf: CGSize(width: tuftWidth, height: 2))
            tuft.fillColor = SKColor(red: 0.1, green: 0.4, blue: 0.1, alpha: 0.8)
            tuft.strokeColor = .clear
            let xPos = CGFloat.random(in: -(grassWidth / 2)...(grassWidth / 2))
            let yPos = CGFloat.random(in: -(grassHeight / 2)...(grassHeight / 2))
            tuft.position = CGPoint(x: xPos, y: yPos)
            grass.addChild(tuft)
        }
        addChild(grass)
        
        // Road
        let roadWidth = 30000
        let road = SKShapeNode(rectOf: CGSize(width: roadWidth, height: 30))
        road.fillColor = .darkGray
        road.strokeColor = .lightGray
        road.lineWidth = 2
        road.position = CGPoint(x: sceneWidth / 2, y: horizonY)
        road.zPosition = 1
        road.physicsBody = SKPhysicsBody(rectangleOf: CGSize(width: 30000, height: 30))
        road.physicsBody?.isDynamic = false
        road.physicsBody?.categoryBitMask = PhysicsCategory.ground
        road.physicsBody?.restitution = 0.0
        road.physicsBody?.friction = 0.8
        
        // Road Lines
        let roadLineSize = CGSize(width: 30, height: 2)
        for x in stride(from: -(roadWidth / 2), to: (roadWidth / 2), by: 80) {
            let line = SKShapeNode(rectOf: roadLineSize)
            line.fillColor = .white
            line.strokeColor = .clear
            line.position = CGPoint(x: x, y: 0)
            line.zPosition = 0.1
            road.addChild(line)
        }
        addChild(road)

        // Obstacle
        let obstacleImage = isWallMode ? "Wall" : "Obstacle_Car"
        let obstacle = SKSpriteNode(imageNamed: obstacleImage)
        let obstacleY = isWallMode ? (horizonY + obstacle.size.height / 2) : (carY - 8)
        obstacle.position = CGPoint(x: carX + 450, y: obstacleY)
        obstacle.zPosition = 1.5

        if let texture = obstacle.texture {
            obstacle.physicsBody = SKPhysicsBody(texture: texture, size: obstacle.size)
        }

        obstacle.physicsBody?.isDynamic = !isWallMode
        obstacle.physicsBody?.affectedByGravity = false
        obstacle.physicsBody?.allowsRotation = false
        obstacle.physicsBody?.categoryBitMask = PhysicsCategory.obstacle
        obstacle.physicsBody?.contactTestBitMask = PhysicsCategory.car | PhysicsCategory.dummy
        obstacle.physicsBody?.collisionBitMask = PhysicsCategory.car
        
        self.obstacleNode = obstacle
        addChild(obstacle)
        
        // Car
        let carNode = SKSpriteNode(imageNamed: "White_Car")
        carNode.position = CGPoint(x: carX, y: carY - 8)
        carNode.zPosition = 3
    
        if let texture = carNode.texture {
            carNode.physicsBody = SKPhysicsBody(texture: texture, size: carNode.size)
        }
        
        carNode.physicsBody?.categoryBitMask = PhysicsCategory.car
        carNode.physicsBody?.contactTestBitMask = PhysicsCategory.obstacle
        carNode.physicsBody?.collisionBitMask = PhysicsCategory.obstacle
        carNode.physicsBody?.friction = 0.0
        carNode.physicsBody?.affectedByGravity = false
        carNode.physicsBody?.restitution = 0.0
        addChild(carNode)
        self.car = carNode
        
        // Ragdoll Dummy
        let dummyPosition = CGPoint(x: carNode.position.x + 22, y: carNode.position.y - 7)
        let head = SKShapeNode(circleOfRadius: 8)
        let torso = SKShapeNode(rectOf: CGSize(width: 4, height: 20))
        let legs = SKShapeNode(rectOf: CGSize(width: 20, height: 4))
        let arms = SKShapeNode(rectOf: CGSize(width: 15, height: 3))


        let dummyParts = [head, torso, legs, arms]
        for part in dummyParts {
            part.fillColor = .green
            part.strokeColor = .white
            part.zPosition = 2
            part.physicsBody = SKPhysicsBody(rectangleOf: part.frame.size)
            part.physicsBody?.categoryBitMask = PhysicsCategory.dummy
            part.physicsBody?.collisionBitMask = PhysicsCategory.obstacle | PhysicsCategory.ground
            part.physicsBody?.contactTestBitMask = PhysicsCategory.obstacle | PhysicsCategory.ground
            part.physicsBody?.isDynamic = false
            part.physicsBody?.allowsRotation = false
            part.physicsBody?.affectedByGravity = false
            part.physicsBody?.restitution = 0.0
            part.physicsBody?.friction = 0.5
            self.addChild(part)
        }

        head.position = CGPoint(x: dummyPosition.x, y: dummyPosition.y + 25)
        torso.position = CGPoint(x: dummyPosition.x, y: dummyPosition.y + 10)
        legs.position = CGPoint(x: dummyPosition.x + 10, y: dummyPosition.y)
        arms.position = CGPoint(x: dummyPosition.x + 10, y: dummyPosition.y + 15)
        
        head.name = "head"
        torso.name = "torso"
        legs.name = "legs"
        arms.name = "arms"

        self.headNode = head
        self.torsoNode = torso
        self.legsNode = legs
        self.armsNode = arms
        
        let neck = SKPhysicsJointPin.joint(withBodyA: head.physicsBody!, bodyB: torso.physicsBody!, anchor: CGPoint(x: dummyPosition.x, y: dummyPosition.y + 20))
        let hip = SKPhysicsJointPin.joint(withBodyA: torso.physicsBody!, bodyB: legs.physicsBody!, anchor: CGPoint(x: dummyPosition.x, y: dummyPosition.y))
        let shoulder = SKPhysicsJointPin.joint(withBodyA: torso.physicsBody!, bodyB: arms.physicsBody!, anchor: CGPoint(x: dummyPosition.x, y: dummyPosition.y + 15))

        [neck, hip, shoulder].forEach { self.physicsWorld.add($0) }
        self.dummy = torso
        if isSeatbeltOn { attachSeatbelt() }
    }
    
    // Cloud
    func createCloud(at position: CGPoint, scale: CGFloat) {
        let cloudGroup = SKNode()
        cloudGroup.position = position
        cloudGroup.zPosition = 0.4
        
        let numBlocks = Int.random(in: 3...6)
        for i in 0..<numBlocks {
            let blockW = CGFloat.random(in: 40...80) * scale
            let blockH = CGFloat.random(in: 20...40) * scale
            let block = SKShapeNode(rectOf: CGSize(width: blockW, height: blockH))
            block.fillColor = SKColor.white.withAlphaComponent(0.9)
            block.strokeColor = .clear
            
            let xOffset = CGFloat(i * 30) * scale
            let yOffset = CGFloat.random(in: -10...5) * scale
            block.position = CGPoint(x: xOffset, y: yOffset)
            cloudGroup.addChild(block)
        }
        
        let moveDistance: CGFloat = 25000
        let duration = TimeInterval(500 / scale)
        let moveAction = SKAction.moveBy(x: moveDistance, y: 0, duration: duration)
        cloudGroup.run(moveAction)
        addChild(cloudGroup)
    }
    
    override func update(_ currentTime: TimeInterval) {
        guard isLaunched, let trackNode = dummy ?? car else { return }
        
        let xOffset: CGFloat = dummyIsFlying ? 0 : 150
        let targetX = trackNode.position.x + xOffset
        let targetY = trackNode.position.y + 85
        let lerpFactor: CGFloat = 0.5
        let newX = cameraNode.position.x + (targetX - cameraNode.position.x) * lerpFactor
        let newY = cameraNode.position.y + (targetY - cameraNode.position.y) * lerpFactor
        cameraNode.position = CGPoint(x: newX, y: newY - 20)
        
        if isLaunched && !reportScheduled {
            if let velocity = dummy?.physicsBody?.velocity {
                let speed = sqrt(velocity.dx * velocity.dx + velocity.dy * velocity.dy)
                    
                if isSeatbeltOn == true && speed < 0.5 {
                    scheduleReport()
                }
                else {
                    if speed < 10.0 {
                        scheduleReport()
                    }
                }
            }
        }
    }
    
    func attachSeatbelt() {
        guard let car = car, let dummy = dummy,
              let carBody = car.physicsBody, let dummyBody = dummy.physicsBody else { return }
        detachSeatbelt()
        let spring = SKPhysicsJointSpring.joint(withBodyA: carBody, bodyB: dummyBody, anchorA: car.position, anchorB: dummy.position)
        spring.frequency = 25.0
        spring.damping = 0.5
        physicsWorld.add(spring)
        seatbeltJoint = spring
    }
    
    func detachSeatbelt() {
        if let joint = seatbeltJoint {
            physicsWorld.remove(joint)
            seatbeltJoint = nil
        }
    }
    
    func launch(speed: Double) {
        guard !isLaunched, let carBody = car?.physicsBody else { return }
        
        self.currentSpeed = speed
        obstacleNode?.position.x = obstacleXPosition
        
        tutorialLabel?.run(SKAction.sequence([
            SKAction.fadeOut(withDuration: 0.3),
            SKAction.removeFromParent()
        ]))
        
        isLaunched = true
        let velocityVector = CGVector(dx: CGFloat(currentSpeed) * 100, dy: 0)
        carBody.velocity = velocityVector

        self.children.forEach { node in
            if node.physicsBody?.categoryBitMask == PhysicsCategory.dummy {
                node.physicsBody?.isDynamic = true
                node.physicsBody?.velocity = velocityVector
            }
        }
       
        let zoomIn = SKAction.scale(to: 0.5, duration: 1.5)
        zoomIn.timingMode = .easeIn
            
        cameraNode.run(SKAction.sequence([zoomIn]))
    }
    
    func screenShake(amplitude: CGFloat = 10, duration: TimeInterval = 0.3) {
        let numberOfShakes = Int(duration / 0.05)
        var actions: [SKAction] = []
        for _ in 0..<numberOfShakes {
            let moveX = CGFloat.random(in: -amplitude...amplitude)
            let moveY = CGFloat.random(in: -amplitude...amplitude)
            let shakeAction = SKAction.moveBy(x: moveX, y: moveY, duration: 0.05)
            let reverseAction = shakeAction.reversed()
            actions.append(shakeAction)
            actions.append(reverseAction)
        }
        let shakeSequence = SKAction.sequence(actions)
        cameraNode.run(shakeSequence)
    }

    func scheduleReport() {
        guard !reportScheduled else { return }
        reportScheduled = true
        
        let countdownLabel = SKLabelNode(fontNamed: "ArialRoundedMTBold")
        countdownLabel.fontSize = 80
        countdownLabel.position = CGPoint(x: 0, y: 150)
        countdownLabel.zPosition = 100
        cameraNode.addChild(countdownLabel)
            
        let subtextLabel = SKLabelNode(fontNamed: "ArialRoundedMTBold")
        subtextLabel.text = "Generating Report..."
        subtextLabel.fontSize = 50
        subtextLabel.position = CGPoint(x: 0, y: 100)
        subtextLabel.zPosition = 100
        cameraNode.addChild(subtextLabel)
        
        dummyHeartbeat = playSound("heartbeat", volume: 0.6, loop: true)

        let numbers = ["5", "4", "3", "2", "1"]
        let countdown = numbers.map { text in
            SKAction.sequence([
                SKAction.run { countdownLabel.text = text },
                SKAction.wait(forDuration: 1.0)
            ])
        }
            
        let retrieveReport = SKAction.run {
            countdownLabel.removeFromParent()
            subtextLabel.removeFromParent()
            
            guard self.isLaunched else { return }
            
            let landingPoint = self.dummy?.position.x ?? self.obstacleXPosition
            let distance = Double(max(0, landingPoint - self.obstacleXPosition))
            
            self.onCrashDetected?(self.currentSpeed, distance)
        }

        countdownLabel.run(SKAction.sequence(countdown + [retrieveReport]))
    }
    
    
    nonisolated func didBegin(_ contact: SKPhysicsContact) {
        let mask = contact.bodyA.categoryBitMask | contact.bodyB.categoryBitMask
        let bodyA = contact.bodyA.categoryBitMask == PhysicsCategory.dummy ? contact.bodyA : contact.bodyB
        let velocity = bodyA.velocity
        let node = bodyA.node
        
        Task { @MainActor in
            let nodeName = node?.name
            
            if mask == (PhysicsCategory.car | PhysicsCategory.obstacle) {
                let impactZoom = SKAction.scale(to: 0.7, duration: 0.2)
                impactZoom.timingMode = .easeOut
                cameraNode.run(impactZoom)
                carEngine?.stop()
                car?.physicsBody?.velocity = .zero
                car?.physicsBody?.isDynamic = false
                
                if currentSpeed >= 6.0 {
                    if let mainCarSprite = car as? SKSpriteNode {
                        mainCarSprite.texture = SKTexture(imageNamed: "White_Crumpled")
                    }
                    
                    if let obstacleSprite = obstacleNode as? SKSpriteNode {
                        if isWallMode {
                            obstacleSprite.texture = SKTexture(imageNamed: "Wall_Broken")
                        }
                        else {
                            obstacleSprite.texture = SKTexture(imageNamed: "Obstacle_Crumpled")
                        }
                    }
                }
                
                if !isWallMode {
                    obstacleNode?.physicsBody?.isDynamic = true
                    obstacleNode?.physicsBody?.affectedByGravity = false
                    obstacleNode?.physicsBody?.mass = 4.0
                    obstacleNode?.physicsBody?.linearDamping = 4.0
                    obstacleNode?.physicsBody?.velocity = CGVector(dx: CGFloat(currentSpeed) * 80, dy: 0)
                }
        
                screenShake(amplitude: CGFloat(currentSpeed) * 1.5, duration: 0.1)
                
                if isSeatbeltOn {
                    let shortCrash = SKAction.playSoundFileNamed("crash_sound_short.wav", waitForCompletion: false)
                    self.run(shortCrash)
                    applySeatbeltSnapback()
                }
                
                else {
                    if currentSpeed >= 6.0 { // 60kph - 30mph
                        let glassCrash = playSound("crash_sound_with_glass", volume: 0.6)
                        
                        let windshieldLaunch = CGVector(dx: CGFloat(currentSpeed) * 75, dy: CGFloat(currentSpeed) * 65)
                        dummyIsFlying = true
                        windSound = playSound("wind", ext: "mp3", volume: 0.8, loop: true)

                        self.children.forEach { node in
                            if node.physicsBody?.categoryBitMask == PhysicsCategory.dummy {
                                node.physicsBody?.velocity = windshieldLaunch
                                node.physicsBody?.applyAngularImpulse(0.1)
                                node.physicsBody?.allowsRotation = true
                                node.physicsBody?.affectedByGravity = true
                                node.physicsBody?.linearDamping = 0.3
                                node.physicsBody?.angularDamping = 0.5
                                node.physicsBody?.collisionBitMask = PhysicsCategory.obstacle | PhysicsCategory.ground | PhysicsCategory.car
                            }
                        }
                    }
                    
                    else {
                        let shortCrash = SKAction.playSoundFileNamed("crash_sound_short.wav", waitForCompletion: false)
                        self.run(shortCrash)
                        self.children.forEach { node in
                            if node.physicsBody?.categoryBitMask == PhysicsCategory.dummy {
                                node.physicsBody?.applyAngularImpulse(0.1)
                                node.physicsBody?.allowsRotation = true
                                node.physicsBody?.affectedByGravity = true
                                node.physicsBody?.linearDamping = 0.3
                                node.physicsBody?.angularDamping = 0.5
                                node.physicsBody?.velocity = .zero
                            }
                        }
                    }
                }
            }
            if mask == (PhysicsCategory.dummy | PhysicsCategory.ground) || mask == (PhysicsCategory.dummy | PhysicsCategory.obstacle) {
                let velocityMagnitude = sqrt(velocity.dx * velocity.dx + velocity.dy * velocity.dy)
                let impactForce = Double(velocityMagnitude) / 100.0 // Normalize
                windSound?.stop()
                let dummyThud = SKAction.playSoundFileNamed("thud.wav", waitForCompletion: false)
                self.run(dummyThud)
                
                // Track which body part hit and store max impact
                if let name = nodeName {
                    switch name {
                    case "head":
                        headImpact = max(headImpact, impactForce)
                    case "torso":
                        torsoImpact = max(torsoImpact, impactForce)
                    case "legs":
                        legsImpact = max(legsImpact, impactForce)
                    case "arms":
                        armsImpact = max(armsImpact, impactForce)
                    default:
                        break
                    }
                }
                
                self.children.forEach { node in
                    if node.physicsBody?.categoryBitMask == PhysicsCategory.dummy {
                        node.physicsBody?.linearDamping = 0.8
                        node.physicsBody?.angularDamping = 0.8
                    }
                }
            }
        }
    }

    @MainActor
    func applySeatbeltSnapback() {
        guard let car = car, let dummy = dummy,
              let carBody = car.physicsBody, let dummyBody = dummy.physicsBody else { return }
        detachSeatbelt()
        let spring = SKPhysicsJointSpring.joint(withBodyA: carBody, bodyB: dummyBody, anchorA: dummy.position, anchorB: dummy.position)
        spring.frequency = 25.0
        spring.damping = 0.3
        physicsWorld.add(spring)
        self.seatbeltJoint = spring
    }
    
    func updateSpeed(_ speed: Double) {
        self.currentSpeed = speed
    }
    
    func reset() {
        isLaunched = false
        reportScheduled = false
        dummyIsFlying = false
        cameraNode.removeAllChildren()
        headImpact = 0.0
        torsoImpact = 0.0
        armsImpact = 0.0
        legsImpact = 0.0
        dummyHeartbeat?.stop()
        dummyHeartbeat = nil
        setupScene()
    }
}
