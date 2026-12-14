import SwiftUI
import RadarCore

@main
struct PRRadarApp: App {
    @StateObject private var radar = Radar()

    var body: some Scene {
        MenuBarExtra {
            Panel(radar: radar)
        } label: {
            let count = radar.inbox.unread.count
            Image(systemName: radar.errors.isEmpty ? "antenna.radiowaves.left.and.right" : "exclamationmark.triangle")
                .accessibilityLabel("PR Radar")
            if count > 0 { Text("\(count)") }
        }
        .menuBarExtraStyle(.window)
    }
}

struct Panel: View {
    @ObservedObject var radar: Radar
    @State private var managing = false
    private var repos: Bool { managing || radar.inbox.watches.isEmpty }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("PR Radar").font(.title3.bold())
                Spacer()
                if radar.busy { ProgressView().controlSize(.small) }
                Button { Task { await radar.refresh() } } label: {
                    Image(systemName: "arrow.clockwise")
                }.help("Check now").disabled(radar.busy || radar.inbox.watches.isEmpty)
                Button(managing ? "Done" : "Repositories") { managing.toggle() }
                    .disabled(radar.inbox.watches.isEmpty)
            }.padding(14)
            Divider()
            if repos {
                repositories
            } else if radar.inbox.activity.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "tray").font(.largeTitle).foregroundStyle(.secondary)
                    Text("No new activity").font(.headline)
                    Text("Watching \(radar.inbox.watches.count) repositories for comments, approvals, mentions and review requests.")
                        .foregroundStyle(.secondary).multilineTextAlignment(.center)
                }.padding(28)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(radar.inbox.activity) { event in
                            row(event)
                            Divider().padding(.leading, 36)
                        }
                    }
                }.frame(height: 350)
            }
            if !radar.errors.isEmpty && !repos {
                Button("Check failed for \(radar.errors.count) repositories · View details") { managing = true }
                    .buttonStyle(.link).padding(8)
            }
            if radar.muted {
                Text("Banners are off in System Settings → Notifications.")
                    .font(.caption).foregroundStyle(.secondary).padding(8)
            }
            Divider()
            HStack {
                if let date = radar.inbox.watches.compactMap(\.lastCheck).min() {
                    Text("Checked \(date, style: .time)").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if !radar.inbox.unread.isEmpty {
                    Button("Mark all read", action: radar.markAllRead)
                }
                Button("Quit") { NSApplication.shared.terminate(nil) }.keyboardShortcut("q")
            }.padding(12)
        }.frame(width: 380)
    }

    private var repositories: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Watch a GitHub repository").font(.headline)
            HStack {
                TextField("owner/repo or GitHub URL", text: $radar.input)
                    .onSubmit { Task { await radar.add() } }
                    .disabled(radar.busy)
                Button("Add") { Task { await radar.add() } }
                    .disabled(radar.input.isEmpty || radar.busy)
            }
            Text("Only activity after you add a repository appears here.")
                .font(.caption).foregroundStyle(.secondary)
            if let error = radar.addingError { Text(error).foregroundStyle(.red) }
            if !radar.inbox.watches.isEmpty {
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(radar.inbox.watches) { watch in
                            HStack {
                                Text(watch.id).lineLimit(1).truncationMode(.middle).help(watch.id)
                                Spacer()
                                Button { radar.remove(watch.id) } label: {
                                    Image(systemName: "minus.circle")
                                }.buttonStyle(.plain).disabled(radar.busy).help("Stop watching and clear activity")
                            }
                            if let error = radar.errors[watch.id] {
                                Text(error).font(.caption).foregroundStyle(.red)
                            }
                        }
                    }.padding(.vertical, 4)
                }.frame(height: min(250, CGFloat(radar.inbox.watches.count * 30 + radar.errors.count * 90)))
            }
        }.padding(14)
    }

    private func row(_ event: Activity) -> some View {
        let unread = radar.inbox.unread.contains(event.id)
        return Button { radar.open(event.id, url: event.url) } label: {
            HStack(alignment: .top, spacing: 10) {
                Circle().fill(unread ? Color.accentColor : .clear).frame(width: 8, height: 8).padding(.top, 4)
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(event.kind.rawValue).fontWeight(.semibold)
                        Text("@\(event.actor)").lineLimit(1)
                        Spacer()
                        Text(event.date, style: .relative).font(.caption).foregroundStyle(.secondary)
                    }
                    Text(event.title).lineLimit(2).multilineTextAlignment(.leading)
                    Text("\(event.repository) #\(event.number)").font(.caption).foregroundStyle(.secondary)
                }
            }.padding(12).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
}
