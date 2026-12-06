import Charts
import SwiftUI

/// One dashboard stat card: Sales Overview (bar chart) or Recent Transactions (table).
struct StatWidgetCard: View {
    @Environment(\.salesLanguage) private var interfaceLanguage
    let widget: StatWidget
    @StateObject private var rangeBox = Box(StatRange.today)
    private var range: StatRange { rangeBox.value }

    private var data: StatRangeData? { widget.data(for: range) ?? widget.ranges.values.first }

    var body: some View {
        CardContainer {
            HStack(spacing: 8) {
                Text(interfaceLanguage.text(widget.title))
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.foreground)
                OutlineBadge(text: interfaceLanguage.text(widget.sourceLabel))
                Spacer(minLength: 8)
                Text(widget.appName)
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
            }
        } content: {
            VStack(alignment: .leading, spacing: 14) {
                if widget.showRangeControls != false {
                    PillPicker(
                        options: StatRange.allCases.map { ($0, interfaceLanguage.text($0.label)) },
                        selection: $rangeBox.value
                    )
                }
                if widget.showSummary != false, let summary = data?.summary, !summary.isEmpty {
                    SummaryGrid(items: summary)
                }
                if widget.kind == "table" {
                    if let table = data?.table {
                        TransactionsTable(table: table)
                    }
                } else {
                    SalesBarChart(points: data?.series ?? [], seriesLabel: interfaceLanguage.text(widget.seriesLabel), area: widget.kind == "area")
                }
            }
        }
    }
}

struct SummaryGrid: View {
    @Environment(\.salesLanguage) private var interfaceLanguage
    let items: [StatSummary]

    private func displayValue(_ item: StatSummary) -> String {
        guard ["Revenue", "Net / Profit", "Profit", "Your Net"].contains(item.label) else { return item.value }
        let amount = CombinedStats.parseAmount(item.value)
        return amount.formatted(.currency(code: "USD").locale(interfaceLanguage.formattingLocale))
    }

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), alignment: .leading), count: 4), alignment: .leading, spacing: 10) {
            ForEach(items, id: \.label) { item in
                VStack(alignment: .leading, spacing: 2) {
                    Text(displayValue(item))
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(Theme.foreground)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Text(interfaceLanguage.text(item.label))
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.muted)
                        .lineLimit(1)
                }
            }
        }
    }
}

struct SalesBarChart: View {
    @Environment(\.salesLanguage) private var interfaceLanguage

    let points: [StatPoint]
    let seriesLabel: String
    var area = false
    @StateObject private var selectedBox = Box<String?>(nil)
    private var selected: String? { selectedBox.value }

    var body: some View {
        Chart {
            ForEach(Array(points.enumerated()), id: \.offset) { _, point in
                if area {
                    AreaMark(x: .value(interfaceLanguage.text("Period"), point.label), y: .value(seriesLabel, point.value))
                        .foregroundStyle(Theme.salesPink.opacity(0.15))
                    LineMark(x: .value(interfaceLanguage.text("Period"), point.label), y: .value(seriesLabel, point.value))
                        .foregroundStyle(Theme.salesPink)
                } else {
                    BarMark(x: .value(interfaceLanguage.text("Period"), point.label), y: .value(seriesLabel, point.value))
                        .foregroundStyle(Theme.salesPink)
                        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 4, topTrailingRadius: 4))
                        .opacity(selected == nil || selected == point.label ? 1 : 0.55)
                }
            }
            if let selected, let point = points.first(where: { $0.label == selected }) {
                RuleMark(x: .value(interfaceLanguage.text("Period"), selected))
                    .foregroundStyle(.clear)
                    .annotation(position: .top, overflowResolution: .init(x: .fit, y: .disabled)) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(point.label).font(.system(size: 10, weight: .semibold))
                            Text("\(seriesLabel): \(point.value.formatted(.currency(code: "USD").locale(interfaceLanguage.formattingLocale)))")
                                .font(.system(size: 10))
                        }
                        .padding(6)
                        .background(RoundedRectangle(cornerRadius: 6).fill(.white))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Theme.border))
                        .foregroundStyle(Theme.foreground)
                    }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading) { _ in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    .foregroundStyle(Theme.border)
            }
        }
        .chartXAxis {
            AxisMarks { _ in
                AxisValueLabel()
                    .font(.system(size: 10))
                    .foregroundStyle(Theme.muted)
            }
        }
        .chartXSelection(value: $selectedBox.value)
        .frame(height: 170)
        .overlay {
            if points.isEmpty {
                Text(interfaceLanguage.text("No sales in this period."))
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.muted)
            }
        }
    }
}

struct TransactionsTable: View {
    @Environment(\.salesLanguage) private var interfaceLanguage
    let table: StatTable

    private func displayDate(_ row: StatTableRow) -> String {
        guard table.primaryHeader == "When" else { return row.name }
        guard let milliseconds = row.sortKey, milliseconds > 0 else {
            return row.name == "Date unavailable" ? interfaceLanguage.text(row.name) : row.name
        }
        let date = Date(timeIntervalSince1970: milliseconds / 1000)
        return date.formatted(.dateTime.year().month(.abbreviated).day().hour().minute().timeZone(.specificName(.short)).locale(interfaceLanguage.formattingLocale))
    }

    private func displayValue(_ value: String, column: Int) -> String {
        guard table.headers.indices.contains(column) else { return value }
        switch table.headers[column] {
        case "Status", "Type":
            return value.components(separatedBy: " · ").map { interfaceLanguage.text($0) }.joined(separator: " · ")
        case "Amount":
            for label in ["Plan amount", "Attempted amount"] where value.hasPrefix(label + ":") {
                return interfaceLanguage.text(label) + value.dropFirst(label.count)
            }
            return value
        default:
            return value
        }
    }

    /// The "When" column gets a fixed width; the rest share what is left.
    private var whenWidth: CGFloat { table.headers.count > 4 ? 150 : 178 }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                cell(interfaceLanguage.text(table.primaryHeader), column: 0, weight: .medium)
                ForEach(Array(table.headers.enumerated()), id: \.offset) { index, header in
                    cell(interfaceLanguage.text(header), column: index + 1, weight: .medium)
                }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 7)
            Rectangle().fill(Theme.border).frame(height: 1)

            if table.rows.isEmpty {
                Text(interfaceLanguage.text(table.emptyLabel))
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity, minHeight: 90)
            } else {
                ForEach(table.rows) { row in
                    HStack(spacing: 6) {
                        cell(displayDate(row), column: 0, weight: .medium)
                        ForEach(Array(row.cells.enumerated()), id: \.offset) { index, value in
                            cell(displayValue(value, column: index), column: index + 1, weight: .regular)
                        }
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 8)
                    .background(Theme.rowTone(row.tone))
                    Rectangle().fill(Theme.border.opacity(0.7)).frame(height: 1)
                }
            }
        }
    }

    @ViewBuilder
    private func cell(_ text: String, column: Int, weight: Font.Weight) -> some View {
        let label = Text(text)
            .font(.system(size: 11.5, weight: weight))
            .foregroundStyle(Theme.foreground)
            .lineLimit(1)
            .truncationMode(.tail)
            .help(text)
        if column == 0 {
            label.frame(width: whenWidth, alignment: .leading)
        } else {
            label.frame(maxWidth: .infinity, alignment: .trailing)
        }
    }
}
