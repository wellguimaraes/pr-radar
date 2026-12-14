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
    @State private var loading = false
    @State private var resolving = false
    @State private var loadError: String?
    @State private var lookupError: String?

    init(radar: Radar, close: @escaping () -> Void) {
        self.radar = radar
        self.close = close
        _selection = State(initialValue: Set(radar.inbox.watches.map(\.id)))
    }

    private var watched: [String] { radar.inbox.watches.map(\.id) }
    private var names: [String] {
        var seen = Set<String>()
        return (watched + manual + available)
            .filter { seen.insert($0.lowercased()).inserted }
            .sorted { lhs, rhs in
                let left = lhs.lowercased().split(separator: "/")
                let right = rhs.lowercased().split(separator: "/")
                return left.lexicographicallyPrecedes(right)
            }
    }
    private var query: String { search.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var results: [String] {
        query.isEmpty ? names : names.filter { $0.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Repositories").font(.headline)
                if !login.isEmpty { Text("@\(login)").foregroundStyle(.secondary) }
                Spacer()
                if loading {
                    ProgressView().controlSize(.small)
                } else {
                    Button { Task { await load() } } label: {
                        Image(systemName: "arrow.clockwise")
                    }.help("Reload repositories")
                }
            }
            HStack {
                TextField("Search repositories or paste a GitHub URL", text: $search)
                    .onChange(of: search) { _ in lookupError = nil }
                    .disabled(resolving)
                if query.contains("/") && !names.contains(where: { $0.lowercased() == query.lowercased() }) {
                    Button("Add") { Task { await lookup() } }.disabled(resolving)
                }
            }
            if let error = lookupError ?? loadError {
                Text(error).font(.caption).foregroundStyle(.red)
            }
            let visible = results
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(visible, id: \.self) { name in
                        Toggle(isOn: Binding(
                            get: { selection.contains(name) },
                            set: { checked in
                                if checked { selection.insert(name) }
                                else { selection.remove(name) }
                            }
                        )) {
                            Text(name).lineLimit(1).truncationMode(.middle)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                        }
                        .toggleStyle(.checkbox).help(name).padding(.vertical, 6)
                        if let error = radar.errors[name] {
                            Text(error).font(.caption).foregroundStyle(.red)
                        }
                    }
                }.padding(.horizontal, 3)
            }
            .frame(height: 260)
            .overlay {
                if visible.isEmpty {
                    Text(loading ? "Loading repositories…" : "No repositories found")
                        .foregroundStyle(.secondary)
                }
            }
            .id(query)
            Divider()
            HStack {
                Text("\(selection.count) selected").foregroundStyle(.secondary)
                Spacer()
                Button("Save") {
                    radar.save(selection)
                    close()
                }
                .buttonStyle(.borderedProminent)
                .disabled(selection == Set(watched) || radar.busy || resolving)
            }
            if !Set(watched).isSubset(of: selection) {
                Text("Saving clears local activity for unchecked repositories.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .task { if available.isEmpty { await load() } }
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
        resolving = true
        defer { resolving = false }
        do {
            let name = try await github.resolve(query)
            let existing = names.first { $0.lowercased() == name.lowercased() }
            if existing == nil { manual.append(name) }
            selection.insert(existing ?? name)
            search = name
        } catch { lookupError = error.localizedDescription }
    }
}
