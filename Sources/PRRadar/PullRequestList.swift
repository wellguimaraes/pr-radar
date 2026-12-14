import SwiftUI
import RadarCore

struct PullRequestList: View {
    @ObservedObject var radar: Radar
    @State private var archived = false

    private struct Entry: Identifiable {
        let repo: String
        let pull: PullRequest
        var id: String { pull.id }
    }

    private var entries: [Entry] {
        radar.lists.flatMap { repo, list in
            list.items.filter { list.archived.contains($0.id) == archived }
                .map { Entry(repo: repo, pull: $0) }
        }.sorted {
            if $0.pull.merged != $1.pull.merged { return !$0.pull.merged }
            return $0.pull.updatedAt > $1.pull.updatedAt
        }
    }

    var body: some View {
        let visible = entries
        let archiveCount = radar.lists.values.reduce(0) { $0 + $1.archived.count }
        VStack(spacing: 0) {
            HStack {
                if archived {
                    Button { archived = false } label: {
                        Label("Back", systemImage: "chevron.left")
                    }.buttonStyle(.link)
                    Spacer()
                    Text("Archived (\(archiveCount))")
                } else {
                    let open = visible.filter { !$0.pull.merged }.count
                    Text("\(open) open · \(visible.count - open) merged")
                    Spacer()
                    Button { archived = true } label: {
                        Label("Archived (\(archiveCount))", systemImage: "archivebox")
                    }.buttonStyle(.link).disabled(archiveCount == 0)
                }
            }
            .font(.callout).foregroundStyle(.secondary)
            .padding(.horizontal, 14).padding(.bottom, 8)
            Divider()
            if visible.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: archived ? "archivebox" : "arrow.triangle.pull")
                        .font(.largeTitle).foregroundStyle(.secondary)
                    if radar.busy && !archived {
                        Text("Checking pull requests…")
                    } else {
                        Text(archived ? "No archived pull requests" : "No pull requests to show")
                            .font(.headline)
                        if !archived {
                            Text("PRs you author, review, or are assigned to appear here.")
                                .foregroundStyle(.secondary).multilineTextAlignment(.center)
                        }
                    }
                }.padding(24).frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(visible) { entry in
                            row(entry)
                            Divider().padding(.leading, 14)
                        }
                    }
                }.id(archived)
            }
        }
    }

    private func row(_ entry: Entry) -> some View {
        let pull = entry.pull
        return VStack(alignment: .leading, spacing: 6) {
            Link(destination: pull.url) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(entry.repo).font(.system(size: 15, weight: .semibold))
                            .lineLimit(1).truncationMode(.middle).help(entry.repo)
                        Text("#\(String(pull.number))").foregroundStyle(.secondary).fixedSize()
                    }
                    Text(pull.title).lineLimit(2).multilineTextAlignment(.leading)
                }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
            }.buttonStyle(.plain)
            HStack(spacing: 6) {
                Circle().fill(color(pull)).frame(width: 8, height: 8)
                Text(pull.status).fontWeight(.semibold).fixedSize()
                Text(pull.roleLabel).foregroundStyle(.secondary).help(pull.roleLabel)
                Spacer(minLength: 0)
                if pull.merged {
                    Button(archived ? "Restore" : "Archive") {
                        radar.archive(pull, repository: entry.repo, archived: !archived)
                    }.controlSize(.small)
                }
            }.font(.callout)
        }.padding(.horizontal, 14).padding(.vertical, 10)
    }

    private func color(_ pull: PullRequest) -> Color {
        if pull.merged { return .purple }
        if pull.isDraft { return .gray }
        switch pull.reviewDecision {
        case "CHANGES_REQUESTED": return .orange
        case "APPROVED": return .green
        default: return .blue
        }
    }
}
