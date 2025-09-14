import SwiftUI
import Observation

struct HistoryScreen: View {
    @Bindable var timerManager = TimerManager.shared
    @State private var viewMode: ViewMode = .list
    @State private var selectedWeek: Date = Date()
    @State private var selectedDay: Date = Date()
    
    enum ViewMode {
        case list
        case calendar
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
            Text("Focus History")
                .font(.largeTitle)
                .fontWeight(.bold)
                .padding(.top)
            
            // View mode selector
            Picker("View Mode", selection: $viewMode) {
                Text("List").tag(ViewMode.list)
                Text("Calendar").tag(ViewMode.calendar)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)
            .padding(.vertical, 8)
            
            if timerManager.sessions.isEmpty {
                Spacer()
                Text("No focus sessions recorded yet")
                    .foregroundColor(.secondary)
                    .padding(.top, 30)
                Spacer()
            } else {
                // Show either list or calendar view
                if viewMode == .list {
                    // List view shows today's stats
                    todaySummaryView
                        .padding(.bottom, 8) // Add spacing between summary and list
                    
                    Rectangle()
                        .fill(Color.black)
                        .frame(height: 4)
                        .edgesIgnoringSafeArea(.horizontal) // Black margin between summary and list
                    
                    listView
                } else {
                    // Calendar view - week total at top, then calendar, then scrollable content
                    VStack(spacing: 0) {
                        // Combined container for week total and calendar
                        VStack(spacing: 0) {
                            // Week total summary
                            weekTotalView
                            
                            // Spacer between week total and calendar
                            Spacer()
                               .frame(height: 12)
                            
                            // Week selector and calendar
                            calendarHeaderView
                        }
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(Color(.systemGray6).opacity(0.8))
                                .shadow(color: Color.black.opacity(0.05), radius: 1, y: 1)
                        )
                        .padding(.horizontal, 4)
                        .padding(.vertical, 5)
                        
                        // Visual separator to create elevation effect
                        VStack(spacing: 0) {
                            Spacer()
                               .frame(height: 8)
                            Rectangle()
                               .fill(Color.black.opacity(0.2))
                               .frame(height: 1)
                            Rectangle()
                               .fill(
                                   LinearGradient(
                                       gradient: Gradient(colors: [
                                           Color.black.opacity(0.05),
                                           Color.clear
                                       ]),
                                       startPoint: .top,
                                       endPoint: .bottom
                                   )
                               )
                               .frame(height: 4)
                        }
                        .padding(.horizontal, -20) // Extend beyond the normal margin
                        .background(Color.clear)
                        
                        // Scrollable content: day summary and selected day sessions
                        ScrollView {
                            VStack(spacing: 0) {
                                if Calendar.current.isDate(selectedDay, equalTo: Date(timeIntervalSince1970: 0), toGranularity: .day) {
                                    // Show prompt to select a day
                                    VStack(spacing: 16) {
                                        Image(systemName: "hand.tap")
                                            .font(.system(size: 40))
                                            .foregroundColor(.secondary)
                                            .padding(.top, 40)
                                        
                                        Text("Select a day to view details")
                                            .font(.headline)
                                            .foregroundColor(.secondary)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 30)
                                } else {
                                    // Selected day summary without streak
                                    selectedDaySummaryWithoutStreakView
                                    
                                    // Selected day sessions
                                    selectedDaySessionsView
                                }
                            }
                        }
                    }
                }
            }
        }
        .preferredColorScheme(.dark) // Always use dark mode appearance
        .onAppear {
            // Initialize selected day to current day
            selectedDay = Date()
            
            // Update selected week to contain today
            selectedWeek = Date()
        }
    }
    
    // Calendar header with week selector and days
    private var calendarHeaderView: some View {
        VStack(spacing: 12) {
            // Week selector
            HStack {
                Button(action: {
                    selectedWeek = Calendar.current.date(byAdding: .weekOfYear, value: -1, to: selectedWeek) ?? selectedWeek
                    selectedDay = Date(timeIntervalSince1970: 0) // Reset selected day when changing weeks
                }) {
                    Image(systemName: "chevron.left")
                        .foregroundColor(.primary)
                }
                
                Spacer()
                
                Text(weekRangeFormatter(for: selectedWeek))
                    .font(.headline)
                
                Spacer()
                
                Button(action: {
                    selectedWeek = Calendar.current.date(byAdding: .weekOfYear, value: 1, to: selectedWeek) ?? selectedWeek
                    selectedDay = Date(timeIntervalSince1970: 0) // Reset selected day when changing weeks
                }) {
                    Image(systemName: "chevron.right")
                        .foregroundColor(.primary)
                }
            }
            .padding(.horizontal)
            
            // Weekday headers
            HStack(spacing: 0) {
                ForEach(daysOfWeekShort, id: \.self) { day in
                    Text(day)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, 10)
            
            // Weekly calendar
            HStack(spacing: 0) {
                ForEach(daysInSelectedWeek, id: \.self) { date in
                    WeekDayView(
                        date: date,
                        sessions: sessionsFor(date: date),
                        isSelected: Calendar.current.isDate(date, inSameDayAs: selectedDay)
                    )
                    .onTapGesture {
                        selectedDay = date
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, 10)
        }
        .padding(.vertical, 10)
        .padding(.bottom, 4)
        .frame(maxWidth: .infinity)
    }
    
    // Selected day sessions view
    private var selectedDaySessionsView: some View {
        let selectedDaySessions = sessionsFor(date: selectedDay)
        
        if selectedDaySessions.isEmpty {
            return AnyView(
                Text("No sessions on \(dayFormatter.string(from: selectedDay))")
                    .foregroundColor(.secondary)
                    .padding(.vertical, 20)
            )
        } else {
            return AnyView(
                VStack(alignment: .leading, spacing: 8) {
                    Text("Sessions on \(dayFormatter.string(from: selectedDay))")
                        .font(.headline)
                        .padding(.horizontal)
                        .padding(.top, 8)
                    
                    LazyVStack(spacing: 10) {
                        ForEach(selectedDaySessions.sorted(by: { $0.date > $1.date })) { session in
                            SessionRowView(session: session)
                                .padding(.horizontal)
                                .padding(.vertical, 6)
                                .background(Color(.systemGray5).opacity(0.5))
                                .cornerRadius(8)
                        }
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 16)
                }
            )
        }
    }
    
    // Week total summary view - updated with better header formatting and full width
    private var weekTotalView: some View {
        let weekSessions = daysInSelectedWeek.flatMap { sessionsFor(date: $0) }
        let totalFocusMinutes = weekSessions.reduce(0) { $0 + $1.focusMinutes }
        let fullSessions = weekSessions.filter { $0.isFullSession }.count
        
        return VStack(spacing: 16) {
            // Improved header layout - separate title and date range
            VStack(spacing: 4) {
                Text("Week Total")
                    .font(.headline)
            }
            .padding(.top, 4)
            .frame(maxWidth: .infinity)
            
            HStack(spacing: 30) {
                StatItemView(
                    value: totalFocusMinutes,
                    label: "Minutes",
                    iconName: "clock.fill",
                    color: Color.yellow
                )
                
                StatItemView(
                    value: weekSessions.count,
                    label: "Sessions",
                    iconName: "list.bullet",
                    color: .red
                )
                
                StatItemView(
                    value: fullSessions,
                    label: "Full Cycles",
                    iconName: "checkmark.circle.fill",
                    color: .green
                )
            }
            .frame(maxWidth: .infinity)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .padding(.horizontal, 12)
        .background(Color(.systemGray5).opacity(0.8))
        .cornerRadius(12)
        .padding(.horizontal)
        .padding(.top, 10)
        .padding(.bottom, 8)
    }
    
    // Selected day summary without streak
    private var selectedDaySummaryWithoutStreakView: some View {
        let selectedDaySessions = sessionsFor(date: selectedDay)
        let dayFocusMinutes = selectedDaySessions.reduce(0) { $0 + $1.focusMinutes }
        let dayFullSessions = selectedDaySessions.filter { $0.isFullSession }.count
        
        return VStack(spacing: 12) {
            // Stats for selected day
            HStack(spacing: 30) {
                StatItemView(
                    value: dayFocusMinutes,
                    label: "Minutes",
                    iconName: "clock.fill", 
                    color: Color.yellow // Changed color for minutes
                )
                
                StatItemView(
                    value: selectedDaySessions.count,
                    label: "Sessions",
                    iconName: "list.bullet",
                    color: .red
                )
                
                StatItemView(
                    value: dayFullSessions,
                    label: "Full Cycles",
                    iconName: "checkmark.circle.fill",
                    color: .green
                )
            }
            
            // Selected date indicator
            HStack {
                Spacer()
                Text(Calendar.current.isDateInToday(selectedDay) ? "Today's Stats" : "\(dayFormatter.string(from: selectedDay))")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 16)
        .padding(.horizontal, 12)
        .background(Color(.systemGray6))
        .cornerRadius(12)
        .padding(.horizontal)
        .padding(.top, 10)
        .padding(.bottom, 6)
    }
    
    // Today's summary for list view
    private var todaySummaryView: some View {
        let todayString = Date().dayIdentifier
        let todaySessions = dailySessions[todayString] ?? []
        let todayFocusMinutes = todaySessions.reduce(0) { $0 + $1.focusMinutes }
        let todayFullSessions = todaySessions.filter { $0.isFullSession }.count
        
        return VStack(spacing: 18) {
            // Streak display at top
            HStack {
                Spacer()
                VStack(spacing: 6) {
                    HStack(spacing: 8) {
                        Image(systemName: "flame.fill")
                            .foregroundColor(.orange)
                            .font(.system(size: 20))
                        Text("\(calculateStreak())")
                            .font(.system(size: 28, weight: .bold))
                            .foregroundColor(.orange)
                    }
                    Text("Day Streak")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                Spacer()
            }
            
            Divider()
            
            // Stats for today
            HStack(spacing: 30) {
                StatItemView(
                    value: todayFocusMinutes,
                    label: "Minutes",
                    iconName: "clock.fill",
                    color: Color.yellow
                )
                
                StatItemView(
                    value: todaySessions.count,
                    label: "Sessions",
                    iconName: "list.bullet",
                    color: .red
                )
                
                StatItemView(
                    value: todayFullSessions,
                    label: "Full Cycles",
                    iconName: "checkmark.circle.fill",
                    color: .green
                )
            }
            
            // "Today" indicator that takes up minimal space
            HStack {
                Spacer()
                Text("Today's Stats")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .padding(.top, 4)
            }
        }
        .padding(.vertical, 16)
        .padding(.horizontal, 12)
        .background(Color(.systemGray6))
        .cornerRadius(12)
        .padding(.horizontal)
        .padding(.top, 5)
    }
    
    // List view of sessions grouped by day
    private var listView: some View {
        List {
            ForEach(dailySessions.keys.sorted(by: >), id: \.self) { date in
                if let sessionsForDay = dailySessions[date] {
                    Section(header: DailyHeaderView(date: date, sessions: sessionsForDay)) {
                        ForEach(sessionsForDay.sorted(by: { $0.date > $1.date })) { session in
                            SessionRowView(session: session)
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
    }
    
    // Weekly calendar view
    private var weeklyCalendarView: some View {
        VStack(spacing: 12) {
            // If selected day has sessions, show them in a list
            if !sessionsFor(date: selectedDay).isEmpty {
                Divider()
                    .padding(.vertical, 8)
                
                VStack(alignment: .leading, spacing: 8) {
                    Text("Sessions on \(dayFormatter.string(from: selectedDay))")
                        .font(.headline)
                        .padding(.horizontal)
                    
                    ScrollView {
                        LazyVStack(spacing: 10) {
                            ForEach(sessionsFor(date: selectedDay).sorted(by: { $0.date > $1.date })) { session in
                                SessionRowView(session: session)
                                    .padding(.horizontal)
                                    .padding(.vertical, 6)
                                    .background(Color(.systemGray5).opacity(0.5))
                                    .cornerRadius(8)
                            }
                        }
                        .padding(.horizontal)
                    }
                    .frame(height: 200)
                }
            }
        }
        .padding(.vertical, 10)
    }
    
    // Days in selected week
    private var daysInSelectedWeek: [Date] {
        let calendar = Calendar.current
        let weekRange = calendar.range(of: .weekday, in: .weekOfYear, for: selectedWeek)!
        let startDay = calendar.date(from: calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: selectedWeek))!
        
        return (0..<7).compactMap { index in
            return calendar.date(byAdding: .day, value: index, to: startDay)
        }
    }
    
    // Group sessions by day
    private var dailySessions: [String: [Session]] {
        var result: [String: [Session]] = [:]
        
        for session in timerManager.sessions {
            let dateString = session.date.dayIdentifier
            if result[dateString] != nil {
                result[dateString]?.append(session)
            } else {
                result[dateString] = [session]
            }
        }
        
        return result
    }
    
    // Get sessions for a specific date
    private func sessionsFor(date: Date) -> [Session] {
        let dateString = date.dayIdentifier
        return dailySessions[dateString] ?? []
    }
    
    // Calculate current streak
    private func calculateStreak() -> Int {
        let calendar = Calendar.current
        
        // Get today and yesterday
        let today = calendar.startOfDay(for: Date())
        guard let yesterday = calendar.date(byAdding: .day, value: -1, to: today) else { return 0 }
        
        var streakCount = 0
        var checkDate = yesterday
        var continueChecking = true
        
        // Check if today has any completed sessions
        let todayString = today.dayIdentifier
        if let todaySessions = dailySessions[todayString], 
           todaySessions.contains(where: { $0.isFullSession }) {
            streakCount += 1
        }
        
        // Check backwards from yesterday
        while continueChecking {
            let dateString = checkDate.dayIdentifier
            
            if let sessions = dailySessions[dateString], 
               sessions.contains(where: { $0.isFullSession }) {
                streakCount += 1
                // Move to previous day
                if let previousDate = calendar.date(byAdding: .day, value: -1, to: checkDate) {
                    checkDate = previousDate
                } else {
                    continueChecking = false
                }
            } else {
                continueChecking = false
            }
        }
        
        return streakCount
    }
    
    // Formatter for day display
    private var dayFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        return formatter
    }
    
    // Format week range as "Month day - Month day, Year"
    private func weekRangeFormatter(for date: Date) -> String {
        let calendar = Calendar.current
        
        guard let weekStart = calendar.date(
            from: calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        ) else { return "" }
        
        guard let weekEnd = calendar.date(byAdding: .day, value: 6, to: weekStart) else { return "" }
        
        let startFormatter = DateFormatter()
        let endFormatter = DateFormatter()
        
        // If same month
        if calendar.component(.month, from: weekStart) == calendar.component(.month, from: weekEnd) {
            startFormatter.dateFormat = "MMM d"
            endFormatter.dateFormat = "d, yyyy"
            return "\(startFormatter.string(from: weekStart)) - \(endFormatter.string(from: weekEnd))"
        } else {
            // Different months
            startFormatter.dateFormat = "MMM d"
            endFormatter.dateFormat = "MMM d, yyyy"
            return "\(startFormatter.string(from: weekStart)) - \(endFormatter.string(from: weekEnd))"
        }
    }
    
    // Days of week abbreviated
    private var daysOfWeekShort: [String] {
        ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
    }
}

// Daily view for weekly calendar
struct WeekDayView: View {
    let date: Date
    let sessions: [Session]
    let isSelected: Bool
    
    private var dayNumber: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "d"
        return formatter.string(from: date)
    }
    
    private var isToday: Bool {
        Calendar.current.isDateInToday(date)
    }
    
    private var totalFocusMinutes: Int {
        sessions.reduce(0) { $0 + $1.focusMinutes }
    }
    
    private var hasFullSessions: Bool {
        sessions.contains { $0.isFullSession }
    }
    
    private var hasPartialSessions: Bool {
        sessions.contains { !$0.isFullSession && $0.focusMinutes > 0 }
    }
    
    var body: some View {
        VStack(spacing: 5) {
            // Day circle
            ZStack {
                // Background based on session type
                if hasFullSessions {
                    Circle()
                        .fill(Color.green.opacity(0.2))
                        .frame(width: 38, height: 38)
                } else if hasPartialSessions {
                    Circle()
                        .fill(Color.yellow.opacity(0.2)) // Changed color for partial sessions
                        .frame(width: 38, height: 38)
                }
                
                // Selection indicator
                if isSelected {
                    Circle()
                        .stroke(Color.white, lineWidth: 2)
                        .frame(width: 38, height: 38)
                }
                
                // Today indicator
                if isToday {
                    Circle()
                        .stroke(Color.white.opacity(0.8), lineWidth: 1.5)
                        .shadow(color: Color.white.opacity(0.6), radius: 3, x: 0, y: 0)
                        .frame(width: 38, height: 38)
                }
                
                // Day number
                Text(dayNumber)
                    .font(.system(size: 16, weight: isToday ? .bold : .regular))
                    .foregroundColor(isToday ? .white : (isSelected ? .white : .primary))
                    .shadow(color: isToday ? Color.white.opacity(0.7) : Color.clear, radius: isToday ? 1 : 0, x: 0, y: 0)
            }
            
            // Show minutes if any sessions
            if totalFocusMinutes > 0 {
                Text("\(totalFocusMinutes)m")
                    .font(.system(size: 9))
                    .foregroundColor(isSelected ? .white.opacity(0.9) : .secondary)
            } else {
                // Spacer to maintain consistent heights
                Text(" ")
                    .font(.system(size: 9))
                    .opacity(0)
            }
        }
        .frame(height: 55)
        .contentShape(Rectangle())
    }
}

// Update StatItemView to include icon
struct StatItemView: View {
    let value: Int
    let label: String
    let iconName: String?
    let color: Color?
    
    // Initialize with optional icon
    init(value: Int, label: String, iconName: String? = nil, color: Color? = nil) {
        self.value = value
        self.label = label
        self.iconName = iconName
        self.color = color
    }
    
    var body: some View {
        VStack(spacing: 8) {
            if let iconName = iconName, let color = color {
                HStack(spacing: 5) {
                    Image(systemName: iconName)
                        .foregroundColor(color)
                    Text("\(value)")
                        .font(.title3)
                        .fontWeight(.bold)
                }
            } else {
                Text("\(value)")
                    .font(.title3)
                    .fontWeight(.bold)
            }
            
            Text(label)
                .font(.caption)
                .foregroundColor(.secondary)
        }
    }
}

// Header for each day's section in the list view
struct DailyHeaderView: View {
    let date: String
    let sessions: [Session]
    
    private var dateObj: Date? {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.date(from: date)
    }
    
    private var formattedDate: String {
        guard let date = dateObj else { return "Unknown" }
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        return formatter.string(from: date)
    }
    
    private var totalFocusMinutes: Int {
        sessions.reduce(0) { $0 + $1.focusMinutes }
    }
    
    private var fullSessions: Int {
        sessions.filter { $0.isFullSession }.count
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(formattedDate)
                .font(.headline)
            
            HStack(spacing: 12) {
                Label("\(totalFocusMinutes) mins", systemImage: "clock")
                    .foregroundColor(.secondary)
                
                Label("\(sessions.count) sessions", systemImage: "list.bullet")
                    .foregroundColor(.secondary)
                
                Label("\(fullSessions) full", systemImage: "checkmark.circle")
                    .foregroundColor(.secondary)
            }
            .font(.caption)
        }
        .padding(.vertical, 4)
    }
}

// Individual session row
struct SessionRowView: View {
    let session: Session
    
    private var timeFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter
    }
    
    var body: some View {
        HStack {
            // Time of day
            Text(timeFormatter.string(from: session.date))
                .font(.subheadline)
                .foregroundColor(.secondary)
            
            Spacer()
            
            // Focus minutes
            HStack(spacing: 5) {
                
                Text("\(session.focusMinutes) min")
                    .font(.system(.subheadline, design: .monospaced))
            }
            
            // Is it a full session?
            if session.isFullSession {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundColor(.green)
                    .help("Completed full focus session")
            } else if session.focusMinutes > 0 {
                Image(systemName: "clock.badge")
                    .foregroundColor(.yellow) // Changed color for partial sessions
                    .help("Partial focus session")
            }
        }
        .padding(.vertical, 2)
    }
} 