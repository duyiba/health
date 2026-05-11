import Foundation

// MARK: - Date Extensions

extension Date {
    var startOfDay: Date {
        Calendar.current.startOfDay(for: self)
    }

    var endOfDay: Date {
        Calendar.current.date(byAdding: .day, value: 1, to: startOfDay)!.addingTimeInterval(-1)
    }

    var startOfWeek: Date {
        Calendar.current.date(from: Calendar.current.dateComponents([.yearForWeekOfYear, .weekOfYear], from: self))!
    }

    var startOfMonth: Date {
        Calendar.current.date(from: Calendar.current.dateComponents([.year, .month], from: self))!
    }

    var startOfYear: Date {
        Calendar.current.date(from: Calendar.current.dateComponents([.year], from: self))!
    }

    func daysAgo(_ days: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: -days, to: self)!
    }

    func daysFromNow(_ days: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: days, to: self)!
    }

    var iso8601String: String {
        ISO8601DateFormatter().string(from: self)
    }

    var relativeDescription: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        formatter.locale = Locale(identifier: "zh_CN")
        return formatter.localizedString(for: self, relativeTo: Date())
    }

    func formatted(_ format: String) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = format
        formatter.locale = Locale(identifier: "zh_CN")
        return formatter.string(from: self)
    }

    static var today: Date { Date().startOfDay }
    static var thisWeek: Date { Date().startOfWeek }
    static var thisMonth: Date { Date().startOfMonth }

    func isWithinLast(_ days: Int) -> Bool {
        self >= Date().daysAgo(days)
    }

    static func days(from start: Date, to end: Date) -> Int {
        Calendar.current.dateComponents([.day], from: start, to: end).day ?? 0
    }
}

// MARK: - Double Extensions

extension Double {
    var roundedToDecimal1: Double {
        (self * 10).rounded() / 10
    }

    var roundedToDecimal2: Double {
        (self * 100).rounded() / 100
    }

    var formattedDecimal1: String {
        String(format: "%.1f", self)
    }

    var formattedDecimal0: String {
        String(format: "%.0f", self)
    }

    func percentageChange(from baseline: Double) -> Double {
        guard baseline != 0 else { return 0 }
        return ((self - baseline) / abs(baseline)) * 100
    }

    func isSignificantlyDifferent(from baseline: Double, threshold: Double = 10.0) -> Bool {
        abs(percentageChange(from: baseline)) > threshold
    }
}

// MARK: - Array Extensions (Statistics)

extension Array where Element == Double {
    var mean: Double {
        guard !isEmpty else { return 0 }
        return reduce(0, +) / Double(count)
    }

    var median: Double {
        guard !isEmpty else { return 0 }
        let sorted = self.sorted()
        let mid = count / 2
        if count % 2 == 0 {
            return (sorted[mid - 1] + sorted[mid]) / 2
        }
        return sorted[mid]
    }

    var standardDeviation: Double {
        guard !isEmpty else { return 0 }
        let avg = mean
        let variance = reduce(0) { $0 + pow($1 - avg, 2) } / Double(count)
        return sqrt(variance)
    }

    var minMax: (min: Double, max: Double)? {
        guard let min = self.min(), let max = self.max() else { return nil }
        return (min, max)
    }
}

extension Array where Element == HealthMetric {
    var dailyAverages: [(date: Date, value: Double)] {
        let grouped = Dictionary(grouping: self) { $0.date.startOfDay }
        return grouped.map { day, metrics in
            (day, metrics.map(\.value).mean)
        }.sorted { $0.date < $1.date }
    }

    func linearRegression() -> (slope: Double, intercept: Double)? {
        guard count >= 2 else { return nil }
        let xs = enumerated().map { Double($0.offset) }
        let ys = map(\.value)
        let meanX = xs.mean
        let meanY = ys.mean
        let numerator = zip(xs, ys).reduce(0.0) { $0 + ($1.0 - meanX) * ($1.1 - meanY) }
        let denominator = xs.reduce(0.0) { $0 + pow($1 - meanX, 2) }
        guard denominator != 0 else { return nil }
        let slope = numerator / denominator
        let intercept = meanY - slope * meanX
        return (slope, intercept)
    }

    var trendDescription: TrendDirection {
        guard let regression = linearRegression() else { return .stable }
        let threshold = 0.01
        if regression.slope > threshold { return .improving }
        if regression.slope < -threshold { return .declining }
        return .stable
    }
}

// MARK: - Collection Extensions

extension Collection {
    var isNotEmpty: Bool { !isEmpty }
}
