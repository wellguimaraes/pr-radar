import SwiftUI

enum PanelTab: String, CaseIterable {
    case events = "Events"
    case pulls = "Pull Requests"
}

private extension Color {
    static let panelSurface = Color(nsColor: .controlBackgroundColor).opacity(0.85)
    static let panelAccent = Color(nsColor: NSColor(name: nil) { appearance in
        let dark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        return .systemIndigo.blended(withFraction: dark ? 0.48 : 0.22, of: dark ? .white : .black) ?? .systemIndigo
    })
}

private struct RadarMark: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.indigo.gradient)
            Circle().stroke(.white.opacity(0.65), lineWidth: 1.2).frame(width: 19, height: 19)
            Circle().stroke(.white.opacity(0.45), lineWidth: 1).frame(width: 10, height: 10)
            Capsule().fill(.white).frame(width: 1.6, height: 11)
                .offset(y: -5).rotationEffect(.degrees(45))
            Circle().fill(.white).frame(width: 4, height: 4)
            Circle().fill(.white).frame(width: 3.5, height: 3.5).offset(x: -6, y: 3)
        }
        .frame(width: 28, height: 28)
        .accessibilityHidden(true)
    }
}

struct PanelHeader: View {
    @ObservedObject var radar: Radar
    @Binding var tab: PanelTab
    let showingRepositories: Bool
    let cancelRepositories: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                RadarMark()
                Text("PR Radar").font(.system(size: 17, weight: .bold)).tracking(-0.4)
                Spacer()
                if !showingRepositories {
                    Button { Task { await radar.refresh() } } label: {
                        ZStack {
                            Image(systemName: "arrow.clockwise").opacity(radar.busy ? 0 : 1)
                            if radar.busy { ProgressView().controlSize(.small) }
                        }
                    }
                    .buttonStyle(PanelButtonStyle())
                    .disabled(radar.busy)
                    .accessibilityLabel("Check now")
                    .help("Check now")
                } else if !radar.inbox.watches.isEmpty {
                    Button("Cancel", action: cancelRepositories)
                        .buttonStyle(PanelButtonStyle(outlined: true))
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, showingRepositories ? 14 : 5)
            if !showingRepositories {
                PanelTabs(selection: $tab, unread: radar.inbox.unread.count)
            }
        }
        .background(Color.panelSurface)
        .overlay(alignment: .bottom) { Divider().opacity(0.65) }
    }
}

private struct PanelTabs: View {
    @Binding var selection: PanelTab
    let unread: Int
    @Namespace private var underline
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 0) {
            ForEach(PanelTab.allCases, id: \.self) { tab in
                let active = selection == tab
                Button { selection = tab } label: {
                    HStack(spacing: 7) {
                        if tab == .events {
                            Image(systemName: "tray").accessibilityHidden(true)
                        } else {
                            pullRequestIcon
                        }
                        Text(tab.rawValue)
                        if tab == .events && unread > 0 {
                            Text("\(unread)")
                                .font(.system(size: 11, weight: .semibold).monospacedDigit())
                                .foregroundStyle(.white)
                                .padding(.horizontal, 5)
                                .frame(minWidth: 18, minHeight: 18)
                                .background(Color.indigo, in: Capsule())
                                .accessibilityLabel("\(unread) unread")
                        }
                    }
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

    private var pullRequestIcon: some View {
        Path { path in
            for (x, y) in [(0.75, 0.75), (0.75, 9.75), (9.75, 9.75)] {
                path.addEllipse(in: CGRect(x: x, y: y, width: 3.5, height: 3.5))
            }
            path.move(to: CGPoint(x: 2.5, y: 4.25))
            path.addLine(to: CGPoint(x: 2.5, y: 9.75))
            path.move(to: CGPoint(x: 11.5, y: 9.75))
            path.addLine(to: CGPoint(x: 11.5, y: 5))
            path.addQuadCurve(to: CGPoint(x: 9, y: 2.5), control: CGPoint(x: 11.5, y: 2.5))
            path.addLine(to: CGPoint(x: 7, y: 2.5))
            path.addLines([CGPoint(x: 9, y: 0.5), CGPoint(x: 7, y: 2.5), CGPoint(x: 9, y: 4.5)])
        }
        .stroke(style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round))
        .frame(width: 14, height: 14)
        .accessibilityHidden(true)
    }
}

struct PanelFooter: View {
    @ObservedObject var radar: Radar
    let showingEvents: Bool
    let openRepositories: (() -> Void)?

    private static let repositoriesIcon = Bundle.main.url(forResource: "folder-git-2", withExtension: "svg")
        .flatMap { NSImage(contentsOf: $0) }
        .map { Image(nsImage: $0) } ?? Image(systemName: "folder")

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
                    Label("Mark all read", systemImage: "checkmark")
                }
                .buttonStyle(PanelButtonStyle())
                .foregroundStyle(Color.panelAccent)
                Divider().frame(height: 16).padding(.horizontal, 3)
            }
            if let openRepositories {
                Button(action: openRepositories) {
                    Self.repositoriesIcon
                        .renderingMode(.template)
                        .resizable()
                        .frame(width: 17, height: 17)
                }
                .help("Repositories")
                .accessibilityLabel("Repositories")
            }
            Button { Task { await radar.testNotification() } } label: {
                Image(systemName: "bell")
            }
            .help("Send a test notification with sound")
            .accessibilityLabel("Send a test notification")
            Button { NSApplication.shared.terminate(nil) } label: {
                Image(systemName: "power")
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
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                    Text(radar.errors.count == 1 ? "1 check failed" : "\(radar.errors.count) checks failed")
                    Image(systemName: "chevron.right").font(.caption2)
                }
            }
            .help("View failed checks in Repositories")
        } else if radar.busy {
            HStack(spacing: 6) {
                Circle().fill(Color.panelAccent).frame(width: 7, height: 7)
                Text("Checking…")
            }
        } else if !radar.errors.isEmpty {
            Label("Check failed", systemImage: "exclamationmark.triangle")
        } else if let date = radar.inbox.watches.compactMap(\.lastCheck).min() {
            HStack(spacing: 6) {
                Circle().fill(.green).frame(width: 7, height: 7)
                Text("Checked \(date, style: .time)")
            }
        }
    }
}

struct PanelButtonStyle: ButtonStyle {
    var outlined = false
    @State private var hovering = false
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        configuration.label
            .font(.system(size: 13, weight: .medium))
            .padding(.horizontal, outlined ? 10 : 6)
            .frame(minWidth: 28, minHeight: 28)
            .contentShape(shape)
            .background(.primary.opacity(configuration.isPressed ? 0.12 : hovering && enabled ? 0.06 : 0), in: shape)
            .overlay { if outlined { shape.strokeBorder(.primary.opacity(0.14)) } }
            .onHover { hovering = $0 }
    }
}
