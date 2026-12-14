import AppKit

/// Converts between AppKit's global screen space and the Quartz/Accessibility space.
///
/// Quartz and AX share a top-left origin on the main display (`CGMainDisplayID`, the menu-bar
/// display). AppKit's origin is that display's bottom-left. The flip axis is the main display's
/// AppKit `maxY`, including when that display is not `NSScreen.screens.first` and when other
/// displays are taller or stacked. Flipping by the display under the pointer uses the wrong axis
/// in those arrangements.
nonisolated enum GlobalDisplayGeometry {
    /// Flips a Quartz/AX frame into AppKit's global space, or back: the conversion is its own inverse.
    static func appKit(_ frame: CGRect, primaryTop: CGFloat) -> CGRect {
        CGRect(x: frame.minX, y: primaryTop - frame.maxY, width: frame.width, height: frame.height)
    }

    static func screenID(_ screen: NSScreen) -> UInt32? {
        let value = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")]
        if let number = value as? NSNumber { return number.uint32Value }
        return value as? UInt32
    }

    /// The menu-bar display. Quartz window bounds and AX positions are measured from its top-left.
    static func mainScreen(among screens: [NSScreen] = NSScreen.screens) -> NSScreen? {
        let main = CGMainDisplayID()
        return screens.first { screenID($0) == main } ?? screens.first
    }

    static func mainDisplayTop(among screens: [NSScreen] = NSScreen.screens) -> CGFloat {
        mainScreen(among: screens)?.frame.maxY ?? 0
    }

    /// Converts a global AppKit point to the Quartz space used by `CGWindow` bounds.
    /// X is shared. Y is the distance below the main display's top, so a point on a
    /// secondary display keeps that display's global X and its signed Quartz Y.
    static func quartz(fromAppKit point: CGPoint, screens: [NSScreen] = NSScreen.screens) -> CGPoint {
        CGPoint(x: point.x, y: mainDisplayTop(among: screens) - point.y)
    }
}
