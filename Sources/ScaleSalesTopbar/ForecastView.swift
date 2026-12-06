import Charts
import SwiftUI

/// GrooveSell revenue forecast: scheduled recurring revenue and payment plans.
struct ForecastCard: View {
    @Environment(\.salesLanguage) private var interfaceLanguage

    let projections: RevenueProjections
    let showsCombinedNote: Bool

    @StateObject private var daysBox = Box(30)
    @StateObject private var expectedBox = Box(false)
    private var days: Int { daysBox.value }
    private var expected: Bool { expectedBox.value }

    private var window: ProjectionWindow? {
        projections.windows.first { $0.days == days } ?? projections.windows.first
    }

    private func money(_ value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = Locale(identifier: interfaceLanguage == .english ? "en_US" : interfaceLanguage.rawValue)
        formatter.currencyCode = projections.currency
        return formatter.string(from: NSNumber(value: value)) ?? "\(projections.currency) \(value)"
    }

    private struct Segment: Identifiable {
        let id = UUID()
        let label: String
        let date: String
        let category: ProjectionCategory
        let amount: Double
    }

    private var segments: [Segment] {
        guard let window else { return [] }
        return window.bars.flatMap { bar in
            ProjectionCategory.allCases.compactMap { category in
                let amount = (expected ? bar.expected : bar.scheduled)[category.rawValue] ?? 0
                return Segment(label: bar.label, date: bar.date, category: category, amount: amount)
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if showsCombinedNote {
                Text(interfaceLanguage.text("The forecast covers GrooveSell subscriptions and payment plans. ScalePay does not have a forecast yet."))
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.muted)
            }
            CardContainer {
                HStack(spacing: 8) {
                    Text(interfaceLanguage.text("Revenue Forecast"))
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.foreground)
                    OutlineBadge(text: interfaceLanguage.text("GrooveSell recurring"))
                    Spacer()
                    Text("Groove.cm").font(.system(size: 11)).foregroundStyle(Theme.muted)
                }
            } content: {
                content
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        if !projections.hasUsed || window == nil {
            Text(interfaceLanguage.text("No subscriptions or payment plans are scheduled in GrooveSell yet."))
                .font(.system(size: 12))
                .foregroundStyle(Theme.muted)
                .frame(maxWidth: .infinity, minHeight: 120)
        } else if let window {
            VStack(alignment: .leading, spacing: 14) {
                PillPicker(
                    options: projections.windows.map { ($0.days, interfaceLanguage.text("Next {count} days", "count", String($0.days))) },
                    selection: $daysBox.value
                )
                HStack(alignment: .top, spacing: 24) {
                    stat(money(window.totals.scheduled), "Scheduled")
                    stat(money(window.totals.expected), "Expected")
                    stat(CombinedStats.count(window.totals.charges), "Charges")
                    Spacer()
                }
                PillPicker(options: [(false, interfaceLanguage.text("Scheduled")), (true, interfaceLanguage.text("Expected"))], selection: $expectedBox.value)
                Chart(segments) { segment in
                    BarMark(
                        x: .value("Date", segment.label),
                        y: .value("Amount", segment.amount)
                    )
                    .foregroundStyle(by: .value(interfaceLanguage.text("Category"), interfaceLanguage.text(segment.category.label)))
                }
                .chartForegroundStyleScale(
                    domain: ProjectionCategory.allCases.map { interfaceLanguage.text($0.label) },
                    range: ProjectionCategory.allCases.map(Theme.category)
                )
                .chartLegend(position: .bottom, spacing: 8)
                .chartXAxis {
                    AxisMarks { _ in
                        AxisValueLabel().font(.system(size: 10)).foregroundStyle(Theme.muted)
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .leading) { _ in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                            .foregroundStyle(Theme.border)
                    }
                }
                .frame(height: 190)

                if !window.products.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(interfaceLanguage.text("Top products"))
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Theme.foreground)
                        ForEach(Array(window.products.prefix(5).enumerated()), id: \.offset) { _, product in
                            HStack {
                                Text(product.name).lineLimit(1).truncationMode(.tail)
                                Spacer()
                                Text(money(expected ? product.expected : product.scheduled))
                                    .fontWeight(.medium)
                            }
                            .font(.system(size: 12))
                            .foregroundStyle(Theme.foreground)
                        }
                    }
                }
                if let pastDue = projections.pastDueSubscriptions, pastDue > 0 {
                    Text(interfaceLanguage.text("Excluded overdue subscriptions: {count}", "count", String(pastDue)))
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.muted)
                }
            }
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.system(size: 17, weight: .bold)).foregroundStyle(Theme.foreground)
            Text(interfaceLanguage.text(label)).font(.system(size: 11)).foregroundStyle(Theme.muted)
        }
    }
}
