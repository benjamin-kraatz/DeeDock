import AppKit

/// A native drag of Flix items: Flix Pick drags a row into the picker beside it.
///
/// Files travel as plain file URLs, so every app (and every DOKK drop target) receives exactly what
/// a Finder drag would give it. Items without a path (link rows an older history may hold) are not
/// draggable. The session reports pointer movement and its end, with whether the destination
/// accepted it, and keeps itself alive until AppKit ends it.
@MainActor
final class FlixDragSession: NSObject, NSDraggingSource {
    private let moved: (CGPoint) -> Void
    private let ended: (_ accepted: Bool, _ point: CGPoint) -> Void
    private var retained: FlixDragSession?

    private init(moved: @escaping (CGPoint) -> Void, ended: @escaping (Bool, CGPoint) -> Void) {
        self.moved = moved
        self.ended = ended
    }

    /// Starts a drag of `items`.
    ///
    /// - Parameters:
    ///   - icons: Drag images by item; the type icon is used when missing.
    ///   - moved: Each pointer move, in screen coordinates.
    ///   - ended: Once, with whether a destination took the drop.
    /// - Returns: False when nothing in `items` can be dragged.
    @discardableResult
    static func begin(items: [FlixItem], icons: [FlixItem.ID: NSImage], from view: NSView, event: NSEvent,
                      moved: @escaping (CGPoint) -> Void,
                      ended: @escaping (Bool, CGPoint) -> Void) -> Bool {
        let draggable = items.filter { $0.url != nil && $0.link == nil }
        guard !draggable.isEmpty else { return false }
        let session = FlixDragSession(moved: moved, ended: ended)
        let origin = view.convert(event.locationInWindow, from: nil)
        let size: CGFloat = 52
        var dragItems: [NSDraggingItem] = []
        for (index, item) in draggable.enumerated() {
            guard let url = item.url else { continue }
            let pasteboard = NSPasteboardItem()
            pasteboard.setString(url.absoluteString, forType: .fileURL)
            let dragItem = NSDraggingItem(pasteboardWriter: pasteboard)
            let icon = icons[item.id] ?? FlixIconProvider.typeIcon(for: item)
            // Fan the icons a little so several items read as a stack.
            let offset = CGFloat(min(index, 4)) * 5
            dragItem.setDraggingFrame(CGRect(x: origin.x - size / 2 + offset, y: origin.y - size / 2 - offset,
                                             width: size, height: size), contents: icon)
            dragItems.append(dragItem)
        }
        let dragging = view.beginDraggingSession(with: dragItems, event: event, source: session)
        dragging.animatesToStartingPositionsOnCancelOrFail = true
        dragging.draggingFormation = draggable.count > 1 ? .pile : .none
        session.retained = session
        return true
    }

    func draggingSession(_ session: NSDraggingSession,
                         sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        // Inside DOKK (a dock tile) the receiver decides; elsewhere behave as Finder does, so Finder
        // moves on the same volume and copies across volumes.
        context == .withinApplication ? [.copy, .move, .generic] : [.copy, .move, .link, .generic]
    }

    func draggingSession(_ session: NSDraggingSession, movedTo screenPoint: NSPoint) {
        moved(screenPoint)
    }

    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
        ended(!operation.isEmpty, screenPoint)
        retained = nil
    }
}
