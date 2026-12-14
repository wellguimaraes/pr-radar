import Foundation

public struct RepositoryCatalog {
    public struct Account: Identifiable {
        public let id: String
        public let owner: String
        public let repositories: [String]
    }

    public let names: [String]

    /// Pass watched repositories first to preserve the IDs used by saved activity and errors.
    public init(_ repositories: [String]) {
        var seen = Set<String>()
        names = repositories.filter { seen.insert($0.lowercased()).inserted }
    }

    public func accounts(matching query: String, selected: Set<String>? = nil) -> [Account] {
        let matches = names.filter { name in
            (selected?.contains(name) ?? true) && (query.isEmpty || name.localizedCaseInsensitiveContains(query))
        }
        let groups = Dictionary(grouping: matches) { $0.prefix { $0 != "/" }.lowercased() }
        return groups.keys.sorted().compactMap { id in
            guard let repos = groups[id], let first = repos.first else { return nil }
            return Account(id: id, owner: String(first.prefix { $0 != "/" }),
                           repositories: repos.sorted { $0.lowercased() < $1.lowercased() })
        }
    }
}
