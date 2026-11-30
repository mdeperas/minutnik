import SwiftUI

struct FigureMatch: ViewModifier {
    let id: String
    let space: Namespace.ID
    let isSource: Bool
    let enabled: Bool

    func body(content: Content) -> some View {
        if enabled {
            content.matchedGeometryEffect(id: id, in: space, isSource: isSource)
        } else {
            content
        }
    }
}
