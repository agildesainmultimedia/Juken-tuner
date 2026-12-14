import SwiftUI

@main
struct JukenTunerApp: App {
    @StateObject private var session = EcuSession()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(session)
                .environmentObject(session.bridge)
        }
    }
}

struct ContentView: View {
    var body: some View {
        TabView {
            ConnectView()
                .tabItem { Label("Koneksi", systemImage: "antenna.radiowaves.left.and.right") }
            DashboardView()
                .tabItem { Label("Live", systemImage: "speedometer") }
            MapsView()
                .tabItem { Label("Map", systemImage: "square.grid.3x3") }
            FilesView()
                .tabItem { Label("File", systemImage: "externaldrive") }
            ConsoleView()
                .tabItem { Label("Konsol", systemImage: "terminal") }
        }
        .tint(.orange)
        .preferredColorScheme(.dark)
    }
}

struct StatusRow: View {
    let title: String
    let value: String
    let ok: Bool

    var body: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(ok ? Color.green : Color.red)
                .frame(width: 8, height: 8)
            Text(title)
            Spacer()
            Text(value)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.trailing)
        }
    }
}
