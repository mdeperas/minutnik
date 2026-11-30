import SwiftUI

struct MusicNote: View {
    let muted: Bool

    var body: some View {
        ZStack {
            NoteShape().fill()
            if muted { SlashShape().stroke(style: StrokeStyle(lineWidth: 2.2 * 22 / 24, lineCap: .round)) }
        }
        .frame(width: 22, height: 22)
    }
}

private struct NoteShape: Shape {
    func path(in box: CGRect) -> Path {
        let unit = box.width / 24
        func point(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * unit, y: y * unit) }
        var note = Path()
        note.addEllipse(in: CGRect(x: 4.6 * unit, y: 14.5 * unit, width: 7.6 * unit, height: 6.2 * unit))
        note.addRect(CGRect(x: 10.4 * unit, y: 3.5 * unit, width: 1.9 * unit, height: 14.1 * unit))
        note.addLines([point(12.3, 3.5), point(19.5, 2), point(19.5, 6.2), point(12.3, 7.9)])
        note.closeSubpath()
        return note
    }
}

private struct SlashShape: Shape {
    func path(in box: CGRect) -> Path {
        let unit = box.width / 24
        var slash = Path()
        slash.move(to: CGPoint(x: 3 * unit, y: 3 * unit))
        slash.addLine(to: CGPoint(x: 21 * unit, y: 21 * unit))
        return slash
    }
}
