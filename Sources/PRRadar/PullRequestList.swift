import SwiftUI
import RadarCore

struct PullRequestList: View {
    @ObservedObject var radar: Radar
    @State private var archived = false

    var body: some View {
        let stacks = PullStack.group(radar.cards) { $0.pull != nil && $0.archived == archived }
        let visible = stacks.flatMap(\.cards)
        let archiveCount = radar.lists.values.reduce(0) { $0 + $1.archived.count }
        VStack(spacing: 0) {
            HStack {
                if archived {
                    Button { archived = false } label: {
                        Label("Back", systemImage: "chevron.left")
                    }.buttonStyle(PanelButtonStyle())
                    Spacer()
                    Text("Archived (\(archiveCount))")
                } else {
                    let open = visible.filter { $0.pull?.merged == false }.count
                    Text("\(open) open · \(visible.count - open) merged")
                    Spacer()
                    Button { archived = true } label: {
                        Label("Archived (\(archiveCount))", systemImage: "archivebox")
                    }.buttonStyle(PanelButtonStyle()).disabled(archiveCount == 0)
                }
            }
            .font(.callout).foregroundStyle(.secondary)
            .padding(.leading, 16).padding(.trailing, 10).padding(.top, 5).padding(.bottom, 2)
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
                PullCardList(radar: radar, stacks: stacks, showArchive: true)
                    .id(archived)
            }
        }
    }
}
