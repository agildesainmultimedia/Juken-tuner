import SwiftUI

struct DashboardView: View {
    @EnvironmentObject private var session: EcuSession
    @State private var peakRpm = 0

    private let maxRpm = 12000.0
    private let redlineRpm = 9500.0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                ScreenHeader(title: "Live", subtitle: session.identity.isEmpty ? "ECU belum terhubung" : session.identity) {
                    HStack(spacing: 6) {
                        StatusDot(on: session.isLive)
                        Text(session.isLive ? "Streaming" : "Diam")
                            .font(DashFont.label)
                            .foregroundStyle(session.isLive ? Palette.coolant : Palette.fog)
                    }
                }

                RpmSweep(rpm: rpm, maxRpm: maxRpm, redlineRpm: redlineRpm)
                    .frame(maxWidth: 360)
                    .frame(maxWidth: .infinity)

                peakRow
                primaryReadouts
                secondaryStrips
                controls
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 32)
        }
        .background(Palette.asphalt.ignoresSafeArea())
        .onChange(of: rpm) { value in
            if value > peakRpm {
                peakRpm = value
            }
        }
    }

    private var frame: LiveFrame? {
        session.live
    }

    private var rpm: Int {
        frame?.rpm ?? 0
    }

    private var peakRow: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("Puncak")
                .font(DashFont.label)
                .foregroundStyle(Palette.fog)
            Text("\(peakRpm) rpm")
                .font(DashFont.numeral(20, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(Double(peakRpm) >= redlineRpm ? Palette.redline : Palette.bone)
            Spacer()
            Button("Reset") { peakRpm = 0 }
                .font(DashFont.label)
                .foregroundStyle(Palette.ignition)
                .disabled(peakRpm == 0)
        }
    }

    private var primaryReadouts: some View {
        let tps = frame?.tpsPercent ?? 0
        let afr = frame?.afr ?? 0
        let ignition = frame?.ignitionTiming ?? 0
        return HStack(spacing: 0) {
            Readout(title: "Bukaan gas", value: "\(tps)", unit: "%", fraction: Double(tps) / 100, tint: Palette.ignition)
            readoutDivider
            Readout(title: "AFR", value: decimal(frame?.afr, 1), unit: "", fraction: (afr - 10) / 10, tint: afr > 15 ? Palette.redline : Palette.ignition)
            readoutDivider
            Readout(title: "Pengapian", value: decimal(frame?.ignitionTiming, 1), unit: "°", fraction: (ignition + 10) / 60, tint: Palette.coolant)
        }
        .padding(.vertical, 16)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Palette.carbon))
    }

    private var readoutDivider: some View {
        Rectangle()
            .fill(Palette.steel)
            .frame(width: 1, height: 64)
    }

    private var secondaryStrips: some View {
        let oil = frame?.engineOilTemp
        let battery = frame?.batteryVolt
        let strips = [
            Strip(title: "Suhu oli", value: decimal(oil, 0) + "°C", tint: (oil ?? 0) >= 110 ? Palette.redline : Palette.bone),
            Strip(title: "Suhu udara", value: decimal(frame?.intakeTemp, 0) + "°C", tint: Palette.bone),
            Strip(title: "Aki", value: decimal(battery, 1) + " V", tint: battery.map { $0 > 0 && $0 < 12 } == true ? Palette.ignition : Palette.bone),
            Strip(title: "MAP", value: "\(frame?.mapPercent ?? 0)%", tint: Palette.bone),
            Strip(title: "Injector timing", value: decimal(frame?.injectorTiming, 0), tint: Palette.bone),
            Strip(title: "Base map", value: decimal(frame?.baseMap, 2), tint: Palette.bone),
            Strip(title: "Koreksi fuel", value: decimal(frame?.fuelCorrection, 0), tint: Palette.bone),
            Strip(title: "Core", value: frame?.core ?? "-", tint: Palette.bone)
        ]
        return LazyVGrid(columns: [GridItem(.flexible(), spacing: 0), GridItem(.flexible(), spacing: 0)], spacing: 0) {
            ForEach(strips) { strip in
                HStack {
                    Text(strip.title)
                        .font(DashFont.label)
                        .foregroundStyle(Palette.fog)
                    Spacer(minLength: 6)
                    Text(strip.value)
                        .font(DashFont.numeral(20, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(strip.tint)
                }
                .padding(.vertical, 13)
                .padding(.horizontal, 14)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(Palette.steel).frame(height: 1)
                }
            }
        }
        .background(Palette.carbon)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Button {
                    if session.isLive {
                        session.stopLive()
                    } else {
                        session.startLive()
                    }
                } label: {
                    Label(session.isLive ? "Stop live" : "Mulai live", systemImage: session.isLive ? "pause.fill" : "play.fill")
                }
                .buttonStyle(DashButtonStyle(kind: session.isLive ? .secondary : .primary))
                .disabled(!session.canTalkToEcu || session.isBusy)

                Button {
                    if session.isLogging {
                        session.stopLogging()
                    } else {
                        session.startLogging()
                    }
                } label: {
                    Label(session.isLogging ? "Stop rekam" : "Rekam", systemImage: session.isLogging ? "stop.fill" : "record.circle")
                }
                .buttonStyle(DashButtonStyle(kind: session.isLogging ? .danger : .secondary))
                .disabled(!session.canTalkToEcu && !session.isLogging)
            }
            if !session.canTalkToEcu {
                Text("Hubungkan bridge dan ECU di tab Koneksi untuk melihat data.")
                    .font(DashFont.label)
                    .foregroundStyle(Palette.fog)
            }
        }
    }

    private func decimal(_ value: Double?, _ places: Int) -> String {
        guard let value else { return "-" }
        return String(format: "%.\(places)f", value)
    }
}

private struct Strip: Identifiable {
    let title: String
    let value: String
    let tint: Color

    var id: String { title }
}

private struct Readout: View {
    let title: String
    let value: String
    let unit: String
    let fraction: Double
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(DashFont.label)
                .foregroundStyle(Palette.fog)
                .lineLimit(1)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value)
                    .font(DashFont.numeral(34))
                    .monospacedDigit()
                    .foregroundStyle(Palette.bone)
                Text(unit)
                    .font(DashFont.label)
                    .foregroundStyle(Palette.fog)
            }
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Palette.steel)
                    Capsule()
                        .fill(tint)
                        .frame(width: proxy.size.width * min(1, max(0, fraction)))
                }
            }
            .frame(height: 4)
            .animation(.easeOut(duration: 0.15), value: fraction)
        }
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct RpmSweep: View {
    let rpm: Int
    let maxRpm: Double
    let redlineRpm: Double

    private let segments = 48
    private let startDegrees = 135.0
    private let sweepDegrees = 270.0

    var body: some View {
        ZStack {
            Canvas { context, size in
                let side = min(size.width, size.height)
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let outer = side / 2 - 4
                let inner = outer - side * 0.1
                let perSegment = sweepDegrees / Double(segments)
                let gap = 1.4
                let lit = Double(rpm) / maxRpm * Double(segments)

                for index in 0..<segments {
                    let a0 = radians(startDegrees + Double(index) * perSegment + gap / 2)
                    let a1 = radians(startDegrees + Double(index + 1) * perSegment - gap / 2)
                    var path = Path()
                    path.move(to: point(center, outer, a0))
                    path.addLine(to: point(center, outer, a1))
                    path.addLine(to: point(center, inner, a1))
                    path.addLine(to: point(center, inner, a0))
                    path.closeSubpath()
                    let segmentRpm = Double(index) / Double(segments) * maxRpm
                    let zone: Color
                    if segmentRpm >= redlineRpm {
                        zone = Palette.redline
                    } else if segmentRpm >= redlineRpm * 0.75 {
                        zone = Palette.ignition
                    } else {
                        zone = Palette.coolant
                    }
                    context.fill(path, with: .color(Double(index) < lit ? zone : Palette.steel))
                }

                let labelRadius = inner - side * 0.07
                for thousand in stride(from: 0, through: Int(maxRpm / 1000), by: 2) {
                    let ratio = Double(thousand * 1000) / maxRpm
                    let angle = radians(startDegrees + ratio * sweepDegrees)
                    let isRed = Double(thousand * 1000) >= redlineRpm
                    let label = Text("\(thousand)")
                        .font(DashFont.numeral(14, weight: .semibold))
                        .foregroundColor(isRed ? Palette.redline : Palette.fog)
                    context.draw(label, at: point(center, labelRadius, angle), anchor: .center)
                }
            }

            VStack(spacing: 0) {
                Text("\(rpm)")
                    .font(DashFont.numeral(68))
                    .monospacedDigit()
                    .foregroundStyle(Double(rpm) >= redlineRpm ? Palette.redline : Palette.bone)
                Text("rpm, skala ×1000")
                    .font(DashFont.label)
                    .foregroundStyle(Palette.fog)
            }
            .offset(y: 8)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Putaran mesin \(rpm) rpm")
    }

    private func radians(_ degrees: Double) -> Double {
        degrees * .pi / 180
    }

    private func point(_ center: CGPoint, _ radius: CGFloat, _ angle: Double) -> CGPoint {
        CGPoint(x: center.x + radius * CGFloat(cos(angle)), y: center.y + radius * CGFloat(sin(angle)))
    }
}
