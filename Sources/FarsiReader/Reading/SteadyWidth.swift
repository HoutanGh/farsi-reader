import SwiftUI

/// Keeps a chat's text still while the sidebar slides open or shut, then fits it to the new width once.
///
/// Laying out a whole chat takes longer than a frame, so doing it at every step of the slide made the
/// slide stutter. The text stays by the window's right edge, which doesn't move, so nothing in it has to
/// be placed or drawn again meanwhile. Dragging the window's edge still changes the width as it goes.
struct SteadyWidth: ViewModifier {
    struct Slide {
        /// The width the text is laid out for.
        var width: CGFloat?
        var isSliding = false
    }

    @Binding var slide: Slide
    @State private var available: CGFloat = 0
    @State private var lastChange = ContinuousClock.now

    /// A little longer than the sidebar takes.
    private static var duration: Duration { .milliseconds(280) }

    func body(content: Content) -> some View {
        content
            // Otherwise macOS looks through every message for the one under the pointer, at each step.
            .allowsHitTesting(!slide.isSliding)
            .steady(slide)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width in
                available = width
                lastChange = .now
                if slide.width == nil || NSApp.windows.contains(where: \.inLiveResize) {
                    slide.width = width
                } else if slide.width != width {
                    slide.isSliding = true
                }
            }
            .task(id: slide.isSliding) {
                guard slide.isSliding else { return }
                try? await Task.sleep(for: Self.duration)
                while !Task.isCancelled, .now - lastChange < .milliseconds(50) {
                    try? await Task.sleep(for: .milliseconds(20))
                }
                slide = Slide(width: available)
            }
    }
}

extension View {
    /// Lines this up with the text during a slide.
    func steady(_ slide: SteadyWidth.Slide) -> some View {
        frame(width: slide.width)
            // The minimum lets this be narrower than its content for as long as the slide takes.
            .frame(minWidth: 0, maxWidth: .infinity, alignment: .trailing)
    }
}
