import SwiftUI

struct ContentView: View {
    @StateObject private var store = NoteStore()

    var body: some View {
        // Auf dem Mac (iPad-App auf Apple-Chip) Seitenleiste + Editor wie in
        // Apple Notizen; iPhone und iPad behalten die Tab-Ansicht.
        if ProcessInfo.processInfo.isiOSAppOnMac {
            MacNotesView()
                .environmentObject(store)
        } else {
            tabs
        }
    }

    private var tabs: some View {
        TabView {
            NoteListView()
                .tabItem { Label("Notizen", systemImage: "note.text") }
                .environmentObject(store)
            SettingsView()
                .tabItem { Label("Einstellungen", systemImage: "gear") }
        }
        .environmentObject(store)
        .preferredColorScheme(.dark)
    }
}
