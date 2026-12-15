import SwiftUI

@main
struct SpravochnikApp: App {
    @StateObject private var store = Store()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .preferredColorScheme(.dark)
                .onOpenURL { url in store.importFile(url) }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { store.startPolling() } else { store.stopPolling() }
        }
    }
}

struct RootView: View {
    @EnvironmentObject var store: Store

    var body: some View {
        TabView {
            DirectoryView()
                .tabItem { Label("Справочник", systemImage: "person.crop.rectangle.stack.fill") }
            SettingsView()
                .tabItem { Label("Настройки", systemImage: "gearshape.fill") }
        }
        .tint(Theme.accent)
        .alert(item: $store.notice) { n in
            Alert(title: Text(n.title), message: Text(n.text), dismissButton: .default(Text("OK")))
        }
    }
}
