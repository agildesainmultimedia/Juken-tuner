import SwiftUI

struct ConsoleView: View {
    @EnvironmentObject private var session: EcuSession
    @State private var command = ""

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollViewReader { proxy in
                    List(session.console) { line in
                        Text(prefix(line.kind) + line.text)
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundStyle(color(line.kind))
                            .textSelection(.enabled)
                            .id(line.id)
                    }
                    .listStyle(.plain)
                    .onChange(of: session.console.count) { _ in
                        if let last = session.console.last {
                            proxy.scrollTo(last.id, anchor: .bottom)
                        }
                    }
                }
                HStack {
                    TextField("Perintah baca, mis. 1617", text: $command)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .textFieldStyle(.roundedBorder)
                        .onSubmit(submit)
                    Button("Kirim", action: submit)
                        .disabled(command.isEmpty || !session.canTalkToEcu)
                }
                .padding()
            }
            .navigationTitle("Konsol")
            .toolbar {
                Button("Bersihkan") { session.clearConsole() }
            }
        }
    }

    private func submit() {
        session.sendConsoleCommand(command)
        command = ""
    }

    private func prefix(_ kind: ConsoleLine.Kind) -> String {
        switch kind {
        case .sent: return "» "
        case .received: return "« "
        case .info: return "• "
        }
    }

    private func color(_ kind: ConsoleLine.Kind) -> Color {
        switch kind {
        case .sent: return .orange
        case .received: return .primary
        case .info: return .yellow
        }
    }
}
