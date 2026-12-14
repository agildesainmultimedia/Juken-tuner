import SwiftUI
import UIKit

@main
struct JukenTunerApp: App {
    @StateObject private var session = EcuSession()

    init() {
        let tabBar = UITabBarAppearance()
        tabBar.configureWithOpaqueBackground()
        tabBar.backgroundColor = UIColor(Palette.asphalt)
        tabBar.shadowColor = UIColor(Palette.steel)
        UITabBar.appearance().standardAppearance = tabBar
        UITabBar.appearance().scrollEdgeAppearance = tabBar

        let navBar = UINavigationBarAppearance()
        navBar.configureWithOpaqueBackground()
        navBar.backgroundColor = UIColor(Palette.asphalt)
        navBar.shadowColor = .clear
        navBar.titleTextAttributes = [.foregroundColor: UIColor(Palette.bone)]
        navBar.largeTitleTextAttributes = [.foregroundColor: UIColor(Palette.bone)]
        UINavigationBar.appearance().standardAppearance = navBar
        UINavigationBar.appearance().scrollEdgeAppearance = navBar
        UINavigationBar.appearance().compactAppearance = navBar
    }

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
            DashboardView()
                .tabItem { Label("Live", systemImage: "speedometer") }
            MapsView()
                .tabItem { Label("Map", systemImage: "square.grid.3x3.fill") }
            ConnectView()
                .tabItem { Label("Koneksi", systemImage: "link") }
            FilesView()
                .tabItem { Label("File", systemImage: "folder") }
            ConsoleView()
                .tabItem { Label("Konsol", systemImage: "terminal") }
        }
        .tint(Palette.ignition)
        .preferredColorScheme(.dark)
    }
}
