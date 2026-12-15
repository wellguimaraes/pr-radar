import SwiftUI
import RadarCore

@main
struct PRRadarApp: App {
    @StateObject private var radar = Radar()

    var body: some Scene {
        MenuBarExtra {
            Panel(radar: radar)
        } label: {
            let count = radar.unread.count
            let icon: Lucide = radar.errors.isEmpty ? .radar : .triangleAlert
            if let image = icon.menuBarImage {
                image.accessibilityLabel("PR Radar")
            } else {
                Text("PR Radar")
            }
            if count > 0 { Text("\(count)") }
        }
        .menuBarExtraStyle(.window)
    }
}

struct Panel: View {
    @ObservedObject var radar: Radar
    @State private var tab: PanelTab = .events
    @State private var managing = false
    @State private var panelHeight = heightForDisplay()
    private var repos: Bool { managing || radar.inbox.watches.isEmpty }

    private static func heightForDisplay(_ screen: NSScreen? = nil) -> CGFloat {
        // The Dock changes visibleFrame when it moves between displays.
        let display = screen ?? NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
        return ((display?.frame.height ?? 1000) / 2).rounded()
    }

    var body: some View {
        VStack(spacing: 0) {
            if !repos {
                PanelHeader(radar: radar, tab: $tab) { managing = true }
            }
            if repos {
                RepositoryPicker(radar: radar) { managing = false }
            } else if tab == .pulls {
                PullRequestList(radar: radar)
            } else if !radar.cards.contains(where: \.showsInEvents) {
                VStack(spacing: 8) {
                    LucideIcon(.inbox, size: .emptyState).foregroundStyle(.secondary)
                    Text("No new activity").font(.headline)
                    Text("Watching for comments, approvals, mentions and review requests.")
                        .foregroundStyle(.secondary).multilineTextAlignment(.center)
                }
                .padding(28)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                PullCardList(radar: radar, stacks: PullStack.group(radar.cards, showing: \.showsInEvents), tab: .events)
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
            PanelFooter(radar: radar, showingEvents: tab == .events && !repos,
                        openRepositories: repos ? nil : { managing = true })
        }
        .frame(width: 404, height: panelHeight)
        .onAppear { panelHeight = Self.heightForDisplay() }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { note in
            if let screen = (note.object as? NSWindow)?.screen {
                panelHeight = Self.heightForDisplay(screen)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)) { _ in
            panelHeight = Self.heightForDisplay(NSApp.keyWindow?.screen)
        }
        .task { await radar.checkNotifications() }
        .background(Color(nsColor: .windowBackgroundColor.withAlphaComponent(1)).ignoresSafeArea())
    }
}
