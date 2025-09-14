import Foundation

struct Session: Identifiable, Codable {
    var id = UUID()
    var date: Date
    var focusMinutes: Int
    var breakMinutes: Int
    var isFullSession: Bool
    
    init(date: Date = Date(), focusMinutes: Int = 0, breakMinutes: Int = 0, isFullSession: Bool = false) {
        self.date = date
        self.focusMinutes = focusMinutes
        self.breakMinutes = breakMinutes
        self.isFullSession = isFullSession
    }
    
    // Format date to string
    var formattedDate: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        return formatter.string(from: date)
    }
}

// For grouping sessions by day
extension Date {
    func startOfDay() -> Date {
        return Calendar.current.startOfDay(for: self)
    }
    
    var dayIdentifier: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: self)
    }
} 