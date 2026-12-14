import SwiftUI
import RadarCore

struct PullRequestList: View {
    @ObservedObject var radar: Radar
    @State private var archived = false

    var body: some View {
        let visible = radar.cards.filter { $0.pull != nil && $0.archived == archived }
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
                    let open = visible.filter { $0.pull?.merged == false }.count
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
                        ForEach(visible) { card in
                            PullCard(radar: radar, card: card, showArchive: true)
                            Divider().padding(.leading, 14)
                        }
                    }
                }.id(archived)
            }
        }
    }
}
