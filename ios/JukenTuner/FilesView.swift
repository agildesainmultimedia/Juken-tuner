import SwiftUI

struct FilesView: View {
    @EnvironmentObject private var session: EcuSession

    var body: some View {
        List {
            Section {
                ScreenHeader(title: "File", subtitle: "Juga tersedia di app Files, folder Juken Tuner.")
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 12, leading: 20, bottom: 4, trailing: 20))

                Button {
                    session.saveCurrentMapsAsBackup()
                } label: {
                    Label("Simpan map yang sudah dibaca", systemImage: "tray.and.arrow.down")
                }
                .buttonStyle(DashButtonStyle(kind: .secondary))
                .disabled(session.maps.isEmpty)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 8, leading: 20, bottom: 8, trailing: 20))
            }

            Section {
                if session.backupFiles.isEmpty {
                    emptyRow("Belum ada backup. Baca semua map di tab Map untuk membuat backup pertama.")
                }
                ForEach(session.backupFiles, id: \.self) { url in
                    fileRow(url, symbol: "externaldrive.fill", tint: Palette.ignition) {
                        Button("Lihat") { session.loadBackup(url) }
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Palette.ignition)
                            .buttonStyle(.borderless)
                    }
                }
                .onDelete { offsets in
                    session.deleteFiles(offsets.map { session.backupFiles[$0] })
                }
            } header: {
                sectionTitle("Backup map")
            } footer: {
                Text("Lihat memuat isi backup ke tab Map untuk dibaca saja. Tidak ada yang dikirim ke ECU.")
                    .font(DashFont.label)
                    .foregroundStyle(Palette.fog)
            }

            Section {
                if session.logFiles.isEmpty {
                    emptyRow("Belum ada rekaman. Tekan Rekam di tab Live.")
                }
                ForEach(session.logFiles, id: \.self) { url in
                    fileRow(url, symbol: "waveform.path.ecg", tint: Palette.coolant) {
                        EmptyView()
                    }
                }
                .onDelete { offsets in
                    session.deleteFiles(offsets.map { session.logFiles[$0] })
                }
            } header: {
                sectionTitle("Rekaman live data")
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Palette.asphalt.ignoresSafeArea())
        .onAppear { session.refreshFiles() }
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(Palette.bone)
            .textCase(nil)
    }

    private func emptyRow(_ text: String) -> some View {
        Text(text)
            .font(DashFont.label)
            .foregroundStyle(Palette.fog)
            .listRowBackground(Palette.carbon)
    }

    private func fileRow<Extra: View>(_ url: URL, symbol: String, tint: Color, @ViewBuilder extra: () -> Extra) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .foregroundStyle(tint)
            Text(url.deletingPathExtension().lastPathComponent)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Palette.bone)
                .lineLimit(1)
            Spacer()
            extra()
            ShareLink(item: url) {
                Image(systemName: "square.and.arrow.up")
                    .foregroundStyle(Palette.fog)
            }
            .buttonStyle(.borderless)
        }
        .padding(.vertical, 4)
        .listRowBackground(Palette.carbon)
    }
}
