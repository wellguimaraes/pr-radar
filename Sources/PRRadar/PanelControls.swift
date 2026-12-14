import SwiftUI

enum PanelTab: String, CaseIterable {
    case events = "Events"
    case pulls = "Pull Requests"
}

extension Color {
    static let panelSurface = Color(nsColor: .controlBackgroundColor).opacity(0.85)
    static let panelAccent = Color(nsColor: NSColor(name: nil) { appearance in
        let dark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        return .systemIndigo.blended(withFraction: dark ? 0.48 : 0.22, of: dark ? .white : .black) ?? .systemIndigo
    })
}

struct RadarMark: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.indigo.gradient)
            LucideIcon(.radar, size: .logo).foregroundStyle(.white)
        }
        .frame(width: 28, height: 28)
        .accessibilityHidden(true)
    }
}

struct PanelHeader: View {
    @ObservedObject var radar: Radar
    @Binding var tab: PanelTab

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                RadarMark()
                Text("PR Radar").font(.system(size: 17, weight: .bold)).tracking(-0.4)
                Spacer()
                Button { Task { await radar.refresh() } } label: {
                    if radar.busy { LoadingIcon() }
                    else { LucideIcon(.rotateCW) }
                }
                .buttonStyle(PanelButtonStyle())
                .disabled(radar.busy)
                .accessibilityLabel("Check now")
                .help("Check now")
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 5)
            PanelTabs(selection: $tab, choices: PanelTab.allCases) { item in
                HStack(spacing: 7) {
                    LucideIcon(item == .events ? .inbox : .gitPullRequest)
                        .accessibilityHidden(true)
                    Text(item.rawValue)
                    let unread = radar.inbox.unread.count
                    if item == .events && unread > 0 {
                        Text("\(unread)")
                            .font(.system(size: 11, weight: .semibold).monospacedDigit())
                            .foregroundStyle(.white)
                            .padding(.horizontal, 5)
                            .frame(minWidth: 18, minHeight: 18)
                            .background(Color.indigo, in: Capsule())
                            .accessibilityLabel("\(unread) unread")
                    }
                }
            }
        }
        .background(Color.panelSurface)
        .overlay(alignment: .bottom) { Divider().opacity(0.65) }
    }
}

struct PanelTabs<Choice: Hashable, Label: View>: View {
    @Binding var selection: Choice
    let choices: [Choice]
    @ViewBuilder let label: (Choice) -> Label
    @Namespace private var underline
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 0) {
            ForEach(choices, id: \.self) { tab in
                let active = selection == tab
                Button { selection = tab } label: {
                    label(tab)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(active ? Color.panelAccent : .primary.opacity(0.7))
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .contentShape(Rectangle())
                        .overlay(alignment: .bottom) {
                            if active {
                                Capsule().fill(Color.panelAccent).frame(height: 2)
                                    .matchedGeometryEffect(id: "tab", in: underline)
                            }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(active ? .isSelected : [])
            }
        }
        .padding(.horizontal, 12)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.17), value: selection)
    }
}

struct PanelFooter: View {
    @ObservedObject var radar: Radar
    let showingEvents: Bool
    let openRepositories: (() -> Void)?

    var body: some View {
        HStack(spacing: 4) {
            checkStatus
                .font(.system(size: 12))
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer(minLength: 0)
            if showingEvents && !radar.inbox.unread.isEmpty {
                Button(action: radar.markAllRead) {
                    HStack(spacing: 5) {
                        LucideIcon(.check)
                        Text("Mark all read")
                    }
                }
                .buttonStyle(PanelButtonStyle())
                .foregroundStyle(Color.panelAccent)
                Divider().frame(height: 16).padding(.horizontal, 3)
            }
            if let openRepositories {
                Button(action: openRepositories) {
                    LucideIcon(.folderGit)
                }
                .help("Repositories")
                .accessibilityLabel("Repositories")
            }
            Button { Task { await radar.testNotification() } } label: {
                LucideIcon(.bell)
            }
            .help("Send a test notification with sound")
            .accessibilityLabel("Send a test notification")
            Button { NSApplication.shared.terminate(nil) } label: {
                LucideIcon(.power)
            }
            .help("Quit PR Radar (⌘Q)")
            .accessibilityLabel("Quit PR Radar")
            .keyboardShortcut("q")
        }
        .buttonStyle(PanelButtonStyle())
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(Color.panelSurface)
        .overlay(alignment: .top) { Divider().opacity(0.65) }
    }

    @ViewBuilder private var checkStatus: some View {
        if !radar.errors.isEmpty, let openRepositories {
            Button(action: openRepositories) {
                HStack(spacing: 5) {
                    LucideIcon(.triangleAlert, size: .detail).foregroundStyle(.orange)
                    Text(radar.errors.count == 1 ? "1 check failed" : "\(radar.errors.count) checks failed")
                    LucideIcon(.chevronRight, size: .badge)
                }
            }
            .help("View failed checks in Repositories")
        } else if radar.busy {
            HStack(spacing: 6) {
                Circle().fill(Color.panelAccent).frame(width: 7, height: 7)
                Text("Checking…")
            }
        } else if !radar.errors.isEmpty {
            HStack(spacing: 5) {
                LucideIcon(.triangleAlert, size: .detail)
                Text("Check failed")
            }
        } else if let date = radar.inbox.watches.compactMap(\.lastCheck).min() {
            HStack(spacing: 6) {
                Circle().fill(.green).frame(width: 7, height: 7)
                Text("Checked \(date, style: .time)")
            }
        }
    }
}

struct PanelButtonStyle: ButtonStyle {
    @State private var hovering = false
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        configuration.label
            .font(.system(size: 13, weight: .medium))
            .padding(.horizontal, 6)
            .frame(minWidth: 28, minHeight: 28)
            .contentShape(shape)
            .background(.primary.opacity(configuration.isPressed ? 0.12 : hovering && enabled ? 0.06 : 0), in: shape)
            .onHover { hovering = $0 }
    }
}
