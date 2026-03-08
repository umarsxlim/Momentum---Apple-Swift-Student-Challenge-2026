import SwiftUI
import SpriteKit

struct ContentView: View {
    @State private var scene: MomentumScene = MomentumScene()
    @State private var seatbeltOn = true
    @State private var xRayDisabled = true
    @State private var slowMoDisabled = true
    @State private var switchObstacle = true
    @State private var impactSpeed: Double = 8.0
    @State private var useMetric = true
    @State private var showReport = false
    @State private var lastCrashSpeed: Double = 0.0
    @State private var lastCrashDistance: Double = 0.0
    @State private var isLaunched = false

    var unitConvertedSpeed: String {
        let speedKmh = impactSpeed * 10
        if useMetric {
            return "\(Int(speedKmh)) km/h"
        } else {
            let speedMph = speedKmh / 1.6
            return "\(Int(speedMph)) mph"
        }
    }
    
    var body: some View {
        ZStack(alignment: .bottom) {
            GeometryReader { geo in
                SpriteView(scene: scene)
                    .onAppear {
                        scene.size = geo.size
                        scene.onCrashDetected = { crashSpeed, crashDistance in
                            self.lastCrashSpeed = crashSpeed
                            self.lastCrashDistance = crashDistance
                            
                            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                                withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
                                    self.showReport = true
                                }
                            }
                        }
                    }
            }
            .ignoresSafeArea()
            .blur(radius: showReport ? 15 : 0)

            // Control Panel
            if !showReport {
                HStack(alignment: .center, spacing: 16) {
                    VStack(alignment: .leading, spacing: 15) {
                        HStack {
                            Text("SPEED") // Speed Slider
                                .font(.subheadline).bold()
                            
                            Slider(value: $impactSpeed, in: 2...25, step: 0.5)
                                .onChange(of: impactSpeed) { newValue in
                                    scene.updateSpeed(newValue)
                                }
                                .disabled(isLaunched)
                                .opacity(isLaunched ? 0.5 : 1.0)
                            // Units and Unit Convertor
                            Button(action: { useMetric.toggle() }) {
                                Text(unitConvertedSpeed)
                                    .monospacedDigit()
                                    .frame(width: 90)
                                    .padding(6)
                                    .background(Color.secondary.opacity(0.2))
                                    .cornerRadius(8)
                            }
                            .buttonStyle(.plain)
                        }
                        HStack(spacing: 12) {
                            // Seatbelt Toggle
                            Toggle(isOn: $seatbeltOn) {
                                Label(seatbeltOn ? "BELT: BUCKLED" : "BELT: UNBUCKLED", systemImage: "lock")
                                    .font(.subheadline).bold()
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 4)
                            }
                            .toggleStyle(.button)
                            .clipShape(Capsule())
                            .tint(seatbeltOn ? .green : .red)
                            .glow(color: seatbeltOn ? .green : .red, isOn: true)
                            .frame(maxWidth: .infinity)
                            .onChange(of: seatbeltOn) { newValue in
                                scene.isSeatbeltOn = newValue
                                if newValue { scene.attachSeatbelt() } else { scene.detachSeatbelt() }
                            }
                            .disabled(isLaunched)
                            .opacity(isLaunched ? 0.5 : 1.0)
                            // View Internal and External Toggle
                            Toggle(isOn: $xRayDisabled) {
                                Label(xRayDisabled ? "VIEW: INTERNAL" : "VIEW: EXTERNAL", systemImage: "eye")
                                    .font(.subheadline).bold()
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 4)
                            }
                            .toggleStyle(.button)
                            .clipShape(Capsule())
                            .tint(.cyan)
                            .glow(color: .cyan, isOn: true)
                            .frame(maxWidth: .infinity)
                            .onChange(of: xRayDisabled) { isDisabled in
                                if let carNode = scene.car as? SKSpriteNode {
                                    carNode.texture = SKTexture(imageNamed: isDisabled ? "White_Car" : "Car_Outline")
                                }
                            }
                            // Slow Motion Toggle
                            Toggle(isOn: $slowMoDisabled) {
                                Label(slowMoDisabled ? "SLOW MOTION: OFF" : "SLOW MOTION: ON", systemImage: "slowmo")
                                    .font(.subheadline).bold()
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 4)
                            }
                            .toggleStyle(.button)
                            .clipShape(Capsule())
                            .tint(.cyan)
                            .glow(color: .cyan, isOn: true)
                            .frame(maxWidth: .infinity)
                            .onChange(of: slowMoDisabled) { isDisabled in
                                scene.physicsWorld.speed = isDisabled ? 1.0 : 0.25
                            }
                            // Obstacle Change Toggle
                            Toggle(isOn: $switchObstacle) {
                                Label(switchObstacle ? "OBSTACLE: WALL" : "OBSTACLE: CAR", systemImage: "exclamationmark.triangle")
                                    .font(.subheadline).bold()
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 4)
                            }
                            .toggleStyle(.button)
                            .clipShape(Capsule())
                            .tint(.cyan)
                            .glow(color: .cyan, isOn: true)
                            .frame(maxWidth: .infinity)
                            .onChange(of: switchObstacle) { newValue in
                                scene.isWallMode = newValue
                                scene.reset()
                            }
                            .disabled(isLaunched)
                            .opacity(isLaunched ? 0.5 : 1.0)
                        }
                    }
                    
                    VStack(spacing: 10) {
                        Button(action: {
                            self.isLaunched = true
                            scene.launch(speed: impactSpeed)
                        }) {
                            Label("LAUNCH", systemImage: "speedometer")
                                .font(.subheadline.bold())
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(Color.blue)
                                .foregroundColor(.white)
                                .cornerRadius(12)
                        }
                        .buttonStyle(.plain)
                        .disabled(isLaunched)
                        .opacity(isLaunched ? 0.5 : 1.0)
                        .glow(color: .blue, isOn: !isLaunched)
                        
                        Button(action: {
                            resetSimulation()
                        }) {
                            Label("RESET", systemImage: "arrow.counterclockwise")
                                .font(.subheadline.bold())
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(Color.red, lineWidth: 2)
                                )
                                .foregroundColor(.white)
                                .cornerRadius(12)
                        }
                        .buttonStyle(.plain)
                        .glow(color: .red, isOn: true)
                    }
                    .frame(maxWidth: 200)
                }
                .padding(25)
                .background {
                    RoundedRectangle(cornerRadius: 30, style: .continuous)
                        .fill(.ultraThinMaterial)
                        .overlay(Color.black.opacity(0.3))
                        .mask(RoundedRectangle(cornerRadius: 30, style: .continuous))
                        .shadow(color: .black.opacity(0.4), radius: 20, x: 0, y: 10)
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 30, style: .continuous)
                        .stroke(
                            LinearGradient(colors: [.white.opacity(0.3), .clear, .white.opacity(0.1)], startPoint: .topLeading, endPoint: .bottomTrailing),
                            lineWidth: 1
                        )
                }
                .padding(.horizontal, 30)
                .padding(.bottom, 10)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            if showReport {
                Color.black.opacity(0.2)
                    .ignoresSafeArea()
                    .transition(.opacity)
            }
            
            // Damage Report Overlay
            if showReport {
                DamageReportView(
                    speed: impactSpeed,
                    distance: lastCrashDistance,
                    isSeatbeltOn: seatbeltOn,
                    headImpact: scene.headImpact,
                    torsoImpact: scene.torsoImpact,
                    armsImpact: scene.armsImpact,
                    legsImpact: scene.legsImpact,
                    onDismiss: {
                        resetSimulation()
                    },
                    heartbeatDummy: scene.dummyHeartbeat,
                    useMetric: useMetric
                )
                .transition(.asymmetric(
                    insertion: .scale(scale: 0.9).combined(with: .opacity),
                    removal: .opacity
                ))
                .zIndex(1)
            }
        }
        .preferredColorScheme(.dark)
    }
    
    private func resetSimulation() {
        withAnimation {
            showReport = false
            isLaunched = false
            
            xRayDisabled = true
            slowMoDisabled = true
            
            scene.reset()
            
            scene.physicsWorld.speed = 1.0
            if let carNode = scene.car as? SKSpriteNode {carNode.texture = SKTexture(imageNamed: "White_Car")}
        }
    }
}

// MARK: - Glow Modifier
struct GlowModifier: ViewModifier {
    var color: Color
    var isOn: Bool

    func body(content: Content) -> some View {
        content
            .shadow(color: isOn ? color.opacity(0.5) : .clear, radius: 8)
            .shadow(color: isOn ? color.opacity(0.2) : .clear, radius: 15)
    }
}

extension View {
    func glow(color: Color, isOn: Bool) -> some View {
        self.modifier(GlowModifier(color: color, isOn: isOn))
    }
}
