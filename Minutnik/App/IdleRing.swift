import SwiftUI

struct IdleRing: View {
    let label: String
    @Environment(\.palette) private var palette

    var body: some View {
        ZStack {
            Circle()
                .strokeBorder(Color(palette.track), lineWidth: 18)
                .frame(maxWidth: 288)
            Text(label)
                .font(.largeTitle.bold())
                .accessibilityIdentifier("session.phase")
        }
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: .infinity)
    }
}
