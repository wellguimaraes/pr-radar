import SwiftUI

enum Lucide: String, CaseIterable {
    case archive, bell, check, circle, clock, inbox, layers, power, radar, search
    case atSign = "at-sign"
    case bookBookmark = "book-bookmark"
    case chevronDown = "chevron-down"
    case chevronLeft = "chevron-left"
    case chevronRight = "chevron-right"
    case circleCheck = "circle-check"
    case circleAlert = "circle-exclamation-point"
    case circleX = "circle-x"
    case folderGit = "folder-git-2"
    case gitMerge = "git-merge"
    case gitPullRequest = "git-pull-request"
    case gitPullRequestDraft = "git-pull-request-draft"
    case loader = "loader-circle"
    case messageSquare = "message-square"
    case rotateCW = "rotate-cw"
    case triangleAlert = "triangle-exclamation-point"
    case user = "user-round"
    case userClock = "user-round-clock"

    @MainActor private static let images: [Lucide: NSImage] = {
        var result: [Lucide: NSImage] = [:]
        for icon in allCases {
            guard let url = Bundle.main.url(forResource: icon.rawValue, withExtension: "svg"),
                  let source = NSImage(contentsOf: url) else {
                assertionFailure("Missing Lucide icon: \(icon.rawValue)")
                continue
            }
            result[icon] = source
        }
        return result
    }()

    @MainActor var image: Image? {
        Self.images[self].map { Image(nsImage: $0).renderingMode(.template) }
    }

    @MainActor var menuBarImage: Image? {
        // MenuBarExtra uses the intrinsic size. Keep the panel's original SVG intact.
        guard let source = Self.images[self]?.copy() as? NSImage else { return nil }
        source.isTemplate = true
        source.size = NSSize(width: 18, height: 18)
        return Image(nsImage: source).renderingMode(.template)
    }
}

struct LucideIcon: View {
    enum Size: CGFloat {
        case badge = 13
        case detail = 15
        case control = 17
        case logo = 20
        case emptyState = 30
    }

    let icon: Lucide
    let size: Size

    init(_ icon: Lucide, size: Size = .control) {
        self.icon = icon
        self.size = size
    }

    var body: some View {
        icon.image?.resizable().frame(width: size.rawValue, height: size.rawValue)
    }
}

struct LoadingIcon: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var spinning = false

    var body: some View {
        LucideIcon(.loader)
            .rotationEffect(.degrees(spinning && !reduceMotion ? 360 : 0))
            .animation(reduceMotion ? nil : .linear(duration: 0.85).repeatForever(autoreverses: false), value: spinning)
            .onAppear { spinning = true }
            .accessibilityLabel("Loading")
    }
}
