import SwiftUI

struct MapsView: View {
    @EnvironmentObject private var session: EcuSession

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    ScreenHeader(title: "Map", subtitle: "Versi ini hanya membaca. Menulis ke ECU belum dibuka.")

                    Button {
                        session.readMaps(EcuProtocol.allMaps, saveBackup: true)
                    } label: {
                        Label("Baca semua map dan simpan backup", systemImage: "square.and.arrow.down")
                    }
                    .buttonStyle(DashButtonStyle(kind: .primary))
                    .disabled(!session.canTalkToEcu || session.isBusy)

                    if let error = session.lastError {
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(Palette.redline)
                            Text(error)
                                .font(DashFont.body)
                                .foregroundStyle(Palette.bone)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Palette.redline.opacity(0.6), lineWidth: 1))
                    }

                    VStack(spacing: 12) {
                        ForEach(EcuProtocol.allMaps) { spec in
                            MapCard(spec: spec)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 32)
            }
            .background(Palette.asphalt.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
        }
    }
}

private struct MapCard: View {
    @EnvironmentObject private var session: EcuSession
    let spec: MapSpec

    var body: some View {
        let data = session.maps[spec.id]
        let reading = session.readingSpec == spec
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(spec.label)
                        .font(.system(size: 19, weight: .bold))
                        .foregroundStyle(Palette.bone)
                    Text("\(spec.rows) baris bukaan gas, \(spec.cols) kolom rpm")
                        .font(DashFont.label)
                        .foregroundStyle(Palette.fog)
                }
                Spacer()
                if let data {
                    Text(data.readAt, style: .time)
                        .font(DashFont.label)
                        .foregroundStyle(Palette.coolant)
                }
            }

            if let data {
                NavigationLink {
                    MapGridView(spec: spec, data: data)
                } label: {
                    HeatThumbnail(rows: data.rows)
                        .frame(height: 84)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
            } else if !reading {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(Palette.steel, style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    .frame(height: 84)
                    .overlay(
                        Text("Belum dibaca dari ECU")
                            .font(DashFont.label)
                            .foregroundStyle(Palette.fog)
                    )
            }

            if reading {
                VStack(alignment: .leading, spacing: 6) {
                    ProgressView(value: Double(session.readProgress), total: Double(spec.rows))
                        .tint(Palette.ignition)
                    Text("Membaca baris \(session.readProgress) dari \(spec.rows)")
                        .font(DashFont.label)
                        .foregroundStyle(Palette.fog)
                }
            } else {
                HStack(spacing: 10) {
                    Button(data == nil ? "Baca dari ECU" : "Baca ulang") {
                        session.readMaps([spec], saveBackup: false)
                    }
                    .buttonStyle(DashButtonStyle(kind: .secondary))
                    .disabled(!session.canTalkToEcu || session.isBusy)

                    if let data {
                        NavigationLink {
                            MapGridView(spec: spec, data: data)
                        } label: {
                            Text("Buka tabel")
                        }
                        .buttonStyle(DashButtonStyle(kind: .secondary))
                    }
                }
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Palette.carbon))
    }
}

private struct HeatThumbnail: View {
    let rows: [[Double]]

    var body: some View {
        Canvas { context, size in
            let values = rows.flatMap { $0 }
            let columnCount = rows.map { $0.count }.max() ?? 0
            guard let low = values.min(), let high = values.max(), !rows.isEmpty, columnCount > 0 else { return }
            let span = high - low
            let width = size.width / CGFloat(columnCount)
            let height = size.height / CGFloat(rows.count)
            for (rowIndex, row) in rows.enumerated() {
                for (columnIndex, value) in row.enumerated() {
                    let ratio = span > 0 ? (value - low) / span : 0
                    let rect = CGRect(
                        x: CGFloat(columnIndex) * width,
                        y: CGFloat(rowIndex) * height,
                        width: width + 0.5,
                        height: height + 0.5
                    )
                    context.fill(Path(rect), with: .color(HeatScale.color(ratio)))
                }
            }
        }
        .background(Palette.steel)
    }
}

struct MapGridView: View {
    @EnvironmentObject private var session: EcuSession

    let spec: MapSpec
    let data: MapData

    @State private var selected: GridPoint?

    private struct GridPoint: Equatable {
        let row: Int
        let column: Int
    }

    private let cellWidth: CGFloat = 50
    private let cellHeight: CGFloat = 30
    private let headerWidth: CGFloat = 48

    var body: some View {
        let bounds = valueBounds
        ScrollView([.horizontal, .vertical]) {
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 1) {
                    headerCell("Gas", width: headerWidth, active: false)
                    ForEach(0..<spec.cols, id: \.self) { column in
                        headerCell("C\(column)", width: cellWidth, active: selected?.column == column)
                    }
                }
                ForEach(Array(data.rows.enumerated()), id: \.offset) { rowIndex, row in
                    HStack(spacing: 1) {
                        headerCell("\(EcuProtocol.tpsLabel(row: rowIndex))%", width: headerWidth, active: selected?.row == rowIndex)
                        ForEach(Array(row.enumerated()), id: \.offset) { columnIndex, value in
                            cell(value: value, row: rowIndex, column: columnIndex, bounds: bounds)
                        }
                    }
                }
            }
            .padding(8)
        }
        .background(Palette.asphalt.ignoresSafeArea())
        .safeAreaInset(edge: .bottom) {
            selectionBar
        }
        .navigationTitle(spec.label)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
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

    private func cell(value: Double, row: Int, column: Int, bounds: ClosedRange<Double>) -> some View {
        let point = GridPoint(row: row, column: column)
        let isSelected = selected == point
        let inCross = selected.map { $0.row == row || $0.column == column } ?? true
        let span = bounds.upperBound - bounds.lowerBound
        let ratio = span > 0 ? (value - bounds.lowerBound) / span : 0
        return Text(spec.format(value))
            .font(DashFont.numeral(12, weight: .semibold))
            .monospacedDigit()
            .foregroundStyle(Palette.asphalt)
            .frame(width: cellWidth, height: cellHeight)
            .background(HeatScale.color(ratio).opacity(inCross ? 1 : 0.45))
            .overlay(Rectangle().stroke(isSelected ? Palette.bone : Color.clear, lineWidth: 2))
            .onTapGesture {
                selected = isSelected ? nil : point
            }
    }

    private func headerCell(_ text: String, width: CGFloat, active: Bool) -> some View {
        Text(text)
            .font(DashFont.numeral(12, weight: .semibold))
            .foregroundStyle(active ? Palette.asphalt : Palette.fog)
            .frame(width: width, height: cellHeight)
            .background(active ? Palette.bone : Palette.carbon)
    }

    @ViewBuilder
    private var selectionBar: some View {
        if let point = selected, point.row < data.rows.count, point.column < data.rows[point.row].count {
            HStack(spacing: 22) {
                field("Bukaan gas", "\(EcuProtocol.tpsLabel(row: point.row))%")
                field("Kolom", "C\(point.column)")
                field("Nilai", spec.format(data.rows[point.row][point.column]))
                Spacer()
                Button {
                    selected = nil
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Palette.fog)
                        .frame(width: 36, height: 36)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(Palette.carbon.ignoresSafeArea(edges: .bottom))
        } else {
            HStack {
                Text("Ketuk sel untuk melihat posisi dan nilainya.")
                    .font(DashFont.label)
                    .foregroundStyle(Palette.fog)
                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
            .background(Palette.carbon.ignoresSafeArea(edges: .bottom))
        }
    }

    private func field(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(DashFont.label)
                .foregroundStyle(Palette.fog)
            Text(value)
                .font(DashFont.numeral(24))
                .monospacedDigit()
                .foregroundStyle(Palette.bone)
        }
    }
}
