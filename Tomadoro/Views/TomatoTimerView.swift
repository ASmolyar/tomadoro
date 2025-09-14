import SwiftUI

struct TomatoTimerView: View {
    let time: String
    let progress: CGFloat
    let timerState: TimerState
    let graceProgress: CGFloat?
    let graceTime: String?
    let isPhonePositionedCorrectly: Bool
    let shouldFlashWarning: Bool
    
    // Constants for positioning
    private let tomatoSize: CGFloat = 300
    private let rotationCenterY: CGFloat = -80 // Offset from center where leaves attach
    private let circleSize: CGFloat = 220 // Size of the circular timer
    
    @State private var flashOpacity: Double = 0.7
    
    var body: some View {
        ZStack {
            // Tomato background image
            Image("TomatoBackground")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: tomatoSize, height: tomatoSize)
                .colorMultiply(Color(white: 0.95)).offset(x: 5, y: 20)
                .zIndex(1)
                .offset(x: -3)
            
            // Circular timer behind leaves but in front of tomato
            Circle()
                .trim(from: progress, to: 1) // Deplete clockwise
                .stroke(Color.white.opacity(0.7), lineWidth: 6)
                .frame(width: circleSize, height: circleSize)
                .rotationEffect(.degrees(-90)) // Start from top
                .zIndex(2)
                .offset(y: 20)
                .animation(.easeInOut(duration: 0.5), value: progress)
            
            // Container for leaves and stem - positioned to match tomato bottom
            ZStack {
                // Fixed stem in the center
                if UIImage(named: "Stub") != nil {
                    Image("Stub")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(height: 170)
                        .shadow(color: .black.opacity(0.3), radius: 2)
                        .zIndex(1)
                        .offset(y: 99)
                }
                
                StemView()
                    .shadow(color: .black.opacity(0.3), radius: 2)
                    .zIndex(1)
                    //.offset(x: 5, y: -86)
                
                // Dynamic leaf that rotates based on timer progress
                LeafView(rotation: (360 * progress), isFixed: false)
                    .shadow(color: .black.opacity(0.4), radius: 4)
                    .animation(.easeInOut(duration: 0.5), value: progress)
                    .zIndex(3)
                   
                    
                
                if UIImage(named: "Nub") != nil {
                    Image("Nub")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(height: 40)
                        .shadow(color: .black.opacity(0.3), radius: 2)
                        .zIndex(3)
                        .offset(y: 92)
                }
                
            }
            .offset(y: rotationCenterY) // Position at tomato's bottom edge
            .zIndex(3)
            
            // Grace period timer overlay (if paused)
            if timerState == .motionPaused, let graceProgress = graceProgress, let graceTime = graceTime {
                VStack {
                    Text("Motion Detected!")
                        .font(.headline)
                        .foregroundColor(.white)
                    
                    Text("Timer will end in: \(graceTime)s")
                        .font(.title2)
                        .foregroundColor(.white)
                    
                    Text("Place phone down to continue")
                        .font(.subheadline)
                        .foregroundColor(.white)
                        .padding(.top, 4)
                    
                    ProgressView(value: graceProgress)
                        .progressViewStyle(LinearProgressViewStyle(tint: shouldFlashWarning ? .red : .white))
                        .frame(width: 150)
                }
                .padding()
                .background(
                    RoundedRectangle(cornerRadius: 15)
                        .fill(shouldFlashWarning 
                              ? Color.red.opacity(flashOpacity)
                              : Color.black.opacity(0.7))
                        .shadow(color: .black.opacity(0.3), radius: 10, x: 0, y: 5)
                )
                .onAppear {
                    withAnimation(Animation.easeInOut(duration: 0.35).repeatForever(autoreverses: true)) {
                        flashOpacity = shouldFlashWarning ? 0.95 : 0.7
                    }
                }
                .zIndex(5) // Keep alert on top of everything
            }
            
            // Timer status text (Focus/Break)
            VStack(spacing: 5) {
                if timerState == .focusRunning {
                    Text("Focus")
                        .font(.system(size: 20, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.9))
                        .shadow(color: .black.opacity(0.2), radius: 1, x: 0, y: 1)
                } else if timerState == .breakRunning {
                    Text("Break")
                        .font(.system(size: 20, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.9))
                        .shadow(color: .black.opacity(0.2), radius: 1, x: 0, y: 1)
                } else {
                    Text("")
                }
            }
            .zIndex(4)
            .offset(y: -60) // Position above center
            
            // Time counter moved to bottom
            Text(time)
                .font(.system(size: 48, weight: .bold, design: .rounded))
                .foregroundColor(.white)
                .shadow(color: .black.opacity(0.3), radius: 3, x: 0, y: 2)
                .zIndex(4)
                .offset(y: 200) // Move further down from previous position of y: 120
        }
    }
}

// A view for the stationary stem
struct StemView: View {
    // Stem dimensions
    private let stemHeight: CGFloat = 200
    private let stemWidth: CGFloat = 50
    
    var body: some View {
        ZStack {
            // If stem image is provided:
            if UIImage(named: "TimerLeaf") != nil {
                Image("TimerLeaf")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(height: stemHeight)
            } else {
                // Fallback if stem image is not yet added
                Rectangle()
                    .fill(
                        LinearGradient(
                            gradient: Gradient(colors: [
                                Color(hex: "228B22"),
                                Color(hex: "006400")
                            ]),
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: stemWidth, height: stemHeight)
            }
        }
    }
}

// A view for rendering a single leaf
struct LeafView: View {
    let rotation: CGFloat
    let isFixed: Bool
    
    // Leaf dimensions
    private let leafHeight: CGFloat = 150
    
    var body: some View {
        ZStack {
            // If leaf image is provided:
            if UIImage(named: "TimerLeaf") != nil {
                Image("TimerLeaf")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(height: leafHeight)
                    
                    .rotationEffect(.degrees(rotation), anchor: .bottom)
                    .offset(y:20)
                    
            } else {
                // Fallback if leaf image is not yet added
                Path { path in
                    // Draw leaf from bottom center up
                    path.move(to: CGPoint(x: 0, y: 0))
                    path.addLine(to: CGPoint(x: 0, y: -leafHeight))
                    path.addQuadCurve(
                        to: CGPoint(x: 25, y: -leafHeight + 30),
                        control: CGPoint(x: 10, y: -leafHeight + 15)
                    )
                    path.addQuadCurve(
                        to: CGPoint(x: 0, y: 0),
                        control: CGPoint(x: 35, y: -leafHeight/2)
                    )
                }
                .fill(
                    LinearGradient(
                        gradient: Gradient(colors: [
                            Color(hex: isFixed ? "2E8B57" : "32CD32"), // Different green shades
                            Color(hex: isFixed ? "006400" : "228B22")
                        ]),
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay(
                    // Leaf outline
                    Path { path in
                        path.move(to: CGPoint(x: 0, y: 0))
                        path.addLine(to: CGPoint(x: 0, y: -leafHeight))
                        path.addQuadCurve(
                            to: CGPoint(x: 25, y: -leafHeight + 30),
                            control: CGPoint(x: 10, y: -leafHeight + 15)
                        )
                        path.addQuadCurve(
                            to: CGPoint(x: 0, y: 0),
                            control: CGPoint(x: 35, y: -leafHeight/2)
                        )
                    }
                    .stroke(Color.black.opacity(0.5), lineWidth: 1.5)
                )
                .overlay(
                    // Leaf vein
                    Path { path in
                        path.move(to: CGPoint(x: 0, y: 0))
                        path.addLine(to: CGPoint(x: 0, y: -leafHeight))
                    }
                    .stroke(Color.white.opacity(0.3), lineWidth: 1)
                )
                .frame(width: 40, height: leafHeight)
                .rotationEffect(.degrees(rotation), anchor: .bottom)
            }
        }
    }
}

// Helper extension for hex colors
extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (1, 1, 1, 0)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}

// Preview for testing
struct TomatoTimerView_Previews: PreviewProvider {
    static var previews: some View {
        ZStack {
            Color.gray.opacity(0.2).ignoresSafeArea()
            
            TomatoTimerView(
                time: "20:00",
                progress: 0.1,
                timerState: .focusRunning,
                graceProgress: nil,
                graceTime: nil,
                isPhonePositionedCorrectly: true,
                shouldFlashWarning: false
            )
            .frame(width: 360, height: 360)
        }
    }
} 
 