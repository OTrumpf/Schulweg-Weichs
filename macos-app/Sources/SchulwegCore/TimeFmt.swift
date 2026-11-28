import Foundation

/// Zeit-Hilfen in der Zeitzone Europe/Berlin (unabhängig von der Mac-Einstellung).
public enum TimeFmt {
    public static let timeZone = TimeZone(identifier: "Europe/Berlin") ?? .current

    public static let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = timeZone
        c.locale = Locale(identifier: "de_DE")
        c.firstWeekday = 2
        return c
    }()

    private static func formatter(_ format: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "de_DE")
        f.timeZone = timeZone
        f.dateFormat = format
        return f
    }

    private static let hmF = formatter("HH:mm")
    private static let dayF = formatter("EE dd.MM.yy")
    private static let dateF = formatter("dd.MM.yyyy")
    private static let isoDayF = formatter("yyyy-MM-dd")
    private static let dateTimeF = formatter("dd.MM.yyyy HH:mm:ss")

    public static func hm(_ d: Date) -> String { hmF.string(from: d) }
    public static func day(_ d: Date) -> String { dayF.string(from: d) }
    public static func date(_ d: Date) -> String { dateF.string(from: d) }
    public static func isoDay(_ d: Date) -> String { isoDayF.string(from: d) }
    public static func dateTime(_ d: Date) -> String { dateTimeF.string(from: d) }

    public static func startOfDay(_ d: Date) -> Date { calendar.startOfDay(for: d) }

    /// Minuten seit Mitternacht (Berlin).
    public static func minuteOfDay(_ d: Date) -> Int {
        let c = calendar.dateComponents([.hour, .minute], from: d)
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }

    /// 1 = Montag … 7 = Sonntag
    public static func weekdayIndex(_ d: Date) -> Int {
        let w = calendar.component(.weekday, from: d) // 1 = Sonntag
        return w == 1 ? 7 : w - 1
    }

    public static let weekdayNames = ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"]

    public static func weekdayName(_ index: Int) -> String {
        (1...7).contains(index) ? weekdayNames[index - 1] : "?"
    }

    public static func hmString(minuteOfDay m: Int) -> String {
        String(format: "%02d:%02d", m / 60, m % 60)
    }
}
