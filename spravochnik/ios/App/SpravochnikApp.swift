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
            let old = UserDefaults.standard.bool(forKey: "useOld") || Portal.normalized(Portal.url) == nil
            if phase == .active && old { store.startPolling() } else { store.stopPolling() }
        }
    }
}

struct RootView: View {
    @EnvironmentObject var store: Store
    @AppStorage(Portal.key) private var portal = ""
    @AppStorage("useOld") private var useOld = false
    @State private var setup = false

    var body: some View {
        if !useOld && !setup, let u = Portal.normalized(portal) {
            PortalScreen(url: u, onSettings: { setup = true })
                .onAppear { store.stopPolling() }
        } else if !useOld || setup {
            PortalSetupView(address: $portal, onOpen: { _ in useOld = false; setup = false; store.stopPolling() },
                            onOld: { useOld = true; setup = false; store.startPolling() })
        } else {
            oldApp
        }
    }

    var oldApp: some View {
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
