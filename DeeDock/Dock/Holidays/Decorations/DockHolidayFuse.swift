import SwiftUI

/// The midnight countdown's fuse: a spark that burns along the top of the dock over the last ten
/// seconds of 31 December, from the leading end to the trailing end, with a fading trail.
///
/// Its position comes from the wall clock, not from accumulated frame time, so a stalled or late
/// frame still puts it where the countdown is. The digits and the volley at midnight are drawn by
/// the fireworks panel over the whole screen.
struct DockHolidayFuse {
    private struct TrailPoint {
        let point: CGPoint
        let time: Double
    }

    private var trail: [TrailPoint] = []
    /// The burning point this frame, or nil when the fuse is not lit.
    private(set) var head: CGPoint?

    /// Moves the spark to `progress` of the way along the dock.
    /// - Parameter progress: 0 at 23:59:50 to 1 at midnight; nil outside the countdown.
    mutating func step(_ frame: DockHolidayFrame, progress: Double?) {
        guard let progress, progress >= 0, progress < 1, frame.animates,
              let first = frame.surfaces.first, let last = frame.surfaces.last else {
            head = nil
            trail.removeAll()
            return
        }
        let x = first.minX + (last.maxX - first.minX) * CGFloat(progress)
        let y = frame.surfaceIndex(atX: x).map { frame.snowTop(atX: x, surface: $0) - 2 } ?? first.minY + 4
        let point = CGPoint(x: x, y: y)
        head = point
        trail.append(TrailPoint(point: point, time: frame.time))
        trail.removeAll { frame.time - $0.time > 1.6 }
    }

    func draw(in context: inout GraphicsContext, frame: DockHolidayFrame) {
        guard let head else { return }
        var glow = context
        glow.blendMode = .plusLighter
        for (previous, point) in zip(trail, trail.dropFirst()) {
            let alpha = max(0, 1 - (frame.time - point.time) / 1.6)
            var segment = Path()
            segment.move(to: previous.point)
            segment.addLine(to: point.point)
            glow.stroke(segment, with: .color(Color(red: 1, green: 0.588, blue: 0.235).opacity(0.5 * alpha)),
                        style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
        }
        glow.fill(Path(ellipseIn: CGRect(x: head.x - 16, y: head.y - 16, width: 32, height: 32)),
                  with: .radialGradient(Gradient(stops: [
                      .init(color: Color(red: 1, green: 0.941, blue: 0.784), location: 0),
                      .init(color: Color(red: 1, green: 0.667, blue: 0.275).opacity(0.7), location: 0.3),
                      .init(color: Color(red: 1, green: 0.471, blue: 0.157).opacity(0), location: 1),
                  ]), center: head, startRadius: 0, endRadius: 16))
    }
}
