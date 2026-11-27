import SwiftUI

/// Colors from the Scale Plus dashboard's light theme (src/app/globals.css).
enum Theme {
    static let background = Color(hex: 0xF7F7F3)
    static let card = Color.white
    static let foreground = Color(hex: 0x050505)
    static let muted = Color(hex: 0x64645F)
    static let border = Color(hex: 0xE7E7E2)
    static let accent = Color(hex: 0xECEAE2)
    static let olive = Color(hex: 0x7F934E)
    static let salesPink = Color(hex: 0xE331B6)

    static func rowTone(_ tone: RowTone?) -> Color {
        switch tone ?? .neutral {
        case .neutral: return .clear
        case .info: return Color(hex: 0xEFF6FF).opacity(0.75)
        case .success: return Color(hex: 0xECFDF5).opacity(0.75)
        case .warning: return Color(hex: 0xFFFBEB).opacity(0.9)
        case .danger: return Color(hex: 0xFFF1F2).opacity(0.9)
        }
    }

    static func category(_ category: ProjectionCategory) -> Color {
        switch category {
        case .monthly: return Color(hex: 0x2F421E)
        case .quarterly: return Color(hex: 0x4B7A2B)
        case .annual: return Color(hex: 0x629637)
        case .paymentPlan: return Color(hex: 0xA5C96F)
        case .other: return Color(hex: 0xDCEEB1)
        }
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: 1
        )
    }
}

/// The black/white pill toggles the dashboard uses for ranges and tabs.
struct PillPicker<Value: Hashable>: View {
    let options: [(value: Value, label: String)]
    @Binding var selection: Value
    var bordered = false

    var body: some View {
        HStack(spacing: 4) {
            ForEach(options, id: \.value) { option in
                let active = option.value == selection
                Button {
                    selection = option.value
                } label: {
                    Text(option.label)
                        .font(.system(size: 12, weight: active ? .semibold : .medium))
                        .foregroundStyle(active ? Color.white : Theme.foreground)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(
                            RoundedRectangle(cornerRadius: 7)
                                .fill(active ? Theme.foreground : Color.white)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 7)
                                .stroke(active ? Color.clear : Theme.border, lineWidth: 1)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }
}

struct CardContainer<Header: View, Content: View>: View {
    @ViewBuilder var header: Header
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            Rectangle().fill(Theme.border).frame(height: 1)
            content
                .padding(16)
        }
        .background(RoundedRectangle(cornerRadius: 12).fill(Theme.card))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.border, lineWidth: 1))
        .shadow(color: .black.opacity(0.03), radius: 2, y: 1)
    }
}

struct OutlineBadge: View {
    let text: String

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 9.5, weight: .medium))
            .tracking(0.4)
            .foregroundStyle(Theme.muted)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .overlay(Capsule().stroke(Theme.border, lineWidth: 1))
    }
}

/// Local view state without the `@State` macro, so the app builds with the
/// Command Line Tools alone (they do not ship the SwiftUI macro plugin).
final class Box<Value>: ObservableObject {
    @Published var value: Value
    init(_ value: Value) { self.value = value }
}
