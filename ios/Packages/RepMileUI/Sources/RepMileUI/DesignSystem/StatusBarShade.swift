import SwiftUI

/// The status bar's band over a scrolling screen (#163 P20): scrolled content never shows under the clock and the battery. The band repeats
/// what is behind the page at rest (the app background and the screen's light), so at the top of the scroll nothing changes.
struct StatusBarShade: View {
    let glow: Color
    var body: some View {
        GeometryReader { g in
            let h = g.safeAreaInsets.top
            ZStack(alignment: .top) {
                RM.Palette.fundoApp
                RMGlow(color: glow).offset(y: h)
            }
            .frame(width: g.size.width, height: h, alignment: .top)
            .clipped()
            .offset(y: -h)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
