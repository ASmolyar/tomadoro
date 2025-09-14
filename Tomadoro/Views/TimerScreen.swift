import SwiftUI
import Observation
import os

struct TimerScreen: View {
    @Bindable var timerManager: TimerManager
    private let logger = Logger(subsystem: "com.aaronsmolyar.Tomadoro", category: "TimerScreen")
    
    init() {
        self.timerManager = TimerManager.shared
    }
    
    var body: some View {
        ZStack {
            // Always use dark mode gradient background
            backgroundGradient
                .ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Top section (fixed height)
                VStack {
                    // Today's completed sessions card
                    VStack(spacing: 4) {
                        Text(timerManager.todayCompletedSessionsWithProgress)
                            .font(.system(size: 28, weight: .bold, design: .rounded))
                            .foregroundColor(.green)
                            .id(timerManager.todayCompletedSessionsWithProgress) // Force refresh on change
                        
                        Text("Cycles Today")
                            .font(.caption)
                            .foregroundColor(.gray)
                    }
                    .padding(.vertical, 12)
                    .padding(.horizontal, 24)
                    .background(
                        RoundedRectangle(cornerRadius: 16)
                            .fill(Color(hex: "1C1C1E"))
                            .shadow(color: Color.black.opacity(0.15), radius: 10, x: 0, y: 5)
                    )
                }
                .frame(height: 80)
                .padding(.top, 20)
                
                // Middle section (tomato timer + status) with fixed spacing
                VStack(spacing: 20) {
                    Spacer()
                        .frame(height: 10) // Reduce this space to move the timer up
                    
                    // Main tomato timer with centered alerts
                    ZStack {
                        TomatoTimerView(
                            time: timerManager.formattedTime,
                            progress: timerManager.timerProgress,
                            timerState: timerManager.timerState,
                            graceProgress: timerManager.timerState == .motionPaused ? timerManager.graceProgress : nil,
                            graceTime: timerManager.timerState == .motionPaused ? timerManager.formattedGraceTime : nil,
                            isPhonePositionedCorrectly: timerManager.isPhonePositionedCorrectly,
                            shouldFlashWarning: timerManager.shouldFlashWarning
                        )
                        .frame(width: 360, height: 360)
                    }
                    
                    Spacer()
                        .frame(minHeight: 0) // Allow this spacer to compress more
                    
                    // Controls container (fixed height)
                    ZStack {
                        buttonForCurrentState()
                            .frame(height: 60)
                        
                        // Phone position alert - display over button when relevant
                        if timerManager.pauseOnMotion && !timerManager.isPhonePositionedCorrectly && (timerManager.timerState == .ready || timerManager.timerState == .completed) {
                            HStack {
                                Image(systemName: "iphone.gen3")
                                    .symbolRenderingMode(.palette)
                                    .foregroundStyle(.orange, .secondary)
                                    .font(.title2)
                                    .rotationEffect(Angle(degrees: 90))
                                
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Place Phone Flat")
                                        .font(.headline)
                                        .foregroundColor(.white)
                                    
                                    Text("Required to start focus")
                                        .font(.caption)
                                        .foregroundColor(.white.opacity(0.8))
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                            .background(
                                RoundedRectangle(cornerRadius: 15)
                                    .fill(
                                        LinearGradient(
                                            gradient: Gradient(colors: [
                                                Color.black.opacity(0.75),
                                                Color.black.opacity(0.85)
                                            ]),
                                            startPoint: .top,
                                            endPoint: .bottom
                                        )
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 15)
                                            .strokeBorder(
                                                LinearGradient(
                                                    gradient: Gradient(colors: [
                                                        Color.orange.opacity(0.7),
                                                        Color.orange.opacity(0.4)
                                                    ]),
                                                    startPoint: .top,
                                                    endPoint: .bottom
                                                ),
                                                lineWidth: 1.5
                                            )
                                    )
                                    .shadow(color: .black.opacity(0.3), radius: 10, x: 0, y: 5)
                            )
                            .transition(.opacity)
                            .zIndex(5)
                        }
                    }
                    .frame(height: 60)
                    .padding(.bottom, 20)
                }
                .padding(.horizontal)
            }
            .padding()
        }
        .onAppear {
            // Only log first appearance
            logger.info("TimerScreen appeared")
        }
        .onDisappear {
            // This is important to log - when the timer screen disappears during focus
            if timerManager.timerState == .focusRunning || timerManager.timerState == .motionPaused {
                logger.warning("⚠️ TimerScreen disappeared during active focus session")
                timerManager.endFocusEarly()
            }
        }
        .preferredColorScheme(.dark) // Always use dark mode appearance
    }
    
    // Always use dark mode gradient background
    private var backgroundGradient: some View {
        LinearGradient(
            gradient: Gradient(colors: [Color(hex: "8B0000"), Color(hex: "4B0000")]),
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
    
    @ViewBuilder
    private func buttonForCurrentState() -> some View {
        switch timerManager.timerState {
        case .ready:
            Button(action: {
                // Only log important user actions
                logger.info("Starting focus timer")
                timerManager.startFocusTimer()
            }) {
                HStack {
                    Image(systemName: "play.fill")
                    Text("Start Focus")
                }
                .font(.headline)
                .foregroundColor(.white)
                .padding(.vertical, 16)
                .padding(.horizontal, 36)
                .background(
                    LinearGradient(
                        gradient: Gradient(colors: [
                            (!timerManager.pauseOnMotion || timerManager.isPhonePositionedCorrectly) ? Color.red : Color.gray,
                            (!timerManager.pauseOnMotion || timerManager.isPhonePositionedCorrectly) ? Color.red.opacity(0.8) : Color.gray.opacity(0.8)
                        ]),
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .clipShape(Capsule())
                .shadow(color: (!timerManager.pauseOnMotion || timerManager.isPhonePositionedCorrectly) ? Color.red.opacity(0.3) : Color.gray.opacity(0.3), radius: 10, x: 0, y: 5)
            }
            .disabled(timerManager.pauseOnMotion && !timerManager.isPhonePositionedCorrectly)
            .opacity((!timerManager.pauseOnMotion || timerManager.isPhonePositionedCorrectly) ? 1.0 : 0.7)
            
        case .focusRunning:
            Button(action: {
                logger.info("Skip to break button tapped")
                timerManager.endFocusEarly()
            }) {
                HStack {
                    Image(systemName: "arrow.right.to.line")
                    Text("Skip to Break")
                }
                .font(.headline)
                .foregroundColor(.white)
                .padding(.vertical, 16)
                .padding(.horizontal, 36)
                .background(
                    LinearGradient(
                        gradient: Gradient(colors: [
                            Color.orange,
                            Color.orange.opacity(0.8)
                        ]),
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .clipShape(Capsule())
                .shadow(color: Color.orange.opacity(0.3), radius: 10, x: 0, y: 5)
            }
            
        case .breakRunning:
            Button(action: {
                timerManager.stopBreakEarly()
            }) {
                HStack {
                    Image(systemName: "stop.fill")
                    Text("End Break")
                }
                .font(.headline)
                .foregroundColor(.white)
                .padding(.vertical, 16)
                .padding(.horizontal, 36)
                .background(
                    LinearGradient(
                        gradient: Gradient(colors: [
                            Color.blue,
                            Color.blue.opacity(0.8)
                        ]),
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .clipShape(Capsule())
                .shadow(color: Color.blue.opacity(0.3), radius: 10, x: 0, y: 5)
            }
            
        case .completed:
            Button(action: {
                timerManager.startFocusTimer()
            }) {
                HStack {
                    Image(systemName: "play.fill")
                    Text("Start New Focus")
                }
                .font(.headline)
                .foregroundColor(.white)
                .padding(.vertical, 16)
                .padding(.horizontal, 36)
                .background(
                    LinearGradient(
                        gradient: Gradient(colors: [
                            (!timerManager.pauseOnMotion || timerManager.isPhonePositionedCorrectly) ? Color.green : Color.gray,
                            (!timerManager.pauseOnMotion || timerManager.isPhonePositionedCorrectly) ? Color.green.opacity(0.8) : Color.gray.opacity(0.8)
                        ]),
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .clipShape(Capsule())
                .shadow(color: (!timerManager.pauseOnMotion || timerManager.isPhonePositionedCorrectly) ? Color.green.opacity(0.3) : Color.gray.opacity(0.3), radius: 10, x: 0, y: 5)
            }
            .disabled(timerManager.pauseOnMotion && !timerManager.isPhonePositionedCorrectly)
            .opacity((!timerManager.pauseOnMotion || timerManager.isPhonePositionedCorrectly) ? 1.0 : 0.7)
            
        case .motionPaused:
            Button(action: {
                logger.info("End focus button tapped during motion pause")
                timerManager.endFocusEarly()
            }) {
                HStack {
                    Image(systemName: "xmark.circle.fill")
                    Text("End Focus")
                }
                .font(.headline)
                .foregroundColor(.white)
                .padding(.vertical, 16)
                .padding(.horizontal, 36)
                .background(
                    LinearGradient(
                        gradient: Gradient(colors: [
                            Color.red,
                            Color.red.opacity(0.8)
                        ]),
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .clipShape(Capsule())
                .shadow(color: Color.red.opacity(0.3), radius: 10, x: 0, y: 5)
            }
            
        case .paused:
            HStack(spacing: 20) {
                Button(action: {
                    timerManager.resumeTimer()
                }) {
                    HStack {
                        Image(systemName: "play.fill")
                        Text("Resume")
                    }
                    .font(.headline)
                    .foregroundColor(.white)
                    .padding(.vertical, 16)
                    .padding(.horizontal, 24)
                    .background(
                        LinearGradient(
                            gradient: Gradient(colors: [
                                (!timerManager.pauseOnMotion || timerManager.isPhonePositionedCorrectly) ? Color.green : Color.gray,
                                (!timerManager.pauseOnMotion || timerManager.isPhonePositionedCorrectly) ? Color.green.opacity(0.8) : Color.gray.opacity(0.8)
                            ]),
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .clipShape(Capsule())
                    .shadow(color: (!timerManager.pauseOnMotion || timerManager.isPhonePositionedCorrectly) ? Color.green.opacity(0.3) : Color.gray.opacity(0.3), radius: 10, x: 0, y: 5)
                }
                .disabled(timerManager.pauseOnMotion && !timerManager.isPhonePositionedCorrectly)
                .opacity((!timerManager.pauseOnMotion || timerManager.isPhonePositionedCorrectly) ? 1.0 : 0.7)
                
                Button(action: {
                    timerManager.endFocusEarly()
                }) {
                    HStack {
                        Image(systemName: "xmark.circle.fill")
                        Text("End")
                    }
                    .font(.headline)
                    .foregroundColor(.white)
                    .padding(.vertical, 16)
                    .padding(.horizontal, 24)
                    .background(
                        LinearGradient(
                            gradient: Gradient(colors: [
                                Color.red,
                                Color.red.opacity(0.8)
                            ]),
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .clipShape(Capsule())
                    .shadow(color: Color.red.opacity(0.3), radius: 10, x: 0, y: 5)
                }
            }
        }
    }
} 
 