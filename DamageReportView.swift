import SwiftUI
import AVFoundation

public struct DamageReportView: View {
    public var speed: Double
    public var distance: Double
    public var isSeatbeltOn: Bool
    public var headImpact: Double
    public var torsoImpact: Double
    public var armsImpact: Double
    public var legsImpact: Double
    public var onDismiss: () -> Void
    public var heartbeatDummy: AVAudioPlayer?
    public var useMetric: Bool
    
    private let mission = [
        "Try launching with the same speed but with and without a seatbelt and compare the results.",
        "At what speed does the seatbelt tension become lethal?",
        "Try the lowest speed possible with and without a belt, is there a big difference?",
        "What happens if you double your speed? Is the damage twice as worse?",
        "Is a seatbelt required on lower speeds? Test out the difference with and without a seatbelt.",
        "At what speed without a seatbelt could you fly through the windshield? Hint: Not very high!",
        "A seatbelt stops your body but not your head. At medium speeds, does the heatmap show head damage even with the belt on?"
    ]

    @State private var randomMission: String = ""
    @State private var flatlineSound: AVAudioPlayer?
    
    var gForce: Double {
        let velocity = speed * 5
        let d = isSeatbeltOn ? 0.5 : 0.1
        return (velocity * velocity) / (2 * 9.8 * d)
    }
    
    var tension: Double {
        let mass = 75.0
        let velocity = speed
        let stoppingDistance = 0.5
        return ((0.5 * mass * velocity * velocity) / stoppingDistance)
    }
    
    var seatbeltImpactValue: Double {
        return tension / 3000.0
    }
    
    var totalHeadDamage: Double {
        isSeatbeltOn ? headImpact + tension / 7500 : headImpact + legsImpact / 4
    }
    
    var totalArmDamage: Double {
        isSeatbeltOn ? armsImpact + tension / 25000 : armsImpact + legsImpact / 4
    }
    
    var totalTorsoDamage: Double {
        let trueTorsoDamage = max(torsoImpact, armsImpact)
        return isSeatbeltOn ? max(trueTorsoDamage, seatbeltImpactValue) : trueTorsoDamage + legsImpact / 4
    }
    
    var totalLegDamage: Double {
        isSeatbeltOn ? legsImpact + tension / 22000 : legsImpact
    }
    
    public var body: some View {
        VStack(spacing: 0) {
            Text("CRASH REPORT")
                .font(.system(size: 40, weight: .black, design: .rounded))
                .padding(.top, 20)
            
            Divider()
                .background(Color.white.opacity(0.5))
                .padding(.vertical, 20)
            
            HStack(spacing: 0) {
                
                // Impact Stats
                VStack(alignment: .leading, spacing: 25) {
                    StatRow(label: "IMPACT SPEED", value: useMetric ?
                            String(format: "%.1f km/h", speed * 10)  :
                            String(format: "%.1f mph", speed * 10 / 1.6),
                            color: (speed * 10) >= 110 ? .red : (speed * 10) >= 50 ? .yellow : .green)
                    
                    StatRow(label: "G FORCE ON IMPACT", value: String(format: "%.1f G", gForce),
                            color: gForce > 20 ? .red : .yellow)
                    
                    if !isSeatbeltOn {
                        StatRow(label: "EJECTION DISTANCE", value: String(format: "%.1f m", distance / 40),
                                color: distance > 0 ? .red : .green)
                    }
                    
                    // Seatbelt Info
                    VStack(alignment: .leading, spacing: 4) {
                        if !isSeatbeltOn {
                            StatRow(label: "SEATBELT", value: "OFF", color: .red)
                            Text("⚠️ UNRESTRAINED")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                .foregroundColor(.red)
                            Text("Wearing a seatbelt would have reduced g force by 80%")
                                .font(.system(size: 16, design: .rounded))
                                .foregroundColor(.white)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    
                    Divider().background(Color.white.opacity(0.2))
                    
                    if isSeatbeltOn {
                        VStack(alignment: .leading, spacing: 15) {
                            StatRow(label: "SEATBELT TENSION",
                                    value: "\(Int(tension)) N",
                                    color: tension > 5000 ? .red : (tension > 3000 ? .yellow : .green))
                            
                            Label {
                                Text(tension > 9000 ? "FATAL: Life threatening internal bleeding" :
                                        tension > 7000 ? "CRITICAL: Severe chest injury, lungs may collapse" :
                                        tension > 5000 ? "DANGER: Severe internal injury risk" :
                                        tension > 3000 ? "CAUTION: Risk of ribcage fractures" :
                                        "SAFE: Tension within human tolerance")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                            }
                            icon: {
                                Image(systemName: tension > 5000 ? "exclamationmark.triangle.fill" : "checkmark.shield.fill")
                            }
                            .foregroundColor(tension > 9000 ? .purple : tension > 5000 ? .red : (tension > 3000 ? .yellow : .green))
                        }
                    }
                    
                    // Experiment for user to try
                    VStack(alignment: .leading, spacing: 10) {
                        Text("NEXT EXPERIMENT")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundColor(.cyan)
                        
                        Text(randomMission)
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                            .padding()
                            .background(Color.cyan.opacity(0.15))
                            .cornerRadius(8)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                
                // Dummy Heatmap and Diagnosis
                VStack(alignment: .leading, spacing: 15) {
                    Text("DAMAGE HEATMAP")
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .multilineTextAlignment(.center)
                        .foregroundColor(.white)
                    
                    DummyHeatmapView(
                        headImpact: totalHeadDamage,
                        torsoImpact: totalTorsoDamage,
                        armsImpact: totalArmDamage,
                        legsImpact: totalLegDamage
                    )
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            
            // Footer
            Button(action: {
                heartbeatDummy?.stop()
                flatlineSound?.stop()
                onDismiss()
            }) {
                Text("DISMISS REPORT")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)
                    .background(Color.blue)
                    .foregroundColor(.white)
                    .cornerRadius(15)
            }
            .padding(.top, 15)
        }
        .padding(30)
        .onAppear {
            randomMission = mission.randomElement() ?? "Try without a seatbelt!"
            
            let isFatal = totalHeadDamage >= 3.0 || totalTorsoDamage >= 3.0
                // If either the torso or head is purple color the sound played is a flatline heart, else its a beating heart
                if isFatal {
                    heartbeatDummy?.stop()
                    if let url = Bundle.module.url(forResource: "heart_flatline", withExtension: "mp3") {
                        self.flatlineSound = try? AVAudioPlayer(contentsOf: url)
                        flatlineSound?.volume = 0.1
                        flatlineSound?.play()
                    }
                }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.ultraThinMaterial)
        .cornerRadius(24)
        .overlay(RoundedRectangle(cornerRadius: 30).stroke(Color.white.opacity(0.1), lineWidth: 2))
        .padding(.horizontal, 80)
        .padding(.vertical, 150)
        }
}

struct StatRow: View {
    var label: String
    var value: String
    var color: Color = .white
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label)
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundColor(.white)
            Text(value)
                .font(.system(size: 32, weight: .black, design: .rounded))
                .foregroundColor(color)
        }
    }
}

struct DummyHeatmapView: View {
    var headImpact: Double
    var torsoImpact: Double
    var armsImpact: Double
    var legsImpact: Double

    @State private var pulseOpacity: Double = 0.4

    // Impact Text Colors
    func impactColor(_ impact: Double) -> Color {
        if impact < 0.5 { return .green }
        else if impact < 1.5 { return .yellow }
        else if impact < 3.0 { return .red }
        else { return .purple }
    }
    // Injury Descriptions Based on Damage
    func injuryDescription(for impact: Double, area: String) -> String {
        if impact < 0.5 { return "STABLE" }
        switch area {
        case "Head":
            if impact < 1.5 { return "MINOR CONCUSSION" }
            if impact < 3.0 { return "SKULL FRACTURE" }
            return "SKULL CRUSHED"
        case "Torso":
            if impact < 1.5 { return "BRUISED RIBS" }
            if impact < 3.0 { return "INTERNAL BLEEDING" }
            return "ORGAN RUPTURE"
        default:
            if impact < 1.5 { return "OPEN WOUNDS" }
            if impact < 3.0 { return "BONE FRACTURE" }
            return "SHATTERED LIMB"
        }
    }
    
    var body: some View {
        HStack(alignment: .center, spacing: 0) {
            // Dummy Heatmap
            VStack(spacing: 8) {
                // Head
                Circle()
                    .fill(impactColor(headImpact))
                    .opacity(headImpact >= 1.5 ? pulseOpacity : 1.0)
                    .frame(width: 50, height: 50)
                    .overlay(Circle().stroke(Color.white, lineWidth: 2))
                
                // Torso and Arms
                RoundedRectangle(cornerRadius: 6)
                    .fill(impactColor(torsoImpact))
                    .opacity(torsoImpact >= 1.5 ? pulseOpacity : 1.0)
                    .frame(width: 45, height: 90)
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.white, lineWidth: 2))
                    .overlay(
                        HStack(spacing: 75) {
                            Capsule()
                                .fill(impactColor(armsImpact))
                                .opacity(armsImpact >= 1.5 ? pulseOpacity : 1.0)
                                .frame(width: 15, height: 70)
                                .overlay(Capsule().stroke(Color.white, lineWidth: 2))
                            Capsule()
                                .fill(impactColor(armsImpact))
                                .opacity(armsImpact >= 1.5 ? pulseOpacity : 1.0)
                                .frame(width: 15, height: 70)
                                .overlay(Capsule().stroke(Color.white, lineWidth: 2))
                        }
                    )
                
                // Legs
                HStack(spacing: 12) {
                    Capsule()
                        .fill(impactColor(legsImpact))
                        .opacity(legsImpact >= 1.5 ? pulseOpacity : 1.0)
                        .frame(width: 18, height: 100)
                        .overlay(Capsule().stroke(Color.white, lineWidth: 2))
                    Capsule()
                        .fill(impactColor(legsImpact))
                        .opacity(legsImpact >= 1.5 ? pulseOpacity : 1.0)
                        .frame(width: 18, height: 100)
                        .overlay(Capsule().stroke(Color.white, lineWidth: 2))
                }
            }
            .scaleEffect(1.1)
            .onAppear {
                withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) {
                    pulseOpacity = 1.0
                }
            }
            
            Spacer(minLength: 40)
            
            // Diagnosis
            VStack(alignment: .leading, spacing: 25) {
                Text("DIAGNOSIS")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                
                InjuryRow(label: "HEAD", status: injuryDescription(for: headImpact, area: "Head"), color: impactColor(headImpact))
                InjuryRow(label: "TORSO", status: injuryDescription(for: torsoImpact, area: "Torso"), color: impactColor(torsoImpact))
                InjuryRow(label: "ARMS", status: injuryDescription(for: armsImpact, area: "Arms"), color: impactColor(armsImpact))
                InjuryRow(label: "LEGS", status: injuryDescription(for: legsImpact, area: "Legs"), color: impactColor(legsImpact))
            }
            Spacer()
        }
        .padding(30)
    }
}

struct InjuryRow: View {
    var label: String
    var status: String
    var color: Color
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundColor(.white)
            Text(status)
                .font(.system(size: 18, weight: .black, design: .rounded))
                .foregroundColor(color)
        }
    }
}
