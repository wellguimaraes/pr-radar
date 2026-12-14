import SwiftUI

struct ShadowScrollView<Content: View>: View {
    @ViewBuilder let content: Content
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ScrollView {
            content.anchorPreference(key: ContentBounds.self, value: .bounds) { $0 }
        }
        .scrollIndicators(.never)
        .overlayPreferenceValue(ContentBounds.self) { anchor in
            GeometryReader { viewport in
                if let anchor {
                    let frame = viewport[anchor]
                    let height = viewport.size.height
                    if frame.height > height {
                        VStack(spacing: 0) {
                            shadow(from: .top, to: .bottom, overflow: -frame.minY)
                            Spacer(minLength: 0)
                            shadow(from: .bottom, to: .top, overflow: frame.maxY - height)
                        }
                    }
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    private func shadow(from start: UnitPoint, to end: UnitPoint, overflow: CGFloat) -> some View {
        let depth: CGFloat = 14
        let strength = scheme == .dark ? 0.42 : 0.14
        return LinearGradient(
            colors: [.black.opacity(strength), .black.opacity(strength * 0.25), .clear],
            startPoint: start, endPoint: end
        )
        .frame(height: depth)
        .opacity(min(1, max(0, overflow / depth)))
    }
}

private struct ContentBounds: PreferenceKey {
    static var defaultValue: Anchor<CGRect>? { nil }
    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = nextValue() ?? value
    }
}
