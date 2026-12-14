import SwiftUI

struct MapsView: View {
    @EnvironmentObject private var session: EcuSession

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        session.readMaps(EcuProtocol.allMaps, saveBackup: true)
                    } label: {
                        Label("Baca semua map + simpan backup", systemImage: "square.and.arrow.down.on.square")
                    }
                    .disabled(!session.canTalkToEcu || session.isBusy)
                }

                ForEach(EcuProtocol.allMaps) { spec in
                    Section("\(spec.label) · \(spec.rows)×\(spec.cols)") {
                        if session.readingSpec == spec {
                            ProgressView(value: Double(session.readProgress), total: Double(spec.rows)) {
                                Text("Membaca baris \(session.readProgress)/\(spec.rows)")
                                    .font(.footnote)
                            }
                        } else {
                            Button("Baca dari ECU") {
                                session.readMaps([spec], saveBackup: false)
                            }
                            .disabled(!session.canTalkToEcu || session.isBusy)
                        }
                        if let data = session.maps[spec.id] {
                            NavigationLink {
                                MapGridView(spec: spec, data: data)
                            } label: {
                                Text("Lihat tabel · \(data.readAt.formatted(date: .omitted, time: .shortened))")
                            }
                        }
                    }
                }

                if let error = session.lastError {
                    Section {
                        Text(error).foregroundStyle(.red)
                    }
                }

                Section {
                    Text("Versi ini hanya MEMBACA map. Fitur tulis dibuka setelah format tulis diverifikasi dari rekaman aplikasi resmi BRT.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Map ECU")
        }
    }
}

struct MapGridView: View {
    @EnvironmentObject private var session: EcuSession

    let spec: MapSpec
    let data: MapData

    private let cellWidth: CGFloat = 50
    private let cellHeight: CGFloat = 28
    private let headerWidth: CGFloat = 48

    var body: some View {
        let bounds = valueBounds
        ScrollView([.horizontal, .vertical]) {
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 1) {
                    headerCell("TPS", width: headerWidth)
                    ForEach(0..<spec.cols, id: \.self) { column in
                        headerCell("C\(column)", width: cellWidth)
                    }
                }
                ForEach(Array(data.rows.enumerated()), id: \.offset) { index, row in
                    HStack(spacing: 1) {
                        headerCell("\(EcuProtocol.tpsLabel(row: index))%", width: headerWidth)
                        ForEach(Array(row.enumerated()), id: \.offset) { _, value in
                            Text(spec.format(value))
                                .font(.system(size: 11, weight: .medium, design: .monospaced))
                                .foregroundStyle(.black)
                                .frame(width: cellWidth, height: cellHeight)
                                .background(color(for: value, in: bounds))
                        }
                    }
                }
            }
            .padding(8)
        }
        .navigationTitle(spec.label)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ShareLink(item: session.csv(for: spec, data: data)) {
                Image(systemName: "square.and.arrow.up")
            }
        }
    }

    private var valueBounds: ClosedRange<Double> {
        let values = data.rows.flatMap { $0 }
        guard let low = values.min(), let high = values.max(), high > low else { return 0...1 }
        return low...high
    }

    private func headerCell(_ text: String, width: CGFloat) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .semibold, design: .monospaced))
            .foregroundStyle(.secondary)
            .frame(width: width, height: cellHeight)
            .background(Color(white: 0.15))
    }

    private func color(for value: Double, in bounds: ClosedRange<Double>) -> Color {
        let span = bounds.upperBound - bounds.lowerBound
        let ratio = span > 0 ? (value - bounds.lowerBound) / span : 0
        return Color(hue: 0.66 * (1 - ratio), saturation: 0.55, brightness: 0.95)
    }
}
