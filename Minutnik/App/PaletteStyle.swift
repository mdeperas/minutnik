import SwiftUI

extension Color {
    init(_ look: LookColor) {
        self.init(red: look.red, green: look.green, blue: look.blue, opacity: look.alpha)
    }
}

extension EnvironmentValues {
    @Entry var palette: Palette = .night
}
