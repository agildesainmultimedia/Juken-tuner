import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

enum Palette {
    static let asphalt = Color(hex: 0x14171C)
    static let carbon = Color(hex: 0x1D2229)
    static let steel = Color(hex: 0x2E353F)
    static let fog = Color(hex: 0x8C95A3)
    static let bone = Color(hex: 0xECE7DC)
    static let ignition = Color(hex: 0xFF6A1A)
    static let coolant = Color(hex: 0x3CC6B8)
    static let redline = Color(hex: 0xF0353F)
}

enum DashFont {
    static func numeral(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight).width(.condensed)
    }

    static func title(_ size: CGFloat) -> Font {
        .system(size: size, weight: .heavy).width(.compressed)
    }

    static let label = Font.system(size: 13, weight: .medium)
    static let body = Font.system(size: 15, weight: .regular)
}

enum HeatScale {
    private static let stops: [(Double, Double, Double)] = [
        (0.24, 0.78, 0.72),
        (0.93, 0.91, 0.86),
        (1.00, 0.42, 0.10),
        (0.94, 0.21, 0.25)
    ]

    static func color(_ ratio: Double) -> Color {
        let clamped = min(1, max(0, ratio))
        let position = clamped * Double(stops.count - 1)
        let index = min(Int(position), stops.count - 2)
        let fraction = position - Double(index)
        let a = stops[index]
        let b = stops[index + 1]
        return Color(
            red: a.0 + (b.0 - a.0) * fraction,
            green: a.1 + (b.1 - a.1) * fraction,
            blue: a.2 + (b.2 - a.2) * fraction
        )
    }
}

struct DashButtonStyle: ButtonStyle {
    enum Kind {
        case primary
        case secondary
        case danger
    }

    var kind: Kind = .primary

    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 16, weight: .semibold))
            .frame(maxWidth: .infinity, minHeight: 52)
            .padding(.horizontal, 12)
            .foregroundStyle(foreground)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(background))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(border, lineWidth: 1))
            .opacity(isEnabled ? (configuration.isPressed ? 0.7 : 1) : 0.35)
    }

    private var background: Color {
        switch kind {
        case .primary: return Palette.ignition
        case .secondary, .danger: return Palette.carbon
        }
    }

    private var foreground: Color {
        switch kind {
        case .primary: return Palette.asphalt
        case .secondary: return Palette.bone
        case .danger: return Palette.redline
        }
    }

    private var border: Color {
        switch kind {
        case .primary: return .clear
        case .secondary: return Palette.steel
        case .danger: return Palette.redline.opacity(0.5)
        }
    }
}

struct StatusDot: View {
    let on: Bool
    var color: Color = Palette.coolant

    var body: some View {
        Circle()
            .fill(on ? color : Palette.steel)
            .frame(width: 8, height: 8)
    }
}

struct SignalBars: View {
    let rssi: Int

    var body: some View {
        let level = rssi > -60 ? 4 : rssi > -70 ? 3 : rssi > -80 ? 2 : 1
        HStack(alignment: .bottom, spacing: 2) {
            ForEach(0..<4, id: \.self) { index in
                RoundedRectangle(cornerRadius: 1)
                    .fill(index < level ? Palette.coolant : Palette.steel)
                    .frame(width: 4, height: CGFloat(6 + index * 4))
            }
        }
    }
}

struct ScreenHeader<Trailing: View>: View {
    let title: String
    let subtitle: String
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(DashFont.title(42))
                    .foregroundStyle(Palette.bone)
                Text(subtitle)
                    .font(DashFont.label)
                    .foregroundStyle(Palette.fog)
                    .lineLimit(2)
            }
            Spacer(minLength: 12)
            trailing
        }
    }
}

extension ScreenHeader where Trailing == EmptyView {
    init(title: String, subtitle: String) {
        self.init(title: title, subtitle: subtitle) { EmptyView() }
    }
}

struct Panel<Content: View>: View {
    var padding: CGFloat = 16
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Palette.carbon))
    }
}
