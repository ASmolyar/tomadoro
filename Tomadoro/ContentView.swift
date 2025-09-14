//
//  ContentView.swift
//  Tomadoro
//
//  Created by Aaron Smolyar on 4/24/25.
//

import SwiftUI
import Observation
import os

struct ContentView: View {
    @State private var timerManager = TimerManager.shared
    @State private var selectedTab = 0
    @State private var lastLoggedTabChange = 0
    private let logger = Logger(subsystem: "com.aaronsmolyar.Tomadoro", category: "ContentView")
    
    init() {
        // Apply custom tab bar appearance
        let tabBarAppearance = UITabBarAppearance()
        
        // Create a transparent appearance
        let appearance = UITabBarAppearance()
        appearance.configureWithTransparentBackground()
        
        // Create a blur effect
        let blurEffect = UIBlurEffect(style: .systemMaterialDark)
        appearance.backgroundEffect = blurEffect
        
        // Configure item appearance
        let itemAppearance = UITabBarItemAppearance()
        
        // Normal state
        itemAppearance.normal.iconColor = UIColor.lightGray
        itemAppearance.normal.titleTextAttributes = [.foregroundColor: UIColor.lightGray]
        itemAppearance.normal.titlePositionAdjustment = UIOffset(horizontal: 0, vertical: -5) // Add padding at the bottom
        
        // Selected state - tomato red color
        itemAppearance.selected.iconColor = UIColor(red: 0.8, green: 0.1, blue: 0.1, alpha: 1.0)
        itemAppearance.selected.titleTextAttributes = [.foregroundColor: UIColor(red: 0.8, green: 0.1, blue: 0.1, alpha: 1.0)]
        itemAppearance.selected.titlePositionAdjustment = UIOffset(horizontal: 0, vertical: -5) // Add padding at the bottom
        
        // Apply the item appearance to all states
        appearance.stackedLayoutAppearance = itemAppearance
        appearance.inlineLayoutAppearance = itemAppearance
        appearance.compactInlineLayoutAppearance = itemAppearance
        
        // Apply the custom appearance to both standard and scrollEdge appearances
        UITabBar.appearance().standardAppearance = appearance
        UITabBar.appearance().scrollEdgeAppearance = appearance
    }
    
    var body: some View {
        ZStack {
            TabView(selection: Binding(
                get: { selectedTab },
                set: { newValue in
                    // Safety mechanism to prevent crashes when switching tabs during focus
                    if (timerManager.timerState == .focusRunning || timerManager.timerState == .motionPaused) && selectedTab == 0 && newValue != 0 {
                        logger.warning("Prevented potentially unsafe tab change during focus")
                        // Don't update selectedTab
                        return
                    }
                    selectedTab = newValue
                }
            )) {
                TimerScreen()
                    .tabItem {
                        Label("Timer", systemImage: "gauge.with.needle")
                    }
                    .tag(0)
                
                HistoryScreen()
                    .tabItem {
                        Label("History", systemImage: "clock.arrow.circlepath")
                    }
                    .tag(1)
                
                SettingsScreen(
                    focusDuration: $timerManager.focusDuration,
                    breakDuration: $timerManager.breakDuration,
                    pauseOnMotion: $timerManager.pauseOnMotion,
                    enableNotifications: $timerManager.enableNotifications,
                    onReset: timerManager.resetAllData
                )
                .tabItem {
                    Label("Settings", systemImage: "gear")
                }
                .tag(2)
            }
            .tint(Color(hex: "FF3B30")) // Bright tomato red for active tab
            .onChange(of: selectedTab) { oldValue, newValue in
                // If in focus mode and trying to change tabs, prevent it
                if (timerManager.timerState == .focusRunning || timerManager.timerState == .motionPaused) && oldValue == 0 {
                    logger.warning("Prevented tab navigation during focus: attempted to switch from tab \(oldValue) to \(newValue)")
                    selectedTab = 0 // Force back to timer tab
                } else if oldValue != lastLoggedTabChange || newValue != oldValue {
                    // Only log when there's an actual change or first time
                    logger.info("Tab changed: \(oldValue) -> \(newValue)")
                    lastLoggedTabChange = oldValue
                }
            }
            .onChange(of: timerManager.timerState) { oldValue, newValue in
                // Only log significant timer state changes
                if oldValue != newValue {
                    logger.info("Timer state changed in ContentView: \(String(describing: oldValue)) -> \(String(describing: newValue))")
                }
                
                // If entering focus mode, ensure we're on the timer tab
                if newValue == .focusRunning && selectedTab != 0 {
                    logger.info("Focus started while not on timer tab, switching to timer tab")
                    selectedTab = 0
                }
            }
            .preferredColorScheme(.dark) // Always use dark mode for the entire app
            
            // Overlay message when in focus mode and not on timer tab
            if (timerManager.timerState == .focusRunning || timerManager.timerState == .motionPaused) && selectedTab != 0 {
                // This should never show due to the onChange handler, but just in case
                VStack {
                    Spacer()
                    
                    Text("Focus in progress!")
                        .font(.headline)
                        .foregroundColor(.white)
                    
                    Text("Please stay on the timer screen during focus")
                        .font(.subheadline)
                        .foregroundColor(.white.opacity(0.8))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                    
                    Button("Return to Timer") {
                        selectedTab = 0
                    }
                    .padding()
                    .background(Capsule().fill(Color.red))
                    .foregroundColor(.white)
                    .padding(.top)
                    
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.black.opacity(0.9))
                .edgesIgnoringSafeArea(.all)
                .zIndex(1)
            }
            
            // Tab bar overlay during focus - sits at bottom of screen
            if (timerManager.timerState == .focusRunning || timerManager.timerState == .motionPaused) && selectedTab == 0 {
                VStack { 
                    Spacer()
                    ZStack {
                        // Blurred background
                        Rectangle()
                            .fill(Color.black.opacity(0.85))
                            .frame(height: 83) // Height that will fully cover tab bar + safe area
                        
                        // Content
                        HStack {
                            Image(systemName: "lock.fill")
                                .foregroundColor(.red)
                                .font(.system(size: 14))
                            
                            Text("Tomadoro Tabs are Locked During Focus")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(.white)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        gradient: Gradient(colors: [
                                            Color(white: 0.1),
                                            Color(white: 0.2)
                                        ]),
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                                .overlay(
                                    Capsule()
                                        .strokeBorder(
                                            LinearGradient(
                                                gradient: Gradient(colors: [
                                                    Color.red.opacity(0.7),
                                                    Color.red.opacity(0.4)
                                                ]),
                                                startPoint: .top,
                                                endPoint: .bottom
                                            ),
                                            lineWidth: 1.5
                                        )
                                )
                        )
                        .shadow(color: Color.black.opacity(0.3), radius: 5, x: 0, y: 2)
                        .padding(.bottom, 30) // Adjust to position text properly
                    }
                }
                .edgesIgnoringSafeArea(.all)
                .zIndex(1)
            }
        }
    }
}

#Preview {
    ContentView()
}
