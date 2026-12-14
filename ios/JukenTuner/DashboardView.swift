import SwiftUI

struct DashboardView: View {
    @EnvironmentObject private var session: EcuSession

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]
    private let rpmScale = 12000.0

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    rpmCard
                    LazyVGrid(columns: columns, spacing: 12) {
                        tile("TPS", "\(frame?.tpsPercent ?? 0)", "%")
                        tile("AFR", decimal(frame?.afr, 1), "")
                        tile("Suhu Oli", decimal(frame?.engineOilTemp, 1), "°C")
                        tile("Suhu Udara", decimal(frame?.intakeTemp, 1), "°C")
                        tile("Pengapian", decimal(frame?.ignitionTiming, 1), "°")
                        tile("Injector Timing", decimal(frame?.injectorTiming, 0), "")
                        tile("Base Map", decimal(frame?.baseMap, 2), "")
                        tile("Fuel", decimal(frame?.fuelCorrection, 0), "")
                        tile("MAP", "\(frame?.mapPercent ?? 0)", "%")
                        tile("Aki", decimal(frame?.batteryVolt, 1), "V")
                    }
                    if !session.canTalkToEcu {
                        Text("Hubungkan bridge dan ECU dulu di tab Koneksi.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding()
            }
            .navigationTitle("Live Data")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        if session.isLogging {
                            session.stopLogging()
                        } else {
                            session.startLogging()
                        }
                    } label: {
                        Label(session.isLogging ? "Stop rekam" : "Rekam",
                              systemImage: session.isLogging ? "stop.circle.fill" : "record.circle")
                    }
                    .tint(session.isLogging ? .red : .orange)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(session.isLive ? "Stop" : "Mulai") {
                        if session.isLive {
                            session.stopLive()
                        } else {
                            session.startLive()
                        }
                    }
                    .disabled(!session.canTalkToEcu || session.isBusy)
                }
            }
        }
    }

    private var frame: LiveFrame? {
        session.live
    }

    private var rpmCard: some View {
        let rpm = frame?.rpm ?? 0
        return VStack(alignment: .leading, spacing: 8) {
            Text("RPM").font(.caption).foregroundStyle(.secondary)
            Text("\(rpm)")
                .font(.system(size: 56, weight: .bold, design: .rounded))
                .monospacedDigit()
            ProgressView(value: min(Double(rpm), rpmScale), total: rpmScale)
                .tint(rpm > 9000 ? .red : .orange)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color(white: 0.12)))
    }

    private func tile(_ title: String, _ value: String, _ unit: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value)
                    .font(.system(size: 26, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                Text(unit).font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color(white: 0.12)))
    }

    private func decimal(_ value: Double?, _ places: Int) -> String {
        guard let value else { return "-" }
        return String(format: "%.\(places)f", value)
    }
}
