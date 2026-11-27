import Foundation

// Combined ScalePay + Groove.cm reporting, built from the two widget sets.
// A port of src/lib/data/combined-stats-model.ts in the dashboard, so the
// numbers match what the dashboard shows for "Combined".

enum CombinedStats {
    static let scaleGgName = "ScalePay"
    static let grooveName = "Groove.cm"
    static let transactionLimit = 12

    struct Totals {
        var revenue = 0.0
        var orders = 0.0
        var net = 0.0
        var refunds = 0.0
    }

    /// "$1,234.50" → 1234.5; "12+3" (sales + rebills) → 15.
    static func parseAmount(_ value: String?) -> Double {
        guard let value, !value.isEmpty else { return 0 }
        return value.split(separator: "+").reduce(0) { total, part in
            let cleaned = part.filter { "0123456789.-".contains($0) }
            return total + (Double(cleaned) ?? 0)
        }
    }

    static func summaryValue(_ data: StatRangeData?, _ label: String) -> Double {
        parseAmount(data?.summary.first { $0.label == label }?.value)
    }

    static func scaleGgTotals(_ data: StatRangeData?) -> Totals {
        Totals(
            revenue: summaryValue(data, "Revenue"),
            orders: summaryValue(data, "Orders"),
            net: summaryValue(data, "Your Net"),
            refunds: summaryValue(data, "Refunds")
        )
    }

    static func grooveTotals(_ data: StatRangeData?) -> Totals {
        Totals(
            revenue: summaryValue(data, "Revenue"),
            orders: summaryValue(data, "Sales + Rebills"),
            net: summaryValue(data, "Profit"),
            refunds: summaryValue(data, "Refunds")
        )
    }

    static func money(_ value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = "USD"
        formatter.locale = Locale(identifier: "en_US")
        return formatter.string(from: NSNumber(value: value)) ?? "$0.00"
    }

    static func count(_ value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = Locale(identifier: "en_US")
        return formatter.string(from: NSNumber(value: value)) ?? "0"
    }

    static func series(
        scaleGg: StatRangeData?, groove: StatRangeData?, scaleTotals: Totals, grooveTotals: Totals,
        hasScaleGg: Bool, hasGroove: Bool
    ) -> [StatPoint] {
        let left = scaleGg?.series ?? []
        let right = groove?.series ?? []
        if hasScaleGg && !hasGroove { return left.map { StatPoint(label: $0.label, value: $0.value) } }
        if hasGroove && !hasScaleGg { return right.map { StatPoint(label: $0.label, value: $0.value) } }
        if left.count > 1 && left.count == right.count {
            return zip(left, right).map { StatPoint(label: $0.label, value: $0.value + $1.value) }
        }
        return [
            StatPoint(label: scaleGgName, value: scaleTotals.revenue),
            StatPoint(label: grooveName, value: grooveTotals.revenue),
        ]
    }

    static func build(scaleGg: [StatWidget]?, groove: [StatWidget]?) -> [StatWidget] {
        let scaleSales = scaleGg?.first { $0.id == "scalegg-sales" }
        let grooveSales = groove?.first { $0.id == "groove-sales" }
        let scaleLatest = scaleGg?.first { $0.id == "scalegg-latest-sales" }
        let grooveRecent = groove?.first { $0.id == "groove-recent-transactions" }
        let included = [scaleGg != nil ? scaleGgName : nil, groove != nil ? grooveName : nil]
            .compactMap { $0 }
            .joined(separator: " + ")

        var salesRanges: [String: StatRangeData] = [:]
        for range in StatRange.allCases {
            let left = scaleSales?.data(for: range)
            let right = grooveSales?.data(for: range)
            let a = scaleGgTotals(left)
            let b = grooveTotals(right)
            salesRanges[range.rawValue] = StatRangeData(
                summary: [
                    StatSummary(label: "Revenue", value: money(a.revenue + b.revenue), positive: true),
                    StatSummary(label: "Orders", value: count(a.orders + b.orders)),
                    StatSummary(label: "Net / Profit", value: money(a.net + b.net), positive: true),
                    StatSummary(label: "Refunds", value: count(a.refunds + b.refunds)),
                ],
                series: series(
                    scaleGg: left, groove: right, scaleTotals: a, grooveTotals: b,
                    hasScaleGg: scaleGg != nil, hasGroove: groove != nil
                ),
                table: nil
            )
        }

        // ScalePay rows are [customer, campaign, amount, net, status];
        // Groove.cm rows are [customer, product, amount, status].
        func cell(_ row: StatTableRow, _ index: Int) -> String {
            index < row.cells.count ? row.cells[index] : ""
        }
        let scaleRows = (scaleLatest?.data(for: .last30)?.table?.rows ?? []).map { row in
            StatTableRow(
                id: "\(scaleGgName):\(row.id)", name: row.name,
                cells: [scaleGgName, cell(row, 0), cell(row, 1), cell(row, 2), cell(row, 4)],
                tone: row.tone, sortKey: row.sortKey
            )
        }
        let grooveRows = (grooveRecent?.data(for: .last30)?.table?.rows ?? []).map { row in
            StatTableRow(
                id: "\(grooveName):\(row.id)", name: row.name,
                cells: [grooveName] + Array(row.cells.prefix(4)),
                tone: row.tone, sortKey: row.sortKey
            )
        }
        let rows = (scaleRows + grooveRows)
            .sorted { ($0.sortKey ?? 0) > ($1.sortKey ?? 0) }
            .prefix(transactionLimit)
        let transactionData = StatRangeData(
            summary: [],
            series: [],
            table: StatTable(
                primaryHeader: "When",
                headers: ["Source", "Customer", "Product", "Amount", "Status"],
                rows: Array(rows),
                emptyLabel: "No transactions in the past 30 days."
            )
        )

        return [
            StatWidget(
                id: "combined-sales", title: "Combined Sales", appName: included,
                sourceLabel: "Live sales", kind: "bar", seriesLabel: "Revenue",
                secondaryLabel: nil, showRangeControls: nil, showSummary: nil, ranges: salesRanges
            ),
            StatWidget(
                id: "combined-transactions", title: "Combined Transactions", appName: included,
                sourceLabel: "Past 30 days", kind: "table", seriesLabel: "Transactions",
                secondaryLabel: nil, showRangeControls: false, showSummary: false,
                ranges: Dictionary(uniqueKeysWithValues: StatRange.allCases.map { ($0.rawValue, transactionData) })
            ),
        ]
    }

    /// Today's revenue as text, for the optional menu bar title.
    static func todayRevenue(in widgets: [StatWidget]) -> String? {
        let sales = widgets.first { $0.kind != "table" && $0.showSummary != false }
        return sales?.data(for: .today)?.summary.first { $0.label == "Revenue" }?.value
    }
}
