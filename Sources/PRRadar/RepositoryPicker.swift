import SwiftUI
import RadarCore

struct RepositoryPicker: View {
    @ObservedObject var radar: Radar
    let close: () -> Void
    private let github = GitHub()
    @State private var login = ""
    @State private var available: [String] = []
    @State private var manual: [String] = []
    @State private var selection: Set<String>
    @State private var search = ""
    @State private var selectedOnly = false
    @State private var loading = false
    @State private var resolving = false
    @State private var loadError: String?
    @State private var lookupError: String?
    @FocusState private var searching: Bool

    init(radar: Radar, close: @escaping () -> Void) {
        self.radar = radar
        self.close = close
        _selection = State(initialValue: Set(radar.inbox.watches.map(\.id)))
    }

    private var watched: [String] { radar.inbox.watches.map(\.id) }
    private var catalog: RepositoryCatalog { RepositoryCatalog(watched + manual + available) }
    private var query: String { search.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var canAdd: Bool {
        query.contains("/") && !catalog.names.contains { $0.lowercased() == query.lowercased() }
    }
    private var canSave: Bool { selection != Set(watched) && !radar.busy && !resolving }

    var body: some View {
        let accounts = catalog.accounts(matching: query, selected: selectedOnly ? selection : nil)
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                toolbar
                searchBar
                if let error = lookupError ?? loadError {
                    notice(error, color: .red)
                }
                if !Set(watched).isSubset(of: selection) {
                    notice("Saving clears local activity for unchecked repositories.", color: .orange)
                }
                PanelTabs(selection: $selectedOnly, choices: [false, true]) { selected in
                    HStack(spacing: 7) {
                        Text(selected ? "Selected" : "All")
                        Text("\(selected ? selection.count : catalog.names.count)")
                            .font(.system(size: 11, weight: .semibold).monospacedDigit())
                            .padding(.horizontal, 6)
                            .frame(minHeight: 18)
                            .background(selected == selectedOnly ? Color.indigo.opacity(0.13) : .primary.opacity(0.07),
                                        in: Capsule())
                    }
                }
            }
            .background(Color.panelSurface)
            .overlay(alignment: .bottom) { Divider().opacity(0.65) }

            if accounts.isEmpty {
                emptyState
            } else {
                RepositoryList(accounts: accounts, selection: $selection, errors: radar.errors)
                    .id(query).id(selectedOnly)
            }
        }
        .task { if available.isEmpty { await load() } }
    }

    private var toolbar: some View {
        HStack(spacing: 8) {
            RadarMark()
            VStack(alignment: .leading, spacing: 1) {
                Text("Repositories").font(.system(size: 17, weight: .bold)).tracking(-0.4)
                if !login.isEmpty {
                    Text("@\(login)").font(.callout).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            .frame(height: 38)
            Spacer(minLength: 0)
            Button { Task { await load() } } label: {
                if loading {
                    ProgressView().controlSize(.small)
                } else {
                    Image(systemName: "arrow.clockwise")
                }
            }
            .disabled(loading)
            .accessibilityLabel("Reload repositories")
            .help("Reload repositories")
            if !watched.isEmpty {
                Button("Cancel", action: close)
            }
            Button {
                radar.save(selection)
                close()
            } label: {
                Text("Save").padding(.horizontal, 7)
            }
            .foregroundStyle(canSave ? Color.white : .secondary)
            .background(canSave ? Color.indigo : .primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 8))
            .disabled(!canSave)
        }
        .buttonStyle(PanelButtonStyle())
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField("Search repositories or paste a GitHub URL", text: $search)
                .textFieldStyle(.plain)
                .focused($searching)
                .onChange(of: search) { _ in lookupError = nil }
                .onSubmit { if canAdd { Task { await lookup() } } }
                .disabled(resolving)
            if resolving {
                ProgressView().controlSize(.small)
            } else if !search.isEmpty {
                Button {
                    search = ""
                    searching = true
                } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
                if canAdd {
                    Button("Add") { Task { await lookup() } }
                        .buttonStyle(PanelButtonStyle()).foregroundStyle(Color.panelAccent)
                }
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 34)
        .background(.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 9))
        .overlay {
            RoundedRectangle(cornerRadius: 9)
                .strokeBorder(searching ? Color.indigo.opacity(0.75) : .primary.opacity(0.10))
                .allowsHitTesting(false)
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 3)
    }

    private func notice(_ message: String, color: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(color)
            Text(message).lineLimit(3).fixedSize(horizontal: false, vertical: true).help(message)
        }
        .font(.callout)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16).padding(.top, 6)
    }

    private var emptyState: some View {
        VStack(spacing: 9) {
            Image(systemName: loading ? "arrow.clockwise" : query.isEmpty ? "book.closed" : "magnifyingglass")
                .font(.largeTitle).foregroundStyle(.secondary)
            if loading {
                Text("Loading repositories…")
            } else if selectedOnly && selection.isEmpty {
                Text("No repositories selected").font(.headline)
                Button("Browse all repositories") { selectedOnly = false }
                    .buttonStyle(PanelButtonStyle()).foregroundStyle(Color.panelAccent)
            } else {
                Text("No repositories found").font(.headline)
                Text(canAdd ? "Choose Add to look up this repository on GitHub." : "Try another name or paste a GitHub URL.")
                    .foregroundStyle(.secondary)
            }
        }
        .multilineTextAlignment(.center)
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func load() async {
        guard !loading else { return }
        loading = true
        defer { loading = false }
        loadError = nil
        do {
            let account = try await github.repositories()
            login = account.login
            available = account.names
        } catch { loadError = error.localizedDescription }
    }

    private func lookup() async {
        guard !resolving else { return }
        resolving = true
        defer { resolving = false }
        lookupError = nil
        do {
            let name = try await github.resolve(query)
            let existing = catalog.names.first { $0.lowercased() == name.lowercased() }
            if existing == nil { manual.append(name) }
            selection.insert(existing ?? name)
            search = name
        } catch { lookupError = error.localizedDescription }
    }
}
