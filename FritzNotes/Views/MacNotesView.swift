import SwiftUI

/// Hauptansicht, wenn die App auf dem Mac laeuft: Seitenleiste mit den Notizen,
/// nach Zeitraum gruppiert, rechts der Editor. Das iPhone nutzt weiterhin
/// `NoteListView` im TabView.
struct MacNotesView: View {
    @EnvironmentObject private var store: NoteStore
    @State private var searchText = ""
    @State private var selectedFile: String?
    @State private var showNewNote = false
    @State private var showSettings = false

    private var filteredNotes: [Note] {
        guard !searchText.isEmpty else { return store.notes }
        return store.notes.filter {
            $0.title.localizedCaseInsensitiveContains(searchText) ||
            $0.body.localizedCaseInsensitiveContains(searchText)
        }
    }

    private var selectedNote: Note? {
        guard let selectedFile else { return nil }
        return store.notes.first { $0.remoteFilename == selectedFile }
    }

    var body: some View {
        NavigationSplitView {
            sidebar
                .navigationSplitViewColumnWidth(min: 280, ideal: 340, max: 440)
        } detail: {
            if let note = selectedNote {
                NoteEditorView(note: note, wide: true)
                    // Neu aufbauen, wenn eine andere Notiz gewaehlt oder die
                    // gespeicherte Fassung zurueckkommt.
                    .id("\(note.remoteFilename)|\(note.modifiedDate.timeIntervalSince1970)")
            } else {
                ContentUnavailableView(
                    "Keine Notiz ausgewählt",
                    systemImage: "note.text",
                    description: Text("Wähle links eine Notiz aus.")
                )
            }
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showNewNote) {
            NavigationStack {
                NoteEditorView(note: nil)
            }
            .frame(minWidth: 500, minHeight: 500)
        }
        .sheet(isPresented: $showSettings) {
            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    Button("Fertig") { showSettings = false }
                        .keyboardShortcut(.cancelAction)
                        .padding()
                }
                SettingsView()
            }
            .frame(minWidth: 500, minHeight: 600)
        }
        .alert("Fehler", isPresented: Binding(
            get: { store.errorMessage != nil },
            set: { if !$0 { store.errorMessage = nil } }
        )) {
            Button("OK") { store.errorMessage = nil }
        } message: {
            Text(store.errorMessage ?? "")
        }
        .task {
            if store.notes.isEmpty && store.errorMessage == nil {
                await store.loadNotes()
            }
            if selectedFile == nil { selectedFile = store.notes.first?.remoteFilename }
        }
    }

    // MARK: - Seitenleiste

    private var sidebar: some View {
        Group {
            if store.isLoading && store.notes.isEmpty {
                ProgressView("Lade Notizen…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if store.notes.isEmpty {
                ContentUnavailableView(
                    "Keine Notizen",
                    systemImage: "note.text",
                    description: Text("Klicke auf das Stift-Symbol, um eine neue Notiz anzulegen.")
                )
            } else if filteredNotes.isEmpty {
                ContentUnavailableView.search(text: searchText)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(NoteGroup.group(filteredNotes)) { group in
                            Text(group.title)
                                .font(.title2.bold())
                                .padding(.horizontal, 20)
                                .padding(.top, 20)
                                .padding(.bottom, 8)
                            ForEach(Array(group.notes.enumerated()), id: \.element.remoteFilename) { index, note in
                                let isSelected = note.remoteFilename == selectedFile
                                // Trennlinie wie in Apple Notizen: nicht ueber und
                                // nicht unter der ausgewaehlten Zeile.
                                let prevSelected = index > 0 && group.notes[index - 1].remoteFilename == selectedFile
                                if !isSelected && !prevSelected {
                                    Divider().padding(.horizontal, 20)
                                }
                                MacNoteRow(note: note, isSelected: isSelected)
                                    .contentShape(Rectangle())
                                    .onTapGesture { selectedFile = note.remoteFilename }
                                    .contextMenu {
                                        Button("Löschen", systemImage: "trash", role: .destructive) {
                                            delete(note)
                                        }
                                    }
                            }
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.bottom, 12)
                }
            }
        }
        .navigationTitle("Notizen")
        .searchable(text: $searchText, placement: .sidebar, prompt: "Notizen durchsuchen")
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    Task { await store.loadNotes() }
                } label: {
                    Label("Aktualisieren", systemImage: "arrow.clockwise")
                }
                .keyboardShortcut("r", modifiers: .command)
                .disabled(store.isLoading)
                Button {
                    showSettings = true
                } label: {
                    Label("Einstellungen", systemImage: "gear")
                }
                .keyboardShortcut(",", modifiers: .command)
                Button {
                    showNewNote = true
                } label: {
                    Label("Neue Notiz", systemImage: "square.and.pencil")
                }
                .keyboardShortcut("n", modifiers: .command)
            }
        }
    }

    private func delete(_ note: Note) {
        Task {
            do {
                try await store.deleteNote(note)
                if selectedFile == note.remoteFilename {
                    selectedFile = store.notes.first?.remoteFilename
                }
            } catch {
                store.errorMessage = error.localizedDescription
            }
        }
    }
}

// MARK: - Zeile in der Seitenleiste

private struct MacNoteRow: View {
    let note: Note
    let isSelected: Bool

    /// Gold wie die Auswahl in Apple Notizen.
    private static let selectionColor = Color(red: 0.62, green: 0.52, blue: 0.24)

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            // Eine Stufe groesser als am iPhone: macOS zeigt iPad-Apps verkleinert.
            Text(note.displayTitle)
                .font(.title3.bold())
                .lineLimit(1)
            HStack(spacing: 8) {
                Text(NoteGroup.rowDate(note.modifiedDate))
                    .foregroundStyle(isSelected ? .primary : .secondary)
                Group {
                    if note.totalTasks > 0 {
                        Text("\(note.doneTasks)/\(note.totalTasks) erledigt")
                    } else {
                        Text(note.preview.isEmpty ? "Kein weiterer Text" : note.preview)
                    }
                }
                .foregroundStyle(.secondary)
                .lineLimit(1)
            }
            .font(.body)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(isSelected ? Self.selectionColor : Color.clear)
        )
    }
}

// MARK: - Gruppierung nach Zeitraum

struct NoteGroup: Identifiable {
    let title: String
    var notes: [Note]
    var id: String { title }

    /// Heute, Gestern, Vorherige 7 Tage, Vorherige 30 Tage, dann Monate des
    /// laufenden Jahres und danach ganze Jahre – wie in Apple Notizen.
    static func group(_ notes: [Note], now: Date = Date()) -> [NoteGroup] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: now)
        let monthFormatter = DateFormatter()
        monthFormatter.setLocalizedDateFormatFromTemplate("MMMM")

        var groups: [NoteGroup] = []
        for note in notes.sorted(by: { $0.modifiedDate > $1.modifiedDate }) {
            let day = cal.startOfDay(for: note.modifiedDate)
            let days = cal.dateComponents([.day], from: day, to: today).day ?? 0
            let title: String
            if days <= 0 {
                title = "Heute"
            } else if days == 1 {
                title = "Gestern"
            } else if days <= 7 {
                title = "Vorherige 7 Tage"
            } else if days <= 30 {
                title = "Vorherige 30 Tage"
            } else if cal.component(.year, from: note.modifiedDate) == cal.component(.year, from: now) {
                title = monthFormatter.string(from: note.modifiedDate)
            } else {
                title = String(cal.component(.year, from: note.modifiedDate))
            }
            if groups.last?.title == title {
                groups[groups.count - 1].notes.append(note)
            } else {
                groups.append(NoteGroup(title: title, notes: [note]))
            }
        }
        return groups
    }

    /// Datum in der Zeile: Uhrzeit fuer heute, „Gestern“, sonst kurzes Datum.
    static func rowDate(_ date: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(date) {
            return date.formatted(date: .omitted, time: .shortened)
        }
        if cal.isDateInYesterday(date) {
            return "Gestern"
        }
        return date.formatted(.dateTime.day(.twoDigits).month(.twoDigits).year(.twoDigits))
    }
}
