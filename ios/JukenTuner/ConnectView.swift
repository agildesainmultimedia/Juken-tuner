import SwiftUI

struct ConnectView: View {
    @EnvironmentObject private var session: EcuSession
    @EnvironmentObject private var bridge: BLEBridge

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                ScreenHeader(title: "Koneksi", subtitle: summary)

                LinkChain(
                    phoneOn: phoneReady,
                    phoneStatus: phoneStatus,
                    bridgeOn: bridge.state == .connected,
                    bridgeStatus: bridgeStatus,
                    ecuOn: bridge.ecuLinked,
                    ecuStatus: bridge.ecuLinked ? "Terhubung" : "Menunggu"
                )
                .padding(.vertical, 8)

                actions

                if bridge.state == .scanning || !bridge.discovered.isEmpty {
                    discoveredList
                }

                if !session.identity.isEmpty {
                    Panel {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Identitas ECU")
                                .font(DashFont.label)
                                .foregroundStyle(Palette.fog)
                            Text(session.identity)
                                .font(DashFont.numeral(22, weight: .semibold))
                                .foregroundStyle(Palette.bone)
                                .textSelection(.enabled)
                        }
                    }
                }

                Text("Pertama kali terhubung, iPhone meminta kode pairing. Masukkan angka BRIDGE_PASSKEY dari program ESP32. Setelah itu app tersambung otomatis ke bridge yang sama.")
                    .font(DashFont.label)
                    .foregroundStyle(Palette.fog)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 32)
        }
        .background(Palette.asphalt.ignoresSafeArea())
    }

    @ViewBuilder
    private var actions: some View {
        VStack(spacing: 10) {
            switch bridge.state {
            case .idle:
                Button {
                    bridge.startScan()
                } label: {
                    Label("Cari bridge", systemImage: "dot.radiowaves.left.and.right")
                }
                .buttonStyle(DashButtonStyle(kind: .primary))
            case .scanning:
                Button {
                    bridge.stopScan()
                } label: {
                    HStack(spacing: 10) {
                        ProgressView().tint(Palette.bone)
                        Text("Berhenti mencari")
                    }
                }
                .buttonStyle(DashButtonStyle(kind: .secondary))
            case .connecting, .connected:
                Button {
                    bridge.disconnect()
                } label: {
                    Label("Putuskan bridge", systemImage: "xmark")
                }
                .buttonStyle(DashButtonStyle(kind: .danger))
            case .unavailable(let reason):
                Panel {
                    Text("\(reason). Nyalakan Bluetooth dan izinkan akses Bluetooth untuk Juken Tuner di Settings.")
                        .font(DashFont.body)
                        .foregroundStyle(Palette.bone)
                }
            }

            if session.canTalkToEcu {
                Button {
                    session.requestIdentity()
                } label: {
                    Label("Baca identitas ECU", systemImage: "info.circle")
                }
                .buttonStyle(DashButtonStyle(kind: .secondary))
                .disabled(session.isBusy)
            }
        }
    }

    private var discoveredList: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Bridge di sekitar")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Palette.bone)
            VStack(spacing: 0) {
                if bridge.discovered.isEmpty {
                    HStack(spacing: 10) {
                        ProgressView().tint(Palette.fog)
                        Text("Mencari. Pastikan ESP32 menyala.")
                            .font(DashFont.label)
                            .foregroundStyle(Palette.fog)
                        Spacer()
                    }
                    .padding(16)
                }
                ForEach(bridge.discovered) { item in
                    Button {
                        bridge.connect(item.id)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "cpu")
                                .font(.system(size: 18))
                                .foregroundStyle(Palette.ignition)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.name)
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(Palette.bone)
                                Text("Ketuk untuk menghubungkan")
                                    .font(DashFont.label)
                                    .foregroundStyle(Palette.fog)
                            }
                            Spacer()
                            SignalBars(rssi: item.rssi)
                        }
                        .padding(16)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .overlay(alignment: .bottom) {
                        Rectangle().fill(Palette.steel).frame(height: 1)
                    }
                }
            }
            .background(Palette.carbon)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }

    private var phoneReady: Bool {
        if case .unavailable = bridge.state {
            return false
        }
        return true
    }

    private var phoneStatus: String {
        if case .unavailable = bridge.state {
            return "Bluetooth off"
        }
        return "Siap"
    }

    private var bridgeStatus: String {
        switch bridge.state {
        case .unavailable: return "-"
        case .idle: return "Terputus"
        case .scanning: return "Mencari"
        case .connecting: return "Menyambung"
        case .connected: return bridge.connectedName
        }
    }

    private var summary: String {
        if bridge.ecuLinked {
            return "Semua terhubung. Siap membaca data."
        }
        if bridge.state == .connected {
            return "Bridge tersambung. Nyalakan kontak motor."
        }
        return "Sambungkan iPhone ke bridge ESP32."
    }
}

private struct LinkChain: View {
    let phoneOn: Bool
    let phoneStatus: String
    let bridgeOn: Bool
    let bridgeStatus: String
    let ecuOn: Bool
    let ecuStatus: String

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            node(symbol: "iphone", title: "iPhone", status: phoneStatus, on: phoneOn)
            link(on: phoneOn && bridgeOn)
            node(symbol: "cpu", title: "Bridge", status: bridgeStatus, on: bridgeOn)
            link(on: bridgeOn && ecuOn)
            node(symbol: "engine.combustion", title: "ECU Juken", status: ecuStatus, on: ecuOn)
        }
    }

    private func node(symbol: String, title: String, status: String, on: Bool) -> some View {
        VStack(spacing: 8) {
            ZStack {
                Circle().fill(Palette.carbon)
                Circle().stroke(on ? Palette.coolant : Palette.steel, lineWidth: 2)
                Image(systemName: symbol)
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(on ? Palette.bone : Palette.fog)
            }
            .frame(width: 64, height: 64)
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Palette.bone)
            Text(status)
                .font(DashFont.label)
                .foregroundStyle(on ? Palette.coolant : Palette.fog)
                .multilineTextAlignment(.center)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity)
    }

    private func link(on: Bool) -> some View {
        HorizontalLine()
            .stroke(on ? Palette.coolant : Palette.steel, style: StrokeStyle(lineWidth: 2, dash: on ? [] : [4, 4]))
            .frame(width: 24, height: 64)
    }
}

private struct HorizontalLine: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }
}
