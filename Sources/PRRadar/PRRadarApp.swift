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
    private enum Tab { case events, pulls }
    @State private var tab: Tab = .events
    @State private var managing = false
    @State private var panelHeight = heightForDisplay()
    private var repos: Bool { managing || radar.inbox.watches.isEmpty }

    private static func heightForDisplay() -> CGFloat {
        // Before the menu opens, the key window can belong to a different display.
        let pointer = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(pointer) } ?? NSScreen.main
        return (screen?.visibleFrame.height ?? 1000) / 2
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("PR Radar").font(.title3.bold())
                Spacer()
                if radar.busy { ProgressView().controlSize(.small) }
                if !repos {
                    Button { Task { await radar.refresh() } } label: {
                        Image(systemName: "arrow.clockwise")
                    }.help("Check now").disabled(radar.busy)
                    Button("Repositories") { managing = true }
                } else if !radar.inbox.watches.isEmpty {
                    Button("Cancel") { managing = false }
                }
            }.padding(14)
            Divider()
            if !repos {
                Picker("View", selection: $tab) {
                    Text("Events").tag(Tab.events)
                    Text("Pull Requests").tag(Tab.pulls)
                }
                .labelsHidden().pickerStyle(.segmented)
                .padding(.horizontal, 12).padding(.vertical, 8)
            }
            if repos {
                RepositoryPicker(radar: radar) { managing = false }
            } else if tab == .pulls {
                PullRequestList(radar: radar)
            } else if radar.inbox.activity.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "tray").font(.largeTitle).foregroundStyle(.secondary)
                    Text("No new activity").font(.headline)
                    Text("Watching for comments, approvals, mentions and review requests.")
                        .foregroundStyle(.secondary).multilineTextAlignment(.center)
                }
                .padding(28)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                PullCardList(radar: radar, stacks: PullStack.group(radar.cards) { !$0.rows.isEmpty }, showArchive: false)
            }
            if !radar.errors.isEmpty && !repos {
                Button("Check failed for \(radar.errors.count) repositories · View details") { managing = true }
                    .buttonStyle(.link).padding(8)
            }
            if let warning = radar.notificationWarning {
                HStack {
                    Text(warning)
                    Button("Open Settings") {
                        if let id = Bundle.main.bundleIdentifier,
                           let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension?id=\(id)") {
                            NSWorkspace.shared.open(url)
                        }
                    }.buttonStyle(.link)
                }.font(.caption).padding(8)
            }
            if let error = radar.notificationError {
                Text(error).font(.caption).foregroundStyle(.red).padding(8)
            }
            Divider()
            HStack {
                if let date = radar.inbox.watches.compactMap(\.lastCheck).min() {
                    Text("Checked \(date, style: .time)").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if tab == .events && !repos && !radar.inbox.unread.isEmpty {
                    Button("Mark all read", action: radar.markAllRead)
                }
                Button { Task { await radar.testNotification() } } label: {
                    Image(systemName: "bell")
                }.help("Send a test notification with sound")
                Button("Quit") { NSApplication.shared.terminate(nil) }.keyboardShortcut("q")
            }.padding(12)
        }
        .frame(width: 404, height: panelHeight)
        .onAppear { panelHeight = Self.heightForDisplay() }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { note in
            if let screen = (note.object as? NSWindow)?.screen {
                panelHeight = screen.visibleFrame.height / 2
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)) { _ in
            panelHeight = NSApp.keyWindow?.screen.map { $0.visibleFrame.height / 2 } ?? Self.heightForDisplay()
        }
        .task { await radar.checkNotifications() }
        .background(Color(nsColor: .windowBackgroundColor.withAlphaComponent(1)).ignoresSafeArea())
    }
}
