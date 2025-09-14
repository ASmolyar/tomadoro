import Foundation
import SwiftUI
import CoreMotion
import UserNotifications
import UIKit
import Observation
import os

enum TimerState {
    case ready
    case focusRunning
    case motionPaused
    case breakRunning
    case completed
    case paused
}

@Observable
class TimerManager {
    // Singleton pattern
    static let shared = TimerManager()
    
    // Add logging - but more limited
    private let logger = Logger(subsystem: "com.aaronsmolyar.Tomadoro", category: "TimerManager")
    
    // Flag to prevent repeated motion setup
    private var isMotionSetupComplete = false
    
    // Track previous state to handle logging
    private var previousTimerState: TimerState = .ready
    
    // Published properties to update UI
    var timerState: TimerState = .ready {
        didSet {
            if oldValue != timerState {
                logTimerStateChange(from: oldValue, to: timerState)
            }
        }
    }
    
    var secondsRemaining: Int = 0
    var isRunning: Bool = false
    var isMotionDetected: Bool = false
    var graceSecondsRemaining: Int = 10
    var shouldFlashWarning: Bool = false // For UI to show flashing warning
    
    // Phone position check
    var isPhonePositionedCorrectly: Bool = false
    
    // Settings with UserDefaults persistence
    var focusDuration: Int = UserDefaults.standard.integer(forKey: "tomadoro.focusDuration") {
        didSet {
            if focusDuration != oldValue {
                UserDefaults.standard.set(focusDuration, forKey: "tomadoro.focusDuration")
                if timerState == .ready {
                    resetTimerToFocus()
                }
            }
        }
    }
    
    var breakDuration: Int = UserDefaults.standard.integer(forKey: "tomadoro.breakDuration") {
        didSet {
            if breakDuration != oldValue {
                UserDefaults.standard.set(breakDuration, forKey: "tomadoro.breakDuration")
            }
        }
    }
    
    var pauseOnMotion: Bool = UserDefaults.standard.bool(forKey: "tomadoro.pauseOnMotion") {
        didSet {
            if pauseOnMotion != oldValue {
                UserDefaults.standard.set(pauseOnMotion, forKey: "tomadoro.pauseOnMotion")
            }
        }
    }
    
    var enableNotifications: Bool = UserDefaults.standard.bool(forKey: "tomadoro.enableNotifications") {
        didSet {
            if enableNotifications != oldValue {
                UserDefaults.standard.set(enableNotifications, forKey: "tomadoro.enableNotifications")
            }
        }
    }
    
    // Statistics tracking
    var totalCompletedSessions: Int = UserDefaults.standard.integer(forKey: "tomadoro.totalCompletedSessions") {
        didSet {
            if totalCompletedSessions != oldValue {
                UserDefaults.standard.set(totalCompletedSessions, forKey: "tomadoro.totalCompletedSessions")
            }
        }
    }
    
    // Session tracking
    var sessions: [Session] = []
    var currentStreak: Int = 0
    private var currentSession = Session()
    private var sessionStartTime: Date?
    
    // Timer properties
    private var mainTimer: Timer?
    private var graceTimer: Timer?
    private let motionManager = CMMotionManager()
    
    // Haptic feedback for intensifying countdown
    private let lightImpact = UIImpactFeedbackGenerator(style: .light)
    private let mediumImpact = UIImpactFeedbackGenerator(style: .medium)
    private let heavyImpact = UIImpactFeedbackGenerator(style: .heavy)
    
    // MARK: - Background Task Management
    
    private init() {
        // Initialize settings from UserDefaults with defaults if not present
        initializeSettingsFromUserDefaults()
        
        loadSessions()
        setupMotionDetection()
        requestNotificationPermission()
        calculateStreak()
        resetTimerToFocus()
        
        // Prepare haptic feedback generators
        lightImpact.prepare()
        mediumImpact.prepare()
        heavyImpact.prepare()
        
        // Setup app state observation
        setupAppStateObservers()
    }
    
    private func initializeSettingsFromUserDefaults() {
        // Set defaults if not already set
        if UserDefaults.standard.object(forKey: "tomadoro.focusDuration") == nil {
            UserDefaults.standard.set(25, forKey: "tomadoro.focusDuration")
            focusDuration = 25
        } else {
            focusDuration = UserDefaults.standard.integer(forKey: "tomadoro.focusDuration")
        }
        
        if UserDefaults.standard.object(forKey: "tomadoro.breakDuration") == nil {
            UserDefaults.standard.set(5, forKey: "tomadoro.breakDuration")
            breakDuration = 5
        } else {
            breakDuration = UserDefaults.standard.integer(forKey: "tomadoro.breakDuration")
        }
        
        if UserDefaults.standard.object(forKey: "tomadoro.pauseOnMotion") == nil {
            UserDefaults.standard.set(true, forKey: "tomadoro.pauseOnMotion")
            pauseOnMotion = true
        } else {
            pauseOnMotion = UserDefaults.standard.bool(forKey: "tomadoro.pauseOnMotion")
        }
        
        if UserDefaults.standard.object(forKey: "tomadoro.enableNotifications") == nil {
            UserDefaults.standard.set(true, forKey: "tomadoro.enableNotifications")
            enableNotifications = true
        } else {
            enableNotifications = UserDefaults.standard.bool(forKey: "tomadoro.enableNotifications")
        }
        
        // Initialize stats
        if UserDefaults.standard.object(forKey: "tomadoro.totalCompletedSessions") == nil {
            UserDefaults.standard.set(0, forKey: "tomadoro.totalCompletedSessions")
            totalCompletedSessions = 0
        } else {
            totalCompletedSessions = UserDefaults.standard.integer(forKey: "tomadoro.totalCompletedSessions")
        }
    }
    
    // MARK: - App State Handling
    
    private func setupAppStateObservers() {
        // Add observers for app state changes
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(appWillResignActive),
            name: UIApplication.willResignActiveNotification,
            object: nil
        )
        
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(appDidEnterBackground),
            name: UIApplication.didEnterBackgroundNotification, 
            object: nil
        )
        
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(appWillEnterForeground),
            name: UIApplication.willEnterForegroundNotification,
            object: nil
        )
        
        // Add termination observer
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(appWillTerminate),
            name: UIApplication.willTerminateNotification,
            object: nil
        )
    }
    
    @objc private func appWillResignActive() {
        // If focus session is active when app goes to background, save progress
        if timerState == .focusRunning || timerState == .paused || timerState == .motionPaused {
            savePartialSession()
        }
    }
    
    @objc private func appDidEnterBackground() {
        // Simple log without string interpolation
        logger.info("App entered background")
        
        // If in break mode, start background task and keep timer running
        if timerState == .breakRunning {
            startBackgroundTask()
        } else if timerState == .focusRunning || timerState == .motionPaused {
            // For focus or motion pause countdown, end the session and start a break when app closes
            // Calculate time but no need to store the value
            _ = Int(Date().timeIntervalSince(sessionStartTime ?? Date()) / 60)
            
            // Save the partial session
            savePartialSession()
            
            // Send a special notification about closing during focus
            sendNotification(
                title: "Focus Ended Early!",
                body: "Please keep the app open during focus sessions. Your break has now started."
            )
            
            // End focus and start break
            mainTimer?.invalidate()
            mainTimer = nil
            graceTimer?.invalidate()
            graceTimer = nil
            
            // Start break timer
            startBreakTimer()
            
            logger.info("Focus ended due to background, started break")
        }
    }
    
    @objc private func appWillEnterForeground() {
        // End background task if it's running
        endBackgroundTaskIfNeeded()
        
        // If break timer is still running, update the UI
        if timerState == .breakRunning {
            // Update the UI with current time
        }
    }
    
    @objc private func appWillTerminate() {
        // Same handling as background but ensure we save everything
        if timerState == .focusRunning || timerState == .motionPaused || timerState == .paused {
            savePartialSession()
            
            // Try to send a notification before app fully terminates
            sendNotification(
                title: "Focus Ended Early!",
                body: "Your focus session was interrupted because the app was closed. Remember to keep the app open during focus sessions."
            )
        }
    }
    
    // Background task identifier
    private var backgroundTask: UIBackgroundTaskIdentifier = .invalid
    
    private func startBackgroundTask() {
        // End any existing background task first
        endBackgroundTaskIfNeeded()
        
        // Request new background task
        backgroundTask = UIApplication.shared.beginBackgroundTask { [weak self] in
            self?.endBackgroundTaskIfNeeded()
        }
    }
    
    private func endBackgroundTaskIfNeeded() {
        if backgroundTask != .invalid {
            UIApplication.shared.endBackgroundTask(backgroundTask)
            backgroundTask = .invalid
        }
    }
    
    deinit {
        // Ensure we reset screen sleeping behavior when TimerManager is deallocated
        UIApplication.shared.isIdleTimerDisabled = false
        NotificationCenter.default.removeObserver(self)
    }
    
    // MARK: - Timer States
    
    func startFocusTimer() {
        // Only check position if motion detection is enabled
        if pauseOnMotion {
            // Only allow starting if the phone is positioned correctly
            guard isPhonePositionedCorrectly else {
                // Provide haptic feedback to indicate failure
                heavyImpact.impactOccurred()
                logger.warning("Cannot start focus - phone not positioned correctly")
                return
            }
        }
        
        // Log without string interpolation
        logger.info("Starting focus timer")
        
        timerState = .focusRunning
        isRunning = true
        sessionStartTime = Date()
        currentSession = Session(date: Date(), isFullSession: false) // Initialize new session
        
        // Prevent screen from sleeping during timer
        UIApplication.shared.isIdleTimerDisabled = true
        
        mainTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            
            if self.secondsRemaining > 0 {
                self.secondsRemaining -= 1
            } else {
                self.completeFocusTimer()
            }
        }
        
        // Make timer continue to fire when scrolling
        RunLoop.current.add(mainTimer!, forMode: .common)
    }
    
    func startBreakTimer() {
        timerState = .breakRunning
        isRunning = true
        secondsRemaining = breakDuration * 60
        
        // Send notification that break has started
        sendNotification(title: "Break Started", body: "Time to relax for \(breakDuration) minutes.")
        
        // Prevent screen from sleeping during timer
        UIApplication.shared.isIdleTimerDisabled = true
        
        // Invalidate any existing timer to be safe
        if let existingTimer = mainTimer {
            existingTimer.invalidate()
        }
        
        mainTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            
            if self.secondsRemaining > 0 {
                self.secondsRemaining -= 1
            } else {
                self.completeBreakTimer()
            }
        }
        
        // Make timer continue to fire when scrolling
        RunLoop.current.add(mainTimer!, forMode: .common)
        
        // Request background execution time
        startBackgroundTask()
    }
    
    func pauseTimer() {
        // Save session progress before pausing
        if timerState == .focusRunning {
            savePartialSession()
        }
        
        // Safely invalidate the timer
        if let timer = mainTimer {
            timer.invalidate()
        }
        mainTimer = nil
        
        // Update state last to avoid race conditions
        isRunning = false
        timerState = .paused
    }
    
    func pauseTimerDueToMotion() {
        logger.info("Pausing due to motion")
        
        mainTimer?.invalidate()
        mainTimer = nil
        isRunning = false
        timerState = .motionPaused
        graceSecondsRemaining = 10
        shouldFlashWarning = false
        
        // Start the grace period timer with intensifying feedback
        graceTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            
            if self.graceSecondsRemaining > 0 {
                self.graceSecondsRemaining -= 1
                
                // Enable flashing for the last 5 seconds
                if self.graceSecondsRemaining <= 5 {
                    self.shouldFlashWarning = true
                    
                    // Toggle the flash state every 0.5 seconds for a more noticeable effect
                    // We'll use a repeating timer for a true flashing effect
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        if self.timerState == .motionPaused && self.graceSecondsRemaining <= 5 {
                            self.shouldFlashWarning.toggle()
                            
                            // Toggle back after a short delay for flashing effect
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                if self.timerState == .motionPaused && self.graceSecondsRemaining <= 5 {
                                    self.shouldFlashWarning.toggle()
                                }
                            }
                        }
                    }
                }
                
                // Provide increasingly intense feedback as time runs out
                switch self.graceSecondsRemaining {
                case 7...10:
                    // Subtle feedback
                    if self.graceSecondsRemaining % 2 == 0 {
                        self.lightImpact.impactOccurred(intensity: 0.3)
                    }
                case 4...6:
                    // Medium feedback
                    self.mediumImpact.impactOccurred(intensity: 0.5)
                case 3:
                    // Start of extreme feedback
                    self.heavyImpact.impactOccurred(intensity: 0.8)
                    // Double tap with slight delay
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                        self.heavyImpact.impactOccurred(intensity: 0.9)
                    }
                case 2:
                    // Stronger warning - triple tap
                    self.heavyImpact.impactOccurred(intensity: 1.0)
                    // Double tap pattern with slight delay
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                        self.heavyImpact.impactOccurred(intensity: 1.0)
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                            self.heavyImpact.impactOccurred(intensity: 1.0)
                        }
                    }
                case 1:
                    // Very urgent warning - quadruple tap
                    self.heavyImpact.impactOccurred(intensity: 1.0)
                    // Rapid succession of 3 more taps
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        self.heavyImpact.impactOccurred(intensity: 1.0)
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                            self.heavyImpact.impactOccurred(intensity: 1.0)
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                                self.heavyImpact.impactOccurred(intensity: 1.0)
                            }
                        }
                    }
                case 0:
                    // Final warning - maximum intensity
                    // Continuous rapid vibration pattern
                    for i in 0..<6 {
                        DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.08) {
                            self.heavyImpact.impactOccurred(intensity: 1.0)
                        }
                    }
                default:
                    break
                }
            } else {
                // Reset the flash warning when the timer expires
                self.shouldFlashWarning = false
                
                // If grace period expires, end focus and start break
                self.endFocusEarly()
            }
        }
        
        // Make grace timer continue to fire when scrolling
        RunLoop.current.add(graceTimer!, forMode: .common)
        
        logger.info("Motion pause countdown started")
    }
    
    func resumeTimer() {
        if pauseOnMotion && !isPhonePositionedCorrectly {
            heavyImpact.impactOccurred()
            return
        }
        
        if timerState == .paused {
            // Update state first to avoid race conditions
            isRunning = true
            timerState = .focusRunning
            
            // If resuming focus, make sure we update the start time for accurate tracking
            if sessionStartTime == nil {
                sessionStartTime = Date().addingTimeInterval(-Double(focusDuration * 60 - secondsRemaining))
            }
            
            // Create new timer
            mainTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
                guard let self = self else { return }
                
                if self.secondsRemaining > 0 {
                    self.secondsRemaining -= 1
                } else {
                    if self.timerState == .focusRunning {
                        self.completeFocusTimer()
                    } else if self.timerState == .breakRunning {
                        self.completeBreakTimer()
                    }
                }
            }
            
            // Make timer continue to fire when scrolling
            RunLoop.current.add(mainTimer!, forMode: .common)
        }
    }
    
    func resetTimer() {
        // Reset motion detection state
        isMotionDetected = false
        
        // Save partial session if we're in focus mode before resetting
        if timerState == .focusRunning || timerState == .paused || timerState == .motionPaused {
            savePartialSession()
        }
        
        mainTimer?.invalidate()
        mainTimer = nil
        graceTimer?.invalidate()
        graceTimer = nil
        isRunning = false
        timerState = .ready
        resetTimerToFocus()
        
        // Allow screen to sleep again when timer is reset
        UIApplication.shared.isIdleTimerDisabled = false
    }
    
    func endFocusEarly() {
        logger.info("Ending focus timer early")
        
        // Reset motion detection state
        isMotionDetected = false
        
        // Save partial session
        savePartialSession()
        
        // Clean up timers
        mainTimer?.invalidate()
        mainTimer = nil
        graceTimer?.invalidate()
        graceTimer = nil
        
        // Start break timer
        startBreakTimer()
    }
    
    private func completeFocusTimer() {
        logger.info("Completing focus timer")
        
        if let timer = mainTimer {
            timer.invalidate()
        }
        mainTimer = nil
        
        // Reset motion detection state
        isMotionDetected = false
        
        // Save completed session
        currentSession.focusMinutes = focusDuration
        currentSession.isFullSession = true
        saveCurrentSession()
        
        // Increment total completed sessions counter
        totalCompletedSessions += 1
        
        // Send notification if app is in background
        if UIApplication.shared.applicationState != .active {
            sendNotification(title: "Focus Complete!", body: "Great job! Time for a \(breakDuration) minute break.")
        }
        
        // Start break timer
        startBreakTimer()
        
        logger.info("Focus timer completed successfully, starting break")
    }
    
    private func completeBreakTimer() {
        if let timer = mainTimer {
            timer.invalidate()
        }
        mainTimer = nil
        
        // Reset motion detection state
        isMotionDetected = false
        
        isRunning = false
        timerState = .completed
        
        // End background task if running
        endBackgroundTaskIfNeeded()
        
        // Send notification if app is in background
        if UIApplication.shared.applicationState != .active {
            sendNotification(title: "Break Complete!", body: "Ready for another focus session?")
        }
        
        // Reset timer for next focus session
        resetTimerToFocus()
        
        // Allow screen to sleep again when break timer completes
        UIApplication.shared.isIdleTimerDisabled = false
    }
    
    private func resetTimerToFocus() {
        // Reset motion detection state
        isMotionDetected = false
        
        secondsRemaining = focusDuration * 60
        isRunning = false
        timerState = .ready
    }
    
    // MARK: - Motion Detection
    
    private func setupMotionDetection() {
        // Prevent repeated setup
        guard !isMotionSetupComplete else { 
            return 
        }
        
        guard motionManager.isDeviceMotionAvailable else { 
            isMotionSetupComplete = true  // Mark as complete even if not available
            return 
        }
        
        logger.info("Initial motion detection setup")
        
        motionManager.deviceMotionUpdateInterval = 0.5
        motionManager.startDeviceMotionUpdates(to: .main) { [weak self] (motion, error) in
            guard let self = self, let motion = motion else { 
                return 
            }
            
            // Check if phone is flat on surface
            let previousPositionedCorrectly = self.isPhonePositionedCorrectly
            self.isPhonePositionedCorrectly = self.detectPhoneFacingUp(motion)
            
            // Only log significant position changes
            if previousPositionedCorrectly != self.isPhonePositionedCorrectly && 
               (self.timerState == .ready || self.timerState == .completed) {
                if self.isPhonePositionedCorrectly {
                    self.logger.info("Phone now correctly positioned")
                } else {
                    self.logger.info("Phone no longer correctly positioned")
                }
            }
            
            // Reset motion detection state when in ready state
            if self.timerState == .ready || self.timerState == .completed {
                self.isMotionDetected = false
            }
            // Only handle motion during focus time
            else if self.timerState == .focusRunning && self.pauseOnMotion {
                let isMoving = self.detectSignificantMotion(motion)
                
                if isMoving && !self.isMotionDetected {
                    self.isMotionDetected = true
                    self.pauseTimerDueToMotion()
                }
            } else if self.timerState == .motionPaused && self.pauseOnMotion {
                let isStillAndFacingUp = self.detectStillAndFacingUp(motion)
                
                if isStillAndFacingUp && self.isMotionDetected {
                    self.isMotionDetected = false
                    self.resumeFromMotionPause()
                }
            }
        }
        
        // Mark setup as complete
        isMotionSetupComplete = true
    }
    
    private func detectPhoneFacingUp(_ motion: CMDeviceMotion) -> Bool {
        // Check if device is face up and flat on a surface
        let attitude = motion.attitude
        
        // Only check orientation - pitch and roll xshould be close to 0 (flat)
        // More permissive threshold to make it easier to satisfy
        let isFlat = abs(attitude.pitch) < 0.25 && abs(attitude.roll) < 0.25
        
        // Check if there's minimal movement (only vertical)
        let userAcceleration = motion.userAcceleration
        
        // Only consider z-axis (vertical) acceleration, ignore x and y
        let verticalMovement = abs(userAcceleration.z)
        
        // Less sensitive threshold
        let isStill = verticalMovement < 0.05
        
        // If there's a change, log detailed motion data to help diagnose issues
        let result = isFlat && isStill
        
        // Don't log in regular intervals to avoid console spam
        // Only log when result changes
        return result
    }
    
    private func detectSignificantMotion(_ motion: CMDeviceMotion) -> Bool {
        // Detect significant motion based on vertical acceleration and orientation change only
        let userAcceleration = motion.userAcceleration
        let attitude = motion.attitude
        
        // Only consider z-axis acceleration (vertical movement)
        let verticalAcceleration = abs(userAcceleration.z)
        
        // Consider orientation change from flat position
        let orientationDeviation = abs(attitude.pitch) + abs(attitude.roll)
        
        // Reduced sensitivity thresholds
        let result = verticalAcceleration > 0.2 || orientationDeviation > 0.5
        
        // Don't log too often to prevent console spam
        return result
    }
    
    private func detectStillAndFacingUp(_ motion: CMDeviceMotion) -> Bool {
        // Check if device is still
        let userAcceleration = motion.userAcceleration
        
        // Only consider z-axis acceleration (vertical movement)
        let verticalMovement = abs(userAcceleration.z)
        
        // Less sensitive threshold
        let isStill = verticalMovement < 0.05
        
        // Check if device is facing up
        let attitude = motion.attitude
        let isFacingUp = abs(attitude.pitch) < 0.25 && abs(attitude.roll) < 0.25
        
        // Log only when state is about to change
        let result = isStill && isFacingUp
        
        return result
    }
    
    // MARK: - Session Management
    
    private func savePartialSession() {
        // Only save if we have spent some time focusing
        if let startTime = sessionStartTime, timerState == .focusRunning || timerState == .paused || timerState == .motionPaused {
            let elapsedSeconds = Date().timeIntervalSince(startTime)
            // Round down to the nearest minute instead of using max (which rounded up)
            let focusMinutes = Int(elapsedSeconds / 60) // Floor division rounds down naturally
            
            // Only save sessions with actual focus time
            if focusMinutes > 0 {
                currentSession.date = Date()
                currentSession.focusMinutes = focusMinutes
                currentSession.isFullSession = false
                sessions.append(currentSession)
                saveSessions()
                calculateStreak()
                
                // Reset for next session
                currentSession = Session()
                sessionStartTime = nil
            }
        }
    }
    
    private func saveCurrentSession() {
        // Calculate actual focus time
        if let startTime = sessionStartTime {
            // Floor division (rounds down naturally)
            let focusTime = Int(Date().timeIntervalSince(startTime) / 60)
            currentSession.focusMinutes = min(focusTime, focusDuration)
        }
        
        // Only save sessions with actual focus time
        if currentSession.focusMinutes > 0 {
            currentSession.date = Date()
            sessions.append(currentSession)
            saveSessions()
            calculateStreak()
        }
        
        // Reset for next session
        currentSession = Session()
        sessionStartTime = nil
    }
    
    private func loadSessions() {
        guard let data = UserDefaults.standard.data(forKey: "tomadoro.sessions") else { return }
        
        do {
            sessions = try JSONDecoder().decode([Session].self, from: data)
        } catch {
            print("Failed to load sessions: \(error)")
        }
    }
    
    private func saveSessions() {
        do {
            let data = try JSONEncoder().encode(sessions)
            UserDefaults.standard.set(data, forKey: "tomadoro.sessions")
        } catch {
            print("Failed to save sessions: \(error)")
        }
    }
    
    private func calculateStreak() {
        // Filter sessions with full focus (completed the entire time)
        let fullFocusSessions = sessions.filter { $0.isFullSession }
        
        // Group by day
        let calendar = Calendar.current
        var dayDict: [String: Bool] = [:]
        
        for session in fullFocusSessions {
            let dateString = session.date.dayIdentifier
            dayDict[dateString] = true
        }
        
        // Check consecutive days back from today
        var currentDate = Date()
        var streak = 0
        
        while true {
            let dateString = currentDate.dayIdentifier
            
            if dayDict[dateString] == true {
                streak += 1
                currentDate = calendar.date(byAdding: .day, value: -1, to: currentDate) ?? currentDate
            } else {
                break
            }
        }
        
        currentStreak = streak
    }
    
    // MARK: - Notifications
    
    private func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            DispatchQueue.main.async {
                self.enableNotifications = granted
            }
        }
    }
    
    private func sendNotification(title: String, body: String) {
        guard enableNotifications else { return }
        
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }
    
    // MARK: - Utility
    
    var formattedTime: String {
        let minutes = secondsRemaining / 60
        let seconds = secondsRemaining % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }
    
    var formattedGraceTime: String {
        return "\(graceSecondsRemaining)"
    }
    
    var timerProgress: CGFloat {
        let totalSeconds = timerState == .focusRunning || timerState == .motionPaused ? 
            focusDuration * 60 : breakDuration * 60
        return max(0, min(1, 1 - CGFloat(secondsRemaining) / CGFloat(totalSeconds)))
    }
    
    var graceProgress: CGFloat {
        return CGFloat(10 - graceSecondsRemaining) / 10.0
    }
    
    func resetAllData() {
        sessions = []
        currentSession = Session()
        sessionStartTime = nil
        currentStreak = 0
        totalCompletedSessions = 0
        saveSessions()
        
        // Keep the user preferences when resetting data
    }
    
    // MARK: - Calculations for Today's Progress
    
    // Calculate today's completed sessions
    var todayCompletedSessions: Int {
        let today = Date().dayIdentifier
        return sessions.filter { $0.date.dayIdentifier == today && $0.isFullSession }.count
    }
    
    // Calculate today's completed sessions with decimal for in-progress session
    var todayCompletedSessionsWithProgress: String {
        let completedCount = todayCompletedSessions
        
        // Only add decimal during focus time
        if timerState == .focusRunning || timerState == .motionPaused {
            let totalSeconds = focusDuration * 60
            let progress = 1.0 - (Double(secondsRemaining) / Double(totalSeconds))
            
            // Format with 3 decimal places
            return String(format: "%.3f", Double(completedCount) + progress)
        }
        
        return "\(completedCount)"
    }
    
    func resumeFromMotionPause() {
        logger.info("Resuming from motion pause")
        
        // Reset flash warning state
        shouldFlashWarning = false
        
        graceTimer?.invalidate()
        graceTimer = nil
        timerState = .focusRunning
        isRunning = true
        
        mainTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            
            if self.secondsRemaining > 0 {
                self.secondsRemaining -= 1
            } else {
                if self.timerState == .focusRunning {
                    self.completeFocusTimer()
                } else if self.timerState == .breakRunning {
                    self.completeBreakTimer()
                }
            }
        }
        
        // Make timer continue to fire when scrolling
        RunLoop.current.add(mainTimer!, forMode: .common)
        
        logger.info("Successfully resumed from motion pause")
    }
    
    func stopBreakEarly() {
        mainTimer?.invalidate()
        mainTimer = nil
        isRunning = false
        timerState = .ready
        resetTimerToFocus()
        
        // Allow screen to sleep again when break timer is stopped early
        UIApplication.shared.isIdleTimerDisabled = false
    }
    
    // MARK: - Logging Helpers
    
    private func logTimerStateChange(from oldState: TimerState, to newState: TimerState) {
        // Safely log state changes without string interpolation
        let oldStateString: String
        switch oldState {
        case .ready: oldStateString = "ready"
        case .focusRunning: oldStateString = "focusRunning"
        case .motionPaused: oldStateString = "motionPaused"
        case .breakRunning: oldStateString = "breakRunning"
        case .completed: oldStateString = "completed"
        case .paused: oldStateString = "paused"
        }
        
        let newStateString: String
        switch newState {
        case .ready: newStateString = "ready"
        case .focusRunning: newStateString = "focusRunning"
        case .motionPaused: newStateString = "motionPaused"
        case .breakRunning: newStateString = "breakRunning"
        case .completed: newStateString = "completed"
        case .paused: newStateString = "paused"
        }
        
        logger.info("Timer state changed: \(oldStateString) -> \(newStateString)")
    }
} 
 
