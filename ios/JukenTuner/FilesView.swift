import SwiftUI

struct FilesView: View {
    @EnvironmentObject private var session: EcuSession

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        session.saveCurrentMapsAsBackup()
                    } label: {
                        Label("Simpan map yang sudah dibaca sebagai backup", systemImage: "tray.and.arrow.down")
                    }
                    .disabled(session.maps.isEmpty)
                }

                Section("Backup map") {
                    if session.backupFiles.isEmpty {
                        Text("Belum ada backup").foregroundStyle(.secondary)
                    }
                    ForEach(session.backupFiles, id: \.self) { url in
                        fileRow(url) {
                            Button("Lihat") { session.loadBackup(url) }
                                .buttonStyle(.borderless)
                        }
                    }
                    .onDelete { offsets in
                        session.deleteFiles(offsets.map { session.backupFiles[$0] })
                    }
                }

                Section("Rekaman live data") {
                    if session.logFiles.isEmpty {
                        Text("Belum ada rekaman").foregroundStyle(.secondary)
                    }
                    ForEach(session.logFiles, id: \.self) { url in
                        fileRow(url) { EmptyView() }
                    }
                    .onDelete { offsets in
                        session.deleteFiles(offsets.map { session.logFiles[$0] })
                    }
                }

                Section {
                    Text("Semua file juga ada di app Files → On My iPhone → Juken Tuner. \"Lihat\" pada backup memuat isinya ke tab Map untuk dilihat, tidak menulis apa pun ke ECU.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("File")
            .onAppear { session.refreshFiles() }
        }
    }

    private func fileRow<Extra: View>(_ url: URL, @ViewBuilder extra: () -> Extra) -> some View {
        HStack {
            Text(url.lastPathComponent)
                .font(.footnote.monospaced())
                .lineLimit(1)
            Spacer()
            extra()
            ShareLink(item: url) {
                Image(systemName: "square.and.arrow.up")
            }
            .buttonStyle(.borderless)
        }
    }
}
