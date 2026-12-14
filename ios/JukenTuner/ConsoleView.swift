import SwiftUI

struct ConsoleView: View {
    @EnvironmentObject private var session: EcuSession
    @State private var command = ""

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(title: "Konsol", subtitle: "Komunikasi mentah dengan ECU. Hanya perintah baca 16xx yang bisa dikirim.") {
                Button("Bersihkan") { session.clearConsole() }
                    .font(DashFont.label)
                    .foregroundStyle(Palette.ignition)
                    .disabled(session.console.isEmpty)
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 12)

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 3) {
                        ForEach(session.console) { line in
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text(marker(line.kind))
                                    .foregroundStyle(color(line.kind))
                                Text(line.text)
                                    .foregroundStyle(line.kind == .received ? Palette.bone : color(line.kind))
                                    .textSelection(.enabled)
                            }
                            .font(.system(size: 12, design: .monospaced))
                            .id(line.id)
                        }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .background(Palette.carbon)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .padding(.horizontal, 20)
                .onChange(of: session.console.count) { _ in
                    if let last = session.console.last {
                        proxy.scrollTo(last.id, anchor: .bottom)
                    }
                }
            }

            HStack(spacing: 10) {
                TextField("Perintah baca, mis. 1617", text: $command)
                    .font(.system(size: 15, design: .monospaced))
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .foregroundStyle(Palette.bone)
                    .padding(.horizontal, 14)
                    .frame(height: 48)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Palette.carbon))
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Palette.steel, lineWidth: 1))
                    .onSubmit(submit)
                Button("Kirim", action: submit)
                    .buttonStyle(DashButtonStyle(kind: .primary))
                    .frame(width: 96)
                    .disabled(command.isEmpty || !session.canTalkToEcu)
            }
            .padding(20)
        }
        .background(Palette.asphalt.ignoresSafeArea())
    }

    private func submit() {
        session.sendConsoleCommand(command)
        command = ""
    }

    private func marker(_ kind: ConsoleLine.Kind) -> String {
        switch kind {
        case .sent: return "»"
        case .received: return "«"
        case .info: return "•"
        }
    }

    private func color(_ kind: ConsoleLine.Kind) -> Color {
        switch kind {
        case .sent: return Palette.ignition
        case .received: return Palette.fog
        case .info: return Palette.coolant
        }
    }
}
