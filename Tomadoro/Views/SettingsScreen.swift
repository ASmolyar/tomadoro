import SwiftUI

struct SettingsScreen: View {
    @Binding var focusDuration: Int
    @Binding var breakDuration: Int
    @Binding var pauseOnMotion: Bool
    @Binding var enableNotifications: Bool
    let onReset: () -> Void
    
    @State private var showingConfirmation = false
    @State private var resetConfirmationActive = false
    @State private var resetConfirmationTimer: Timer?
    
    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Timer Duration")) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Focus: \(focusDuration) minutes")
                            Spacer()
                            Text("\(focusDuration):00")
                                .font(.system(.body, design: .monospaced))
                                .foregroundColor(.secondary)
                        }
                        
                        Slider(value: Binding<Double>(
                            get: { Double(focusDuration) },
                            set: { focusDuration = Int($0) }
                        ), in: 5...60, step: 5)
                    }
                    
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Break: \(breakDuration) minutes")
                            Spacer()
                            Text("\(breakDuration):00")
                                .font(.system(.body, design: .monospaced))
                                .foregroundColor(.secondary)
                        }
                        
                        Slider(value: Binding<Double>(
                            get: { Double(breakDuration) },
                            set: { breakDuration = Int($0) }
                        ), in: 1...20, step: 1)
                    }
                }
                
                Section(header: Text("Motion Detection")) {
                    Toggle("Detect motion", isOn: $pauseOnMotion)
                    
                    if pauseOnMotion {
                        Text("Enabled: Your phone must be flat and still during focus sessions")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    } else {
                        Text("Disabled: Focus sessions can be started in any phone position")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                
                Section(header: Text("Notifications")) {
                    Toggle("Enable notifications", isOn: $enableNotifications)
                    
                    if enableNotifications {
                        Text("Enabled: Receive notifications when timers complete or a session is interrupted")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    } else {
                        Text("Disabled: We won't send you any notifications about your focus sessions")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                
                Section(header: Text("Data Management")) {
                    Button(action: {
                        if resetConfirmationActive {
                            // Second click - show the alert
                            showingConfirmation = true
                            cancelResetConfirmation()
                        } else {
                            // First click - activate confirmation state
                            resetConfirmationActive = true
                            // Set a timer to cancel confirmation state after 5 seconds
                            resetConfirmationTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: false) { _ in
                                cancelResetConfirmation()
                            }
                        }
                    }) {
                        HStack {
                            Image(systemName: resetConfirmationActive ? "trash.fill" : "trash")
                                .foregroundColor(resetConfirmationActive ? .red : .red.opacity(0.8))
                            Text(resetConfirmationActive ? "Reset All Data!!??" : "Reset All Data?")
                                .foregroundColor(resetConfirmationActive ? .red : .red.opacity(0.8))
                                .fontWeight(resetConfirmationActive ? .bold : .regular)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .alert("Reset Data?", isPresented: $showingConfirmation) {
                        Button("Cancel", role: .cancel) { }
                        Button("Reset", role: .destructive) {
                            onReset()
                        }
                    } message: {
                        Text("This will delete all your session history and reset your streak. This action cannot be undone.")
                    }
                }
                
                Section(header: Text("About")) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Tomadoro")
                            .font(.headline)
                        
                        Text("A focus timer app that helps you stay productive using the Pomodoro technique.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        
                        Text("Version 1.0")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .padding(.top, 5)
                    }
                    .padding(.vertical, 5)
                }
            }
            .navigationTitle("Settings")
            .onChange(of: showingConfirmation) { _, newValue in
                if !newValue {
                    // Reset confirmation state when alert is dismissed
                    cancelResetConfirmation()
                }
            }
        }
        .preferredColorScheme(.dark)
    }
    
    private func cancelResetConfirmation() {
        resetConfirmationActive = false
        resetConfirmationTimer?.invalidate()
        resetConfirmationTimer = nil
    }
} 
 