import SwiftUI

struct ConnectView: View {
    @EnvironmentObject private var session: EcuSession
    @EnvironmentObject private var bridge: BLEBridge

    var body: some View {
        NavigationStack {
            List {
                Section("Status") {
                    StatusRow(title: "Bridge ESP32", value: bridgeText, ok: bridge.state == .connected)
                    StatusRow(title: "ECU Juken", value: bridge.ecuLinked ? "Terhubung" : "Belum terhubung", ok: bridge.ecuLinked)
                    if !session.identity.isEmpty {
                        StatusRow(title: "Identitas", value: session.identity, ok: true)
                    }
                }

                Section {
                    switch bridge.state {
                    case .connected, .connecting:
                        Button("Putuskan bridge", role: .destructive) { bridge.disconnect() }
                    case .scanning:
                        Button("Berhenti mencari") { bridge.stopScan() }
                    case .idle:
                        Button("Cari bridge") { bridge.startScan() }
                    case .unavailable:
                        Text("Nyalakan Bluetooth dan izinkan akses Bluetooth untuk app ini di Settings.")
                            .foregroundStyle(.secondary)
                    }
                    if session.canTalkToEcu {
                        Button("Baca identitas ECU") { session.requestIdentity() }
                            .disabled(session.isBusy)
                    }
                }

                if bridge.state == .scanning || !bridge.discovered.isEmpty {
                    Section("Bridge ditemukan") {
                        if bridge.discovered.isEmpty {
                            HStack {
                                ProgressView()
                                Text("Mencari…").foregroundStyle(.secondary)
                            }
                        }
                        ForEach(bridge.discovered) { item in
                            Button {
                                bridge.connect(item.id)
                            } label: {
                                HStack {
                                    Text(item.name)
                                    Spacer()
                                    Text("\(item.rssi) dBm").foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }

                Section {
                    Text("Pertama kali terhubung, iPhone akan meminta kode pairing. Masukkan angka BRIDGE_PASSKEY dari program ESP32. Setelah itu app akan otomatis tersambung lagi ke bridge yang sama.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Juken Tuner")
        }
    }

    private var bridgeText: String {
        switch bridge.state {
        case .unavailable(let reason): return reason
        case .idle: return "Tidak terhubung"
        case .scanning: return "Mencari…"
        case .connecting: return "Menghubungkan…"
        case .connected: return bridge.connectedName
        }
    }
}
