import SwiftUI

enum Theme {
    static let bg = Color(hex: 0x0A1020)
    static let bg2 = Color(hex: 0x0E1630)
    static let card = Color(hex: 0x131C38)
    static let card2 = Color(hex: 0x1A2446)
    static let border = Color.white.opacity(0.07)
    static let text = Color(hex: 0xE8ECF7)
    static let text2 = Color(hex: 0x9AA6C3)
    static let text3 = Color(hex: 0x66728F)
    static let accent = Color(hex: 0x4F7CFF)
    static let accent2 = Color(hex: 0x8B5CF6)
    static let green = Color(hex: 0x22C55E)
    static let orange = Color(hex: 0xF59E0B)
    static let red = Color(hex: 0xEF4444)
    static let cyan = Color(hex: 0x22D3EE)
    static let yellow = Color(hex: 0xEAB308)
    static let gray = Color(hex: 0x7C8799)
    static let pink = Color(hex: 0xEC4899)

    static let palette: [Color] = [accent, accent2, green, orange, pink, cyan, Color(hex: 0xA3E635), Color(hex: 0xF43F5E), Color(hex: 0x14B8A6), Color(hex: 0x6366F1)]

    static func color(for key: String) -> Color {
        guard !key.isEmpty else { return gray }
        var h: UInt32 = 2166136261
        for b in key.utf8 { h = (h ^ UInt32(b)) &* 16777619 }
        return palette[Int(h % UInt32(palette.count))]
    }

    static var background: some View {
        LinearGradient(colors: [bg, bg2], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: 1)
    }
}

// Статус номера на АТС
enum LineState {
    case online, talking, busy, ringing, offline, unknown

    init(_ s: String?) {
        switch (s ?? "").lowercased() {
        case "idle": self = .online
        case "inuse": self = .talking
        case "busy": self = .busy
        case "ringing": self = .ringing
        case "unavailable": self = .offline
        default: self = .unknown
        }
    }

    var title: String {
        switch self {
        case .online: return "В сети"
        case .talking: return "Разговаривает"
        case .busy: return "Занят"
        case .ringing: return "Звонит"
        case .offline: return "Не в сети"
        case .unknown: return ""
        }
    }

    var color: Color {
        switch self {
        case .online: return Theme.green
        case .talking: return Theme.orange
        case .busy: return Theme.red
        case .ringing: return Theme.cyan
        case .offline: return Theme.gray
        case .unknown: return Theme.text3
        }
    }
}

struct Card<Content: View>: View {
    var padding: CGFloat = 14
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Theme.card))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Theme.border, lineWidth: 1))
    }
}

struct Avatar: View {
    let name: String
    let colorKey: String
    var size: CGFloat = 44
    var state: LineState = .unknown

    var initials: String {
        let parts = name.split(separator: " ").filter { !$0.isEmpty }
        let s = parts.prefix(2).compactMap { $0.first }.map { String($0) }.joined()
        return s.isEmpty ? "?" : s.uppercased()
    }

    var body: some View {
        let c = Theme.color(for: colorKey)
        ZStack(alignment: .bottomTrailing) {
            Circle()
                .fill(LinearGradient(colors: [c, c.opacity(0.55)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: size, height: size)
                .overlay(Text(initials).font(.system(size: size * 0.36, weight: .bold, design: .rounded)).foregroundStyle(.white))
            if state != .unknown {
                Circle()
                    .fill(state.color)
                    .frame(width: size * 0.3, height: size * 0.3)
                    .overlay(Circle().stroke(Theme.card, lineWidth: max(2, size * 0.06)))
                    .offset(x: 1, y: 1)
            }
        }
    }
}

struct Chip: View {
    let title: String
    var count: Int? = nil
    var color: Color = Theme.accent
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text(title).lineLimit(1)
                if let count = count {
                    Text("\(count)")
                        .font(.caption2.weight(.bold))
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(Capsule().fill(selected ? Color.white.opacity(0.25) : Theme.card2))
                }
            }
            .font(.subheadline.weight(selected ? .semibold : .regular))
            .foregroundStyle(selected ? Color.white : Theme.text2)
            .padding(.horizontal, 14).padding(.vertical, 8)
            .background(
                Capsule().fill(selected
                    ? AnyShapeStyle(LinearGradient(colors: [color, color.opacity(0.7)], startPoint: .leading, endPoint: .trailing))
                    : AnyShapeStyle(Theme.card))
            )
            .overlay(Capsule().stroke(selected ? Color.clear : Theme.border, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}
