import SwiftUI

// MARK: - Color Tokens

enum HealthColor {
    // Primary palette
    static let primary = Color(red: 0.00, green: 0.48, blue: 1.00)       // #007AFF - iOS Blue
    static let primaryLight = Color(red: 0.20, green: 0.60, blue: 1.00)

    // Semantic colors
    static let excellent = Color(red: 0.20, green: 0.78, blue: 0.35)     // Green
    static let good = Color(red: 0.30, green: 0.85, blue: 0.50)          // Light Green
    static let normal = Color(red: 1.00, green: 0.80, blue: 0.00)        // Amber
    static let poor = Color(red: 1.00, green: 0.58, blue: 0.00)          // Orange
    static let critical = Color(red: 1.00, green: 0.23, blue: 0.19)      // Red

    // Background
    static let background = Color(uiColor: .systemBackground)
    static let secondaryBackground = Color(uiColor: .secondarySystemBackground)
    static let tertiaryBackground = Color(uiColor: .tertiarySystemBackground)

    // Text
    static let textPrimary = Color(uiColor: .label)
    static let textSecondary = Color(uiColor: .secondaryLabel)
    static let textTertiary = Color(uiColor: .tertiaryLabel)

    // Divider
    static let divider = Color(uiColor: .separator)
}

// MARK: - Typography

enum HealthFont {
    static let largeTitle = Font.largeTitle.weight(.bold)
    static let title = Font.title.weight(.semibold)
    static let title2 = Font.title2.weight(.semibold)
    static let title3 = Font.title3.weight(.medium)
    static let headline = Font.headline
    static let body = Font.body
    static let callout = Font.callout
    static let subheadline = Font.subheadline
    static let footnote = Font.footnote
    static let caption = Font.caption
    static let caption2 = Font.caption2

    // Monospaced for data
    static let metricValue = Font.system(.title, design: .rounded).weight(.bold)
    static let metricLabel = Font.system(.caption, design: .rounded)
}

// MARK: - Spacing

enum HealthSpacing {
    static let xs: CGFloat = 4
    static let sm: CGFloat = 8
    static let md: CGFloat = 12
    static let lg: CGFloat = 16
    static let xl: CGFloat = 20
    static let xxl: CGFloat = 24
    static let xxxl: CGFloat = 32
}

// MARK: - Corner Radius

enum HealthRadius {
    static let sm: CGFloat = 6
    static let md: CGFloat = 10
    static let lg: CGFloat = 14
    static let xl: CGFloat = 20
}

// MARK: - Card Style

struct HealthCardStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(HealthSpacing.lg)
            .background(HealthColor.secondaryBackground)
            .clipShape(RoundedRectangle(cornerRadius: HealthRadius.lg))
    }
}

extension View {
    func healthCardStyle() -> some View {
        modifier(HealthCardStyle())
    }
}

// MARK: - Body State Color

func bodyStateColor(for level: StateLevel) -> Color {
    switch level {
    case .excellent: return HealthColor.excellent
    case .good: return HealthColor.good
    case .normal: return HealthColor.normal
    case .poor: return HealthColor.poor
    case .critical: return HealthColor.critical
    }
}

func bodyStateLabel(for level: StateLevel) -> String {
    switch level {
    case .excellent: return "极佳"
    case .good: return "良好"
    case .normal: return "正常"
    case .poor: return "偏低"
    case .critical: return "需关注"
    }
}

func trendIcon(for direction: TrendDirection) -> String {
    switch direction {
    case .improving: return "arrow.up.right"
    case .stable: return "arrow.right"
    case .declining: return "arrow.down.right"
    }
}

func trendColor(for direction: TrendDirection) -> Color {
    switch direction {
    case .improving: return HealthColor.excellent
    case .stable: return HealthColor.normal
    case .declining: return HealthColor.critical
    }
}

func trendLabel(for direction: TrendDirection) -> String {
    switch direction {
    case .improving: return "改善中"
    case .stable: return "稳定"
    case .declining: return "下降中"
    }
}
