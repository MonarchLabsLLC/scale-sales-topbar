import Foundation

// These types mirror the JSON that the Scale Plus dashboard returns from
// /api/stats/scalegg, /api/stats/groove and /api/stats/groove/projections.
// See src/lib/data/stats-model.ts and groove-projections-model.ts in the
// dashboard repository.

enum StatRange: String, CaseIterable, Identifiable, Codable {
    case today
    case yesterday
    case last7 = "7d"
    case last14 = "14d"
    case last30 = "30d"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .today: return "Today"
        case .yesterday: return "Yesterday"
        case .last7: return "Last 7 days"
        case .last14: return "Last 14 days"
        case .last30: return "Last 30 days"
        }
    }
}

struct StatPoint: Codable, Hashable {
    var label: String
    var value: Double
    var secondary: Double?
}

struct StatSummary: Codable, Hashable {
    var label: String
    var value: String
    var positive: Bool?
}

enum RowTone: String, Codable {
    case neutral, info, success, warning, danger
}

struct StatTableRow: Codable, Hashable, Identifiable {
    var id: String
    var name: String
    var cells: [String]
    var tone: RowTone?
    var sortKey: Double?
}

struct StatTable: Codable, Hashable {
    var primaryHeader: String
    var headers: [String]
    var rows: [StatTableRow]
    var emptyLabel: String
}

struct StatRangeData: Codable, Hashable {
    var summary: [StatSummary]
    var series: [StatPoint]
    var table: StatTable?
}

struct StatWidget: Codable, Hashable, Identifiable {
    var id: String
    var title: String
    var appName: String
    var sourceLabel: String
    var kind: String
    var seriesLabel: String
    var secondaryLabel: String?
    var showRangeControls: Bool?
    var showSummary: Bool?
    var ranges: [String: StatRangeData]

    func data(for range: StatRange) -> StatRangeData? { ranges[range.rawValue] }
}

struct WidgetsPayload: Decodable {
    var widgets: [StatWidget]?
    var error: String?
}

// MARK: - Forecast

enum ProjectionCategory: String, CaseIterable {
    case monthly, quarterly, annual
    case paymentPlan = "payment_plan"
    case other

    var label: String {
        switch self {
        case .monthly: return "Monthly"
        case .quarterly: return "Quarterly"
        case .annual: return "Annual"
        case .paymentPlan: return "Payment plans"
        case .other: return "Other"
        }
    }
}

struct ProjectionTotals: Codable, Hashable {
    var scheduled: Double
    var expected: Double
    var charges: Double
}

struct ProjectionBar: Codable, Hashable {
    var date: String
    var label: String
    var scheduled: [String: Double]
    var expected: [String: Double]
}

struct ProjectionProduct: Codable, Hashable {
    var productId: FlexibleString
    var name: String
    var scheduled: Double
    var expected: Double
    var charges: Double
}

struct ProjectionWindow: Codable, Hashable {
    var days: Int
    var barUnit: String
    var bars: [ProjectionBar]
    var totals: ProjectionTotals
    var products: [ProjectionProduct]
}

struct RevenueProjections: Codable, Hashable {
    var hasUsed: Bool
    var currency: String
    var timezone: String?
    var generatedAt: String?
    var windows: [ProjectionWindow]
    var pastDueSubscriptions: Int?
}

struct ProjectionsPayload: Decodable {
    var projections: RevenueProjections?
    var error: String?
}

/// Decodes an id that the server may send as a string or a number.
struct FlexibleString: Codable, Hashable {
    var value: String

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let text = try? container.decode(String.self) {
            value = text
        } else if let number = try? container.decode(Double.self) {
            value = String(number)
        } else {
            value = ""
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(value)
    }
}

// MARK: - Sources

enum SalesSource: String, CaseIterable, Identifiable {
    case scalegg
    case groove
    case combined

    var id: String { rawValue }

    /// The label the dashboard's source picker uses.
    var pickerLabel: String {
        switch self {
        case .scalegg: return "ScalePay — Affiliate Marketplace"
        case .groove: return "Groove.cm — GrooveSell"
        case .combined: return "Combined — ScalePay + Groove.cm"
        }
    }

    var shortLabel: String {
        switch self {
        case .scalegg: return "ScalePay"
        case .groove: return "Groove.cm"
        case .combined: return "Combined"
        }
    }

    var openURL: URL? {
        switch self {
        case .scalegg: return URL(string: "https://scalepay.gg/vendor/dashboard")
        case .groove: return URL(string: "https://app.groove.cm/#/")
        case .combined: return nil
        }
    }

    /// The forecast is GrooveSell recurring revenue; ScalePay has none.
    var hasForecast: Bool { self != .scalegg }

    /// The single feeds this view needs.
    var feeds: [SalesSource] { self == .combined ? [.scalegg, .groove] : [self] }
}
