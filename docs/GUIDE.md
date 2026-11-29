# DOKK user guide

This guide describes every DOKK feature in detail. For a short overview, see the [README](../README.md). The [acceptance notes](ACCEPTANCE.md) record which behavior has been checked by hand and what still needs validation.

## Contents

- [Get started](#get-started)
- [Use the dock](#use-the-dock)
- [Arrange pins with drag-and-drop](#arrange-pins-with-drag-and-drop)
- [Open files and folders in an app](#open-files-and-folders-in-an-app)
- [Folder stacks](#folder-stacks)
- [Downloads and utility order](#downloads-and-utility-order)
- [DOKK Islands](#dokk-islands)
- [Shelf](#shelf)
- [Trash](#trash)
- [External drives](#external-drives)
- [Windows](#windows)
- [Local History](#local-history)
- [Session Capsules](#session-capsules)
- [Action Tiles](#action-tiles)
- [DOKK Hub](#dokk-hub)
- [Lookout](#lookout)
- [Flix Files](#flix-files)
- [App badges](#app-badges)
- [Notification Feed](#notification-feed)
- [Robi on your windows](#robi-on-your-windows)
- [App Health](#app-health)
- [Vapor](#vapor)
- [Plugins](#plugins)
- [DOKK Discovery](#dokk-discovery)
- [Settings](#settings)
- [App updates](#app-updates)

## Get started

DOKK starts as a menu-bar app without an icon in the macOS system Dock. DOKK appears in its own running-app section while Settings, Welcome, Badge Memory, or an update window is open, including minimized windows. Closing the last of these windows removes the running entry; dock panels and hover previews do not count. Clicking DOKK's icon brings an existing window forward. Your running-section visibility settings still apply. By default, each dock is centered above its display’s usable bottom edge, leaving room for the system Dock when macOS reserves that space. If the system Dock auto-hides, its transient reveal can overlap DOKK. [Tuck away the macOS Dock](#tuck-away-the-macos-dock) moves it out of the way with one click.

### BIG DIKK

For the week around 14 February, 21 July, 22 August, and 14 November, DOKK calls itself BIG DIKK. The week is that date and the three days on either side, in the Mac's local time. Menus, settings, About, release notes, and the menu-bar wordmark use BIG DIKK. The app file stays `DOKK.app`, and folders such as Pictures/DOKK Markups keep their names. A launch keeps the name it started with.

### First launch

The first time DOKK runs, a tour opens over the desktop. The docks are already live behind it, so every page describes something you can see. Seven pages: what DOKK is, a guide to hiding the macOS Dock, placement, running indicators, auto-hide, one dock per display, and a closing page with the launch-at-login toggle.

Closing the window counts as finishing. The tour does not reappear on the next launch, whether you completed it or dismissed it on the first page. Choose **Welcome to DOKK** from the menu-bar item or the app menu to see it again; reopening never changes what is stored.

Two pages can change something; the rest only demonstrate. The macOS Dock page can tuck the Dock away (see below). **Put it where you want it** lets you click a screen edge, which sets **Edge** in shared defaults and moves the docks immediately. It writes shared defaults only and leaves per-display overrides alone, so a display already overriding that control keeps its own value, and the change is reversible in Settings.

That page carries a prompt line under its illustration and its handles respond to the pointer. The prompt is the only signal that a page is interactive; pages without one do nothing when clicked.

The macOS Dock page opens **System Settings → Desktop & Dock** and reports whether the Dock is still holding desktop space, updating as you change it. The reading compares each screen's full and visible frames, so it reports what you see rather than a stored preference. Turning on *Automatically hide and show the Dock* releases the space and clears the status. Moving the Dock to another edge does not. The page can be skipped.

The same page offers **Tuck Away macOS Dock**, the one-click switch described in [Tuck away the macOS Dock](#tuck-away-the-macos-dock), next to the System Settings button. It is the only way DOKK writes the macOS Dock's preferences, and it does so only when you click it. Once the Dock is tucked away, the button becomes **Restore macOS Dock**. If you skip the page, nothing changes.

The illustrations use production code, not artwork. Placement runs the same `DockPlacement` calculation as a real dock, the running indicators are drawn by `DockIconIndicator` and `DockRunningIndicator`, and the auto-hide page is driven by the real `DockVisibilityController`. Reduce Motion holds a single frame on every page and cross-fades between them instead of sliding; Reduce Transparency uses opaque backgrounds. Only the visible page animates.

## Use the dock

- Click an icon to open or activate its application. Click the foreground application's icon to hide all of its windows; click again to show and activate it.
- In Appearance, choose **App icons** or **Line**. Line draws a white glyph for each known app and for DOKK's own tiles, and a colored glow while the pointer is over one. A Trash with items in it loses its lid and shows paper sticking out above the rim. An app with no glyph keeps the icon macOS provides. Each display can override the choice. **Line icons in the Hub's Apps tab** (on by default, available only with Line) draws the same glyphs on the Apps tab's tiles, search rows, and Open With list when the Hub opens from that dock, in the system text color so they stay legible on light glass. Rest the pointer on a Line glyph and it plays a short motion once: the Trash lid lifts or a crumpled ball drops into a full one, the Finder face blinks, the Xcode hammer strikes. More than two hundred glyphs have a motion of their own that fits the app, such as the Telegram plane darting forward or the Ghostty cursor blinking, and the rest draw themselves on or pop. Moving the keyboard selection onto a tile plays it too. A sweep along the dock is too quick to set the glyphs off, and an Apps tab result that appears already selected stays still. **Animate icons on hover** (on by default, available only with Line, per display) switches every motion off at once while keeping the glow. Reduce Transparency drops the glow and draws the glyph brighter; Reduce Motion shows it without a fade and keeps the glyph still.
- Hover to magnify nearby icons and see an app-name label. Running applications have a dot toward the selected screen edge by default. In Appearance, choose Dot, Bar, Square, Target Lock, Orbit, Stardust, Power Badge, or Hidden from the Running indicators gallery, in shared defaults or for an individual display.
- On macOS 27, an app can quit while processes it started keep running, such as an editor's helpers. The macOS Dock calls this *Running in Background*, and so does DOKK. The tile stays where it was and its indicator turns a muted gray, in every indicator style. Inside an island it takes a faint version of the island's tint, Stardust stops sparkling, and Hidden still shows nothing. The hover label reads **Running in Background** under the app's name, and VoiceOver reads the status as "Running in background". Clicking the tile opens the app again. The muted indicator crossfades to the running one and back; with Reduce Motion it changes at once. When the last of those processes ends, an unpinned tile leaves the dock and a pinned one loses its indicator. On other macOS versions, or if DOKK cannot read this information from macOS, these apps disappear from the dock when they quit, as they did before. [Running in Background](BACKGROUND-APPS.md) explains how DOKK reads the state.
- **Animate indicators** switches Stardust motion on. It is on by default, honours Reduce Motion, and stops while a dock is hidden or has faded out.
- Neon, Aura, and the withdrawn Metal styles (Plasma, Hologram, Solar Flare, Prism, Lava Chrome, Singularity, Glitch) load as Dot, rather than failing to load.
- Choose **Appearance → App launch animation** for Classic Bounce, Spring, Pulse, Wobble, Flip, or Indicator only. Classic Bounce is the default. Select a preset to preview it; shared defaults and per-display overrides are supported. Reduce Motion keeps the loading indicator.
- Right-click an app for opening and Finder commands, running-app commands, and **Pin** or **Unpin**. Running-app commands include Hide or Show, Bring All to Front, and cooperative Quit. One icon represents every matching regular process, so those commands apply to all matching instances. An app running in background offers **Stop Running in Background** where Quit would be, also as a VoiceOver action. It asks the remaining processes to quit, and after three seconds force-quits any that are still running. If the app has been reopened by then, nothing is stopped. Nothing is shown when the stop finds nothing to end; the tile simply keeps its muted indicator until the processes are gone. The item never appears for apps that are running normally or not at all, nor on systems where DOKK cannot read the background state. Pins belong to that display and persist across restarts; unpinned running apps remain visible on every dock until they quit. While a tile's context menu is open, the rest of the dock dims so you can tell which tile the menu belongs to. A line-icon dock keeps the tile's glow lit, and the hover label stays hidden until the menu closes. With Reduce Transparency, the other tiles darken instead of fading.
- A running app's context menu also shows the rows the app puts in its macOS Dock menu, such as **Open Developer Tool** in Xcode or **New Window** in a browser. They sit at the top of the menu and do what they do in the macOS Dock, submenus and disabled rows included. Apps add these rows only while running. This needs [Accessibility access](#permissions-and-window-menus) and a macOS Dock that is [tucked away](#tuck-away-the-macos-dock). macOS offers no way to ask an app for these rows directly, so DOKK reads them from the macOS Dock by opening its menu for a moment, which macOS would visibly flash on a Dock that is on screen. If the read fails or takes too long, the menu opens without them.
- Every tile's context menu that offers **Settings…** (apps, folders and Downloads, Shelf, Flix Files, the notification feed, and Trash) has **Auto-Hide** and **Position** with it: in the **Dock** submenu with grouped tile menus, or just above **Settings…** in the flat list. **Auto-Hide** turns [hiding](#auto-hide-and-activation-zones) on or off. **Position** moves the dock to the left, center, or right of a top or bottom edge, or to the top, center, or bottom of a side edge; the edge itself stays in Settings. Both change the value the display uses. A display with its own override in [Displays and inheritance](#displays-and-inheritance) changes just that override. Otherwise the shared default changes, along with every display that inherits it.
- Tile menus are grouped by default. An app's menu keeps the rows its macOS Dock menu adds at the top, then **Open** (only while the app is not running) and **Open Files…**. An **Options** submenu holds **Pin** or **Unpin**, **Move Left** and **Move Right** (Up and Down on a side dock), **Islands**, **Pin on Display…**, **Show in Finder**, **Fuse with another app…**, and **Badge details**. A **Dock** submenu holds **Auto-Hide**, **Position**, and **Settings…**. Hide or Show, Bring All to Front, and Quit (or Stop Running in Background) follow at the bottom while the app runs. Folders, Downloads, Shelf, Trash, Flix Files, and the notification feed keep their own rows and end with the same **Dock** submenu. Turn off **Settings → General → Tile Menus → Group tile menu items** to get the earlier flat list back; the setting applies to every display.
- Initially pinned apps are Finder, Safari, Mail, Calendar, and System Settings when installed. Newly opened regular apps join the running section automatically.
- Choose **Focus Dock** from the DOKK menu-bar item or app menu. It targets the enabled dock under the pointer, falling back to the primary enabled dock and then the first enabled display in Settings. Left/right arrows select an app on top and bottom docks; up/down arrows select an app on side docks. Return opens it, Space opens Window Peek for a running app, and Escape returns focus to the previous app. An outline marks the keyboard-selected icon, independently of running indicators. Only one dock has keyboard focus at a time; the command is disabled when all docks are disabled.
- Choose **Quit DOKK** from the menu-bar item or app menu to close it.

The default icons are 48 points, with 4-point item spacing and 6-point glass padding. Crowded docks reduce icon size to 32 points before scrolling along the dock, horizontally above or below, or vertically beside the display. Reduce Motion disables magnification, and Reduce Transparency uses an opaque native background.

Enabled docks stay visible by default; auto-hide is opt-in under Behavior.

## Arrange pins with drag-and-drop

- Drag a pinned app along the dock to reorder it. Drag a running app into the pinned section to pin it at that position. Running-only order remains automatic.
- Drop one or more application bundles or ordinary folders from Finder into the pinned section. Mixed app-and-folder batches are accepted in Finder order. The whole batch must be pinnable: plain files, packages, aliases, unreadable items, and DOKK itself reject the pin operation. Existing pins move into the dropped block; duplicate app identities and resolved folder locations appear only once.
- Drag an app onto another display’s DOKK to pin it there without removing the source pin. An existing destination pin moves to the chosen position.
- Drag a pin between 64 and 180 points outside its dock to see **Unpin**, then release to unpin it. Returning closer or pressing Escape cancels removal. Releasing over another DOKK that rejects the drop keeps the source pin. Running apps remain in the running section after unpinning; applications are never quit or deleted. A running app that is not pinned shows **Farther to Move** in this band, and releasing it there does nothing.
- After a drag-out unpin, a toast above the dock reads **Unpinned <App>** with an **Undo** button for 5 seconds. Undo puts the pin back at its old position on that display and saves it. Folders unpin the same way, without the toast.
- **Drop to Place**: drag an app icon 180 points or more from its dock and it unfolds into a glass outline of the app's window, with the window's top-left corner at the pointer. Release to open the app there, with its first window moved into place. For a running app the outline reads **Move Here**, and releasing moves its front window there and brings the app forward. Moving back within 180 points returns to Unpin. Drop to Place works for app icons only; folders, drives, and files keep their own drag behavior. Pressing Escape cancels the whole drag.
  - The outline starts from the running window's size, else the size the window had last time, else 900 × 600 points. Near a screen edge it shrinks (to no less than 320 × 220) and then moves to stay on screen. The dock's own space and the menu bar are kept clear.
  - **Window memory**: when you drag a closed app, a dashed outline marks where its window was last time (**Last here · yesterday**). Drop within 44 points of that outline's top-left corner to snap back to it (**Back Where It Was**). A running app shows its current window as **Now here**. DOKK stores only each app's last window frame, its display, and the date, on this Mac. It never stores window titles or contents. The frame is updated when a placement succeeds and when an app is deactivated or hidden.
  - **Tiling**: touch the left or right screen edge with the pointer to place the window in that half of the screen, or the top edge to fill the screen.
  - Hold **⇧** while placing to draw the size: the top-left corner stays where Shift was pressed, and the pointer sets the bottom-right corner.
  - After release, the outline stays in place and glows softly (**Opening Notes…**) until the window appears, then fades into it. If no window appears within about 10 seconds, it fades away and the app stays open where macOS put it.
  - Moving windows needs Accessibility access for DOKK. Without it, the outline reads **Open Normally**, and releasing opens the app, or brings a running app forward, without moving any window. DOKK never asks for the permission on its own.
  - Reduce Motion replaces the springs and the glow with simple fades. Reduce Transparency draws the outline on an opaque fill.
- During dragging, magnification settles to resting icon sizes and a live gap shows insertion. Overflowing docks scroll near their viewport edges. A hidden dock uses its existing activation zone and reveal delay; the source and revealed destination stay visible during the relevant interaction.
- Pin edits save only when a drop completes. Cancelled drags restore the saved arrangement. Invalid batches are rejected together, and save errors appear on the affected dock.

Right-click a pin for **Move Left** and **Move Right** on a top or bottom dock, or **Move Up** and **Move Down** on a side dock. **Pin on Display…** works with every edge. With **Focus Dock** active, hold Option with the corresponding arrow key to reorder the selected pin; ordinary arrows navigate. VoiceOver exposes equivalent move and destination actions. The Pin on Display menu appends a new pin and leaves an existing destination pin in place.

Finder imports retain read-only security-scoped bookmarks so user-selected application bundles and folders can remain accessible after restart. Application-only lists migrate once to typed v3 pins; the older bytes remain untouched for rollback and recovery. DOKK uses app-scoped bookmarks for persistent pins; the separate Trash drop path requests read/write access only to items the user explicitly supplies. Pin editing involves no Accessibility grant or system Dock preference changes; only Drop to Place uses Accessibility, to move windows. Trash commands use a separate Finder Automation grant described below. Missing applications and unresolved folders remain visible as unavailable pins.

Selecting multiple pins within DOKK is not supported yet. Runtime acceptance for dragging, focus, auto-hide, cross-display copying, and bookmark access remains pending; see the latest acceptance entry.

## Open files and folders in an app

Drag files, document packages, or folders from Finder onto an available app icon. With Window Peek enabled, a running app shows **Hold to choose a window** and opens Peek after its configured delay. Dropping on the icon opens destination selection; dropping on a card opens the explicit [file handoff](WINDOW-FILE-HANDOFF.md). For a closed app or with Peek disabled, **Open in {app}** submits the batch at app level. The receiving app decides which types it supports. DOKK does not move or overwrite the source files.

Application bundles still use the pinning behavior above. Mixing applications and documents rejects the whole batch. Web links, pasted content, and promised files are not supported. While **Checking items…** is visible, the batch is not yet ready to drop. Missing or inaccessible items reject the batch before handoff.

Hover over a collapsed pinned or running section for half a second to expose its apps. The previous expansion state returns after the drag ends. Drop onto an app, not the section button. Completely hidden sections remain hidden. Auto-hidden docks use their configured activation zone and reveal delay; overflow scrolling remains available during dragging.

File hover on an app no longer spring-activates or launches it. A deliberate Peek dwell keeps the original application in front. Folder spring-loading still follows the macOS hover and Force Click preferences.

Known limitation on the development Mac: Escape cancels a Finder drag before switching apps, but did not cancel after spring activation. The same failure occurred when switching with Command-Tab without using DOKK. Escape cancellation after an app switch is therefore not guaranteed in this environment.

Right-click an available app and choose **Open Files…** to select files and folders in a native picker. VoiceOver exposes the same action. With **Focus Dock**, select an app and press **⌘O**. One picker is shared by all displays; it retains the app selected when it opened. Cancelling restores the originating dock selection or previous app when DOKK still owns focus.

Each direct app-level drop or **Open Files…** picker confirmation submits its own batch, including consecutive drops onto an app that is still launching. The Peek file picker instead retains files for destination selection. Failures appear on the initiating dock. A successful macOS handoff does not prove that the receiving app displayed every item. Document access is temporary, with no saved bookmarks or document history. See the [acceptance record](ACCEPTANCE.md) for build evidence and outstanding runtime checks.

## Folder stacks

Click a pinned folder to open one transient stack inward from its dock icon. The folder is resolved and its directory watch starts before the panel appears, so a volume that does not respond cannot freeze the dock. Closing the stack during that wait leaves the panel hidden. Only one stack can be open across all displays. The header shows the Finder folder name and a per-pin Grid/List/Smart choice. Grid and List sort visible children by localized name. Smart uses Apple Intelligence on file metadata to build a grouped list without reading file contents. It organizes the 60 most recently modified children and keeps any remainder in More Items.

The stack shows the current folder's immediate children. Click a child to select it, then press Space for Quick Look without opening an app. Space or Escape closes the preview; arrow keys switch the preview to another child. Double-click or press Return to open a file, package, or alias. Opening a subfolder browses it inside the same stack. Use Back or Delete to return to its parent. The context menu also provides Quick Look, **Copy Path**, and **Copy Relative Path**, plus **Open in Hub** for a subfolder or **Show in Finder** for a file. The relative path starts at the stack's folder, so `file.txt` in Downloads copies `./file.txt`, and a file inside `folder` on a drive copies `./folder/file.txt`. Downloads and drive stacks offer the same commands. With a child selected, ⌥⌘C copies its path and ⇧⌥⌘C its relative path.

Hold a dragged file over a pinned folder to spring-open its stack, then hover over subfolders to browse deeper. Drop onto a subfolder or the current folder's background to copy the files there. The copy cursor identifies the operation; source files stay in place. Existing names cause an error, with no replacement, and a failure reports how many items were copied before it occurred. Copies run off the main actor and keep their file access until completion, even if the panel closes. Packages, aliases, symbolic links, and file promises are not spring-loaded folders.

Drag one child to Finder or another app through the native file-drag session; that destination and modifier keys negotiate copy or move. A cancelled outgoing drag leaves a manually opened stack open. A stack opened by a drag closes when that drag ends without a drop into it.

The source dock stays revealed and suppresses fading and tooltips while its stack is open. The panel closes after a successful open or drag, outside click, Escape, another stack opening, source removal/hiding, display removal, sleep, or shutdown. Failed opens remain visible with a retryable inline error. Directory changes are watched only while the panel is open.

Focus Dock can open a stack with Return. Arrow keys navigate its children, Return opens, Space previews, Delete goes back, and Escape closes the preview before returning focus to the source folder. Tab reaches the Grid/List/Smart control. VoiceOver exposes opening, Open in Hub, presentation, move, display-copy, and unpin actions.

Fan and Automatic presentations, search, multi-selection, file promises, move operations into stacks, and persistent utility windows remain planned.

## Downloads and utility order

List and Smart items show file type, size, and last-modified date below the name, plus image dimensions, PDF page counts, and audio or video duration when those headers are available. Folders show a visible-item count and contents size once measured, or an explicit calculating or incomplete state. Grid shows the current sort detail. Hover over an item for its full name, path, extra media details, and exact modification and creation timestamps. Folder hover also includes the item count and total contents size. Unavailable metadata is omitted. A folder never uses its directory-entry size as a total. Cloud-only files that are not already on disk stay unread.

The folder stack header has a Sort by menu with Recency, Alphabetical, and Size. Recency puts the most recently modified items first, Alphabetical starts with A, and Size puts the largest items first. The choice is saved per folder and display. Downloads initially uses Recency. Smart mode sorts within its groups. Size sorts files by filesystem metadata and folders by a finished contents total. Folders still being measured sort last, then by name.

Downloads appears to the left of Capsules and Shelf by default. Click it to browse the Downloads folder in a stack, or use its context menu to open it in the [DOKK Hub](HUB.md#open-in-hub) and choose grid or list presentation.

Drag Downloads, Capsules, Shelf, or the Notification Feed within their section to change their order. Flix Files moves with an Option-drag, because a plain drag of its tile carries its newest item. A floating icon follows the pointer while an insertion gap previews the saved position. The order is saved separately for each display. Escape or releasing outside the utility section cancels the move. Focus Dock and VoiceOver can open Downloads; VoiceOver move actions also reorder these tiles. When you first turn on the Notification Feed, its tile joins the end of this order.

Ordinary Shelf dragging now moves the tile. Hold Option while dragging Shelf to carry all staged files, or drag individual files from its open panel.

## DOKK Islands

Islands split the dock's one glass surface into separate tinted blocks with a gap between them: the DOKK tile, your pinned apps and folders, running apps that are not pinned, and the extras (Downloads, Capsules, Shelf, the Notification Feed, Radar, drives, and Trash). Pins keep their order and every drag, menu, and keyboard behaviour; only the glass changes. Islands are off by default. Turn them on under **Features → DOKK Islands**, or from the DOKK Discovery callout that announces them.

Each island is a block of ice: a frosted rim, a soft sheen, and a lit edge on the screen side whose light spills into the glass. Running indicators inside an island take its colour. The DOKK tile's rainbow halo shows only while the pointer rests on the tile or the Hub is open; at rest its island is purple. Dark and light appearance follow the system. Reduce Transparency draws solid tinted slabs instead.

**Look** holds the dock-wide choices: the **Ice block**, **Frost**, or **Flat** style; where the **Colour** comes from (**By island** uses a fixed palette, purple for the tile, gold for pinned apps, teal for running apps, graphite for extras; **From icons** averages the icons inside each island; **Accent colour**; or **None**); and sliders for tint strength, glow, the gap between islands, island padding, and the rim width, plus a **Lamp** switch that removes the lit line on the screen side, with sliders for its thickness and opacity (Ice block only). Icon size, spacing, and magnification come from **Dock → Appearance**. The glass blur is set by macOS and cannot be changed.

**Islands on a display** lists that dock's islands in order. Rename any island, pick its colour, or use the row's menu to **Start a New Island Before…** one of its pins or to merge it with a neighbour. On the dock, a pinned app's context menu has an **Islands** submenu with **Start a New Island Here**, **Merge with Previous/Next Island**, a **Colour** list, and **Reset Islands**. Pins remember their island when you reorder them: a pin dragged into another island joins it, a pin dropped at the end of the row joins the last island, and an island whose last pin leaves disappears. The arrangement is saved per display.

## Shelf

The Shelf is a staging area for files you are carrying somewhere else. Drop files on it, walk to another Space, display, or full-screen app, and drag them back out. It appears before Trash in the trailing utility area, shares that divider, and is enabled by default. Under **Features → Shelf**, turn it off for the whole app.

One Shelf is shared by every dock, so an item staged on one display is immediately on all of them. The tile stays visible when empty, so the target never moves; a badge shows the item count once something is staged.

**The Shelf never touches the filesystem.** An item is a security-scoped reference to a file that stays exactly where it was. Dragging an item out hands other applications an ordinary file URL, exactly as Finder would, and the item deliberately stays on the Shelf: taking something out is a copy of the reference, not a hand-off. Nothing is moved, copied, or deleted.

Click the tile, press Return while it is selected in Focus Dock, or choose **Open Shelf** to open the panel. Each item shows its Quick Look thumbnail — the same artwork Finder draws, not a generic type icon — with the enclosing folder and when it was staged. Drag the tile itself to take every staged reference at once. Items animate as they arrive and leave, unless Reduce Motion is on.

Double-click an item to open it with its default application. Right-click for **Open**, **Show in Finder**, **Copy**, **Copy Path**, **Copy Relative Path**, **Select All**, **Remove from Shelf**, and **Clear Shelf**; the commands apply to the whole selection, and those that change with the item count name it. Path commands copy one line per item, using the item's current location; a relative path is `./name` within that item's folder. The header carries an **Arrange** menu with Date Added, Name, and Smart. Smart uses Apple Intelligence to group the Shelf's available file metadata in a list and keeps missing references in Unavailable. The List/Grid switch returns with its previous choice when you leave Smart. Both choices persist with the Shelf itself.

Keyboard, while the panel is open: Up and Down select, Return opens, ⌘R shows in Finder, ⌘C copies, ⌥⌘C copies paths, ⇧⌥⌘C copies relative paths, ⌘A selects everything, Delete removes the selection, and Escape drops a multiple selection before it closes the panel.

Select items the way a Finder list does: click to replace the selection, Command-click to toggle one, Shift-click to extend from the last, and drag across empty space to sweep a rubber band. The band never starts on an item or over the scroller, so pressing an item still drags it and the list still scrolls. Dragging any selected item carries the whole selection at once; dragging an unselected one carries just that item.

Removal is always explicit. Use a row's Remove, **Clear Shelf…** from the tile menu or the panel header, or drag an item onto the dock's Trash tile — that drop reads **Remove from Shelf**, discards the reference, and leaves the file on disk. A Finder batch dropped on Trash still reads **Move to Trash** and still trashes; the two paths stay distinct because a Shelf drag also carries a private pasteboard type that only DOKK reads.

The Shelf holds at most 50 items; a larger drop is accepted up to the limit and reports the rest on the initiating dock. A file that is moved or deleted stays listed as unavailable rather than disappearing, so you can see what happened and remove it yourself. Unreadable stored bytes are reported and never overwritten.


Select a Shelf item and press Space, or choose Quick Look from its context menu, to preview it inside the panel. Space or Escape returns to the list. Up and Down preview the previous or next item. A preview holds the file access until its native view closes.

Open **Shelf → Compost** to enable automatic archiving after 7, 14, or 30 days. It starts off.
Age counts from the last addition or restoration, including time while DOKK is closed.
Choosing a rule archives eligible entries immediately. Compost keeps the file references and
bookmarks, with a leaf-and-soil illustration and a brief leaf bounce when an item is restored.

**Restore to Shelf** returns an entry and restarts its age. **Clear Shelf** keeps Compost intact.
The archive holds 500 entries, then pauses aging without discarding anything. A full Shelf
refuses restoration until you make room. **Forget reference…** requires confirmation and
removes only that archived reference. Files remain where they are. See
[Compost acceptance](ACCEPTANCE.md#dee-55-compost-shelf) for validation limits.

Reordering individual Shelf entries and multiple named shelves remain planned.

## Trash

Trash appears as the final tile after its own divider and is enabled by default. Under **Features → Trash**, turn it off for the whole app. The tile is independent of the pinned and running sections, including their hidden and collapsed states.

Click Trash, press Return while it is selected in Focus Dock, or choose **Open Trash** from its menu to open Trash in Finder. VoiceOver exposes its name, status, hint, and actions. The first explicit Open or Empty command asks for permission to automate Finder. DOKK does not read the protected Trash directory directly. After permission exists, DOKK asks Finder for the Trash item count after Finder activity, after its own Trash commands, and when the pointer reaches a dock, plus a serialized fallback check every 30 seconds, which keeps the empty/full artwork synchronized with changes made by Finder or the system Dock. The fallback check pauses while the displays sleep or the user session is inactive and reads once on return.

Drop one or more files, folders, or packages from Finder directly on the tile to move the complete batch to Trash through `NSWorkspace`. The exact tile highlights and shows **Move to Trash**. Security-scoped access remains alive until macOS completes the operation; failures are reported on the initiating dock. Internal pin drags cannot target Trash, and dropping onto Trash never alters DOKK's pin configuration.

The context menu and VoiceOver offer **Empty Trash…** only when Trash contains items. **Features → Trash → Confirm before emptying Trash** controls DOKK's native destructive warning. Confirmation is on by default and applies to every display. DOKK then asks Finder to empty Trash. Finder owns the protected home and mounted-volume Trash locations. DOKK sends Apple events only to Finder. It uses no deprecated workspace operation, Finder UI scripting, or private API.

## External drives

Connected USB sticks, SD cards, and external disks appear between the Shelf and Trash. Click one to browse it in a stack, or hover over it for a card with capacity, **Open in Hub**, and Eject. The context menu also offers **Open in Hub**, which shows the drive in the Hub's Files tab. You can also drag the tile off the dock to eject it; “Eject” appears before you release. The tile dims while ejecting and leaves once the drive is safe to remove. If an app still has a file open, the card names the app and offers Show, Quit (the eject then retries), Try Again, and Eject Anyway. Drag files onto a drive tile to copy them there, or hold Shift to move them; a label beside the cursor says which. Rest on the tile to open the drive's stack and keep resting on folders to go deeper; the stack's back button takes drops and climbs a level when you rest on it. Disk images, network shares, and Time Machine backups have their own switches in Settings › Dock Extras › Drives; backup disks stay out of the dock unless you turn theirs on, because macOS only lets DOKK browse them with Full Disk Access. DOKK can ask before ejecting a hard disk. Hide a drive you rarely use from its context menu; it stays mounted. **Manage Drives…** opens a list where you can show it again, drag drives into a new order, or forget a disconnected one. Dragging a drive tile along the other drives in the dock reorders them too. See [acceptance notes](ACCEPTANCE.md#dee-83-external-volumes) for limits and pending hands-on checks.

## Windows

### Permissions and window menus

Open **Settings → Features → Permissions** to manage Window Access and Screen Recording. Each row reports Enabled, Not Enabled, or Unavailable. The Enable buttons are the only actions that ask macOS for consent; **Open System Settings…** and **Check Again** manage and refresh the external grants. Permissions and the Window Peek controls below them apply to the app as a whole. DOKK stores no copy of permission state.

Application-level actions do not need Accessibility access. For a running app, its context menu can Hide or Show every matching instance, Bring All to Front, or request a cooperative Quit. Available app bundles also offer Open, Open Files, and Show in Finder. These commands remain available when window access is off.

The context menu does not list an app's windows; use [Window Peek](#window-peek) to pick one. The same app commands are exposed as VoiceOver actions. When window access is enabled, VoiceOver's actions also list the app's top-level standard windows and dialogs. Choosing one restores a minimized window when supported, activates its owning app, and raises that exact window. Untitled windows receive a localized fallback, and duplicate titles stay separate.

Window discovery and selection use the public macOS Accessibility API. Moving between Spaces and full-screen transitions is best-effort because public APIs do not expose complete Space ownership or guarantee activation. Windows owned by unusual helper processes may not appear under the regular app represented by the icon.

Window Peek uses one-shot ScreenCaptureKit screenshots only while a Peek is visible. It keeps images in memory for that presentation and never records audio, shows the pointer, or writes window contents to disk unless you explicitly save, send to the Shelf, or drop a markup as a file. Accessibility and Screen Recording windows are matched conservatively by process, title, and bounds. When Accessibility discovery is unavailable, ScreenCaptureKit metadata supplies capture-only cards; selecting one activates the app because no exact AX handle exists. Minimized, protected, ambiguous, and unavailable captures keep a card with app artwork instead of risking the wrong image. Current-Space filtering is not offered because public APIs do not expose dependable Space identity.

### Window Peek

- Keep the pointer over a running app to open Window Peek, or press Space on an app while using Focus Dock. With usable Window Access, cards select individual windows. Screen Recording supplies fresh thumbnail images and can still enumerate preview cards when Window Access fails; those capture-only cards activate the app. Without either permission, Peek keeps an app-level Show App action.
- Window Peek, Radar, and Hub Windows check captured previews on your Mac. When a preview may contain sensitive content, DOKK covers it. Click **Show preview** or select the window and press Option-R. Click the crossed-out eye or press Option-R again to cover it. Switching windows, refreshing the thumbnail, or closing the preview hides it again. [How sensitive window previews work](PREVIEW-PRIVACY.md).
- Turn on **Show CPU, memory, and network** in **Settings → Features → Window Peek** to see that app's processor use, memory, and current down and up rate while Peek is open. They sit under the app name as small figures, each marked by a symbol: a chip for CPU, a memory module for memory, and down and up arrows for network. Memory appears first, CPU after about a second, and network only when it can be read. Rates under one kilobyte per second read "< 1 kB/s". On a narrow Peek the network figures move to a second line. VoiceOver reads each figure by name. The numbers update about once a second and are not saved. There is no graph. They cover the app and the helpers DOKK can attribute, the same set as [App Health](APP-HEALTH.md), so system helpers such as Safari's WebContent processes are not included and a browser's network figure can be lower than Activity Monitor. Network comes from the same private interface Activity Monitor uses, and the figure is left out when that interface is missing.
- Enable **Split-peek** in **Settings → Features → Window Peek** to see two captured windows from the same app side by side. It is off by default. Previous/Next window browses the app's windows without activating them; **Show all windows** returns to your usual layout. Missing previews and file handoff use the usual Peek view.
- Drag files onto a running app and hold to choose a Window Peek destination. Drop on a card to open a file handoff, then explicitly activate the window and drag into it. In keyboard Peek, press C to choose files. App-level opening is labeled separately. See [file handoff](WINDOW-FILE-HANDOFF.md) for limits and pending native acceptance.
- Optional **Peek history** saves recognized text from peeks locally after opt-in under **Settings → Features → Window Peek**. Search recent text, delete individual entries, or clear the history. Images are not saved. See [Peek history](PEEK-HISTORY.md) for privacy, retention, and OCR limits.
- Choose **Mark up window…** on a Window Peek card, or press M in keyboard Peek, to draw on a fresh full-resolution capture: pen, highlighter, arrow, rectangle, text, numbered badges, and pixelated or solid redaction, with crop, undo, and an optional coloured frame. Copy, save, share, drag out, or send the result to the Shelf. Live Text and Visual Look Up work on the picture; **Copy Text** and **Search Web** use the selection or recognised text. With the enlarged preview on, resting the pointer on the staged picture shows Mark up, Copy, and Save. See [Window Peek markup](WINDOW-MARKUP.md) for tools, keys, privacy, and pending native acceptance.

### App Compare

Choose **Add to Compare** on a Window Peek card, then select a second window from the same or another app. In keyboard Peek, **F** adds the selected card. **App Compare** in the menu-bar item opens an accessible picker. The app-wide tray keeps the selection while you navigate other previews and displays.

Capture the selected windows, review or correct their visible text, and choose Compare, Summarize differences, or Create checklist. Apple Intelligence generates an editable draft from the reviewed text only. Save explicitly to create a native text artifact in Shelf with source attribution, capture times, and limitations. Errors retain reviewed input or the draft where practical; unavailable AI never produces a substitute result. This is a partial visible-context analysis, not a complete document comparison.

See [App Compare](APP_FUSION.md) for input lifetime, save recovery, and storage behavior. Compilation is separate from [pending native acceptance](ACCEPTANCE.md#app-compare-dee-16).

### Radar

Radar shows every window in the current Space at once, grouped by app. It replaces Find a Window. Press Shift-Command-Space or Option-Shift-Command-Space from any app, choose **Show Radar** from the DOKK menu, or click the Radar tile. The tile is on for new installs; on a Mac that ran an earlier DOKK it stays as it was, which is off unless you turned it on. Change it in **Settings → Windows & Focus → Radar**, where one switch also turns off both shortcuts, and you can show app names in the strip. Each shortcut works on its own: when another app already uses one, Settings names it and says which one still opens Radar, and the menu shows the one DOKK holds. A DOKK Discovery tip announces Shift-Command-Space until you open Radar; its **Open Radar** button opens it.

Radar covers each display with its blurred wallpaper and flies the windows into a grid of app groups. The most recently used app leads in its own row with larger thumbnails. The desktop dims first, then the windows fly, as in Mission Control. The dock itself transforms: pins that are not running and the Trash shrink away, the running apps slide together, their window counts appear, and the Radar tile lights up. App names under the icons are off by default. Closing plays this backwards and the strip lands on the dock. When the dock is hidden, the strip slides in at the dock's edge instead. Minimized windows and windows of hidden apps appear as chips inside their app's group. With Accessibility, larger thumbnails carry a second caption line: the folder of a document, the path of a Finder window, or the address of a web page. When even the smallest thumbnails do not fit, the grid scrolls.

- Click a window, or select it with the arrow keys and press Return, to bring it forward. The other windows fly home.
- Hover a window and click its Close button to close it. If the window stays open, usually because a save dialog appeared, Radar steps aside and brings it forward.
- Type to filter by window title and app name. Every word must match.
- Click an app in the strip to show only its group; click it again to show every group. An app without windows on that display comes forward, as it would from the dock. The Radar tile in the strip closes Radar.
- Escape clears the search, then the app filter, then closes Radar and returns to the app you were using. A click on the wallpaper also closes it. Switching apps or Spaces closes it too.

Radar never hides or minimizes other apps. It only draws over them, so nothing changes until you choose a window. Thumbnails are one-shot captures held in memory while Radar is open and released when it closes.

**Permissions.** With Accessibility, Radar can bring a single window forward, close it, and list minimized windows and hidden apps. Screen Recording adds thumbnails. Without Screen Recording, cards show the app icon and the window title. Without Accessibility, cards bring the whole app forward and Radar offers a shortcut to Settings. Radar never asks for either permission by itself.

**Limits.** Public APIs do not say which Space a window belongs to. Radar shows a window when macOS reports it on screen, which covers the current Space; windows on other Spaces and in other full-screen Spaces are left out. Two untitled windows with identical frames get no thumbnail, because Radar cannot tell them apart without private APIs. Aerial and other video wallpapers may not provide an image; Radar then uses a plain backdrop. Each display shows the windows that mostly overlap it. Reduce Motion replaces the flight and the dock's transformation with crossfades, and Reduce Transparency makes the backdrop, cards, and strip opaque.

### App Fusion

Choose **App Fusion → Fuse windows** from the menu-bar menu to launch two apps and pair
one window from each. Shared glass controls move, resize, minimize, restore, and request
closure of both windows. A combined DOKK icon keeps the pair reachable when minimized.
Native title bars remain, and pairs last for the current DOKK session. Window Access is
required. See [App Fusion](APP-MELT.md) for setup, recovery, and validation limits.

## Local History

Choose **Browse Local History** from the menu-bar item, or press **H** in Focus Dock. The dock under the pointer becomes a time axis of DOKK-local pin events. Drag along the chrome to scrub; arrows move to the previous or next event. Escape or **H** again leaves the timeline. Nothing is imported from macOS Screen Time or other apps. **Settings → Features → Local History** can pause recording and clear stored events. An empty dock shows a privacy explanation instead of a blank track. Focus Session events recorded by older versions are dropped when history loads.

**Show pins while browsing** is off until you turn it on in that same settings card. With it on, the dock waits until you pause on a moment, then shows that pin order using the usual insert, remove, and move animations. Saved pins do not change. Leaving the timeline restores the current layout.

## Session Capsules

Session Capsules save mental context without restoring window geometry. Open the shared Capsules tile, choose up to twelve visible windows, and create a draft. DOKK captures those windows once with ScreenCaptureKit, runs on-device Vision OCR, and gives the images plus window metadata to the system default Apple Intelligence model. Foundation Models produces typed structured output for the title, summary, and unfinished tasks; the prompt never asks for JSON. If the model is unavailable or generation fails, DOKK creates a plain editable draft from the selected window metadata instead.

Nothing is saved until you review the draft and choose **Save Capsule**. For ordinary capsules, raw screenshots and recognized text remain in memory only for draft creation and are discarded afterward. Breadcrumbs can retain reviewed text previews as described below. Each saved checkpoint then appears beside the collection tile as its own temporary, title-bearing Dock item until you delete it. The persisted capsule contains the approved text, optional personal note, application bundle identities, and window titles. **Resume** reopens missing applications and uses Accessibility to raise a unique app/title match when available, otherwise it activates a referenced app. It deliberately does not move, resize, or rearrange windows.

Choose **Leave a breadcrumb** before switching away. Select relevant windows, then write your note and next step. **Write manually** also works without Screen Recording or Apple Intelligence. **Capture & draft with Apple Intelligence** is a separate, explicit action. Review its interpretation alongside your own writing before saving. A breadcrumb uses the same capsule collection and can be edited after restart.

Saved source cards show historical text previews, dates, and current window availability. **Show window** rechecks a unique app/title match. **Open app**, **Open link**, and **Open saved document** describe separate actions. Add web links yourself or choose saved documents through the file picker. DOKK never infers reopening paths from a model or window title. Unsaved documents, Spaces, and exact window positions cannot be restored reliably.

Each source can retain at most 2,000 characters of captured text. Screenshots are never saved. Remove a source or preview in Edit and save, or delete the capsule to remove all its retained context and document bookmarks. Source documents remain untouched. Nothing captures on idle, app switches, or return from a break. See the [breadcrumb acceptance checklist](BREADCRUMBS.md) for validation status and limits.

The underlying window-context service is feature-neutral: its public values contain current window identity, application identity, bounds, one-time imagery, and OCR. The planned Window Scout can reuse that capture boundary without depending on the Capsules repository or UI.

## Action Tiles

Open **Settings → Features → Action Tiles** and pin a shortcut. Installed Shortcuts load when that page appears; **Reload Shortcuts** refreshes the list. Tiles appear in the same order on every display. Settings provides Run, Cancel, Unpin, and ordering controls. Up to 30 tiles can be pinned.

Click a tile or select it in Focus Dock and press Return to run it. Drop files onto a tile to pass them as shortcut input. Each tile allows one run at a time and shows progress, a completion checkmark, or an error. Saved shortcut identifiers survive renames; shortcuts that are removed or unavailable report the helper's error. DOKK never retries a run automatically.

Shortcuts may show their own permission or input dialogs. Configure the shortcut itself to save or display its output; DOKK does not retain output files. Cancel stops the CLI invocation and cannot undo actions already performed. Shortcut discovery and execution use Apple's documented `shortcuts` command, with arguments passed directly rather than through a shell.

## DOKK Hub

The **DOKK** tile opens the DOKK Hub, one large panel with three tabs. **Apps** is the app
launcher, with suggestions, grid and list browsing, **Ask Robi**, and file actions for files
dropped on the tile. Its search also finds windows, Capsules and Breadcrumbs, Shelf files, and
pinned Shortcuts. **Windows** shows open windows grouped by app. **Files** is a file
browser with browser tabs, split view, Quick Look, Spotlight search, and a copy queue. With
[Lookout](#lookout) set up, its search also finds files by what's in them. The Hub
opens next to its tile and closes like a popover. The pin button turns it into a normal window that
stays open. ⌘1, ⌘2, and ⌘3 switch tabs, and ⌘F focuses the search field.

An app's context menu in **Apps** has **Uninstall…**, which moves the app and the data it left on
disk to the Trash; see [Uninstall](LAUNCHER.md#uninstall).

See the [DOKK Hub reference](HUB.md) for every tab, and the [Apps tab reference](LAUNCHER.md) for
search, discovery, and file actions. Validation status is in the
[acceptance notes](ACCEPTANCE.md#dee-121-dokk-hub).

**Settings → Dock → Appearance → Line icons in the Hub's Apps tab** draws line glyphs in the Apps
tab while the dock uses Line icons. Each display can override it.

**Settings → Dock Extras → DOKK Hub → Tint the glass** (on by default) lays a soft tint over the
Hub's glass, so its content stays readable over bright or busy backgrounds. Turn it off for clear
glass. Increase Contrast makes the tint stronger.

### DOKK tile position

The DOKK tile sits at the far left of a horizontal dock, or the top of a vertical one, by default.
Drag the tile to another spot to move it: before the pins, right after any pin, or past
running apps and utilities to the far end. Click it to open the Hub as usual. VoiceOver move actions step it one spot at a time.
**Settings → Dock → Position → DOKK Hub → Tile position** offers the same choices as a menu.

A DOKK tile placed after a pin stays beside that pin when other pins are added or removed. If you
move or unpin that pin, the tile stays put and follows the pin that was before it. Where a display
doesn't have that pin, the tile follows the nearest
earlier pin, or the far left if none. A tile between pins shares the pinned section and adds no divider.

The position is a dock setting, saved with the other settings and kept across restarts. A drag
updates the shared default, or that display's own value when it already overrides the default.
Pins differ per display, so the shared Settings menu lists the main display's pins.

### App suggestions

Optional **App suggestions** learn from local app activity after opt-in under **Settings → Features → App suggestions**.
An empty query in the Hub's Apps tab can show up to three likely apps above the ordinary results. Pause, reset, exclusions, and feedback controls are included.
After a week of use, a short optional survey about suggestion quality can appear below them while usage-data sharing is on.
See [app suggestions](LAUNCHER-SUGGESTIONS.md) for the 90-day retention policy and observation limits.

## Lookout

Lookout finds files by what's in them. Describe a photo, a screenshot, or a passage in your own words, and Lookout finds it in the Hub's Files search, whatever the file is called. It reads documents, PDFs, images, and screenshots in the folders you choose, in more than 100 languages, on this Mac. Documents include text and Markdown files, Word, OpenDocument, and RTF documents (also with pictures, `.rtfd`), web pages and Safari web archives, AsciiDoc, reStructuredText, Org, Textile, and LaTeX files, and subtitles (`.srt`, `.vtt`), of which Lookout reads only what's said. SVG files, data files such as XML or JSON, code, EPUB, and Pages, Numbers, and Keynote documents aren't read. Lookout is off until you set it up. See [Lookout](LOOKOUT.md) for how it is built, and the [acceptance notes](ACCEPTANCE.md#dee-125-lookout) for what has been checked.

### Set up Lookout

Search for anything in the Files tab, then click **Lookout off · Set up** at the end of the scope bar, or **Set up Lookout** in the results. Turning on **Settings → Lookout → Search by content** opens the same card over the Hub. Setup has five steps. Return continues, **Back** returns to the previous step, and Escape closes the card.

1. **Welcome** shows three example searches and how Lookout handles your data. Click **Continue**, or **Not now** to close.
2. **Choose where Lookout looks** lists Desktop, Documents, and Downloads, checked, and Pictures, unchecked. Each folder shows about how many files it has, how long the first pass takes, and how big the index gets. Desktop, Documents, and Downloads show **Estimate after access** until macOS lets Lookout read them. Click **Add folder…** to pick another folder. Lookout doesn't read your whole Mac, your whole home folder, `~/Library`, hidden folders, apps or packages, or macOS's own folders, and says so if you pick one. iCloud Drive and cloud storage folders such as Dropbox, Google Drive, and OneDrive can be added, even though they live in `~/Library`. **Lookout never reads** lists what it always skips: apps and bundles, iCloud files that aren't downloaded, code projects except the screenshots in them, folders that look like datasets, `~/Library` with caches and hidden folders such as `~/.ssh`, and keys, certificates, and password files.
3. **Allow access** asks macOS about each folder it protects. Click **Allow…** beside a folder, and macOS shows its prompt. The folder then shows **Allowed** or **Not allowed · Skipped**. To allow a skipped folder, click **Open Settings**, allow DOKK under Privacy & Security › Files and Folders, and come back. The row updates by itself. **Continue** needs an answer for every folder and at least one allowed folder. If every folder is allowed already, setup skips this step.
4. **Download the model** downloads EmbeddingGemma 2 by Google DeepMind once from Hugging Face, 865 MB in two parts: **Words**, 310 MB, and **Pictures**, 555 MB. Each part shows its progress, then **Checking…**, then **Ready**. **Read files on battery too** is on. When it's off, the first pass waits while the Mac runs on battery. You can close the card, and the download continues. If the download stops, **Try Again** continues from where it stopped. If you quit DOKK during the download, the next download continues from what already arrived.
5. **Lookout is reading your files** shows the first pass's progress in a ring, and the names of files as Lookout reads them. Files you used recently go first, so they're searchable in minutes. Click **Start searching** to go to the search field, or **Finish in the background**.

Lookout saves your choices when the first pass starts. If you close the card before that, it opens where you left off the next time, as long as DOKK keeps running.

### The status chip

The chip at the end of the Files search's scope bar says what Lookout is doing:

- **Lookout off · Set up**: Lookout isn't set up. Click the chip to set it up.
- **Downloading model**, with the percentage.
- **Getting ready**, then **Reading files**, with the number of files left.
- **Lookout ready**: everything is read.
- **Paused**, with the reason: **Low Power Mode**, **Mac is warm**, or **On battery**. What Lookout has already read stays searchable.
- **Lookout stopped**: an error stopped reading. Hold the pointer over the chip to see why.
- **Lookout off**: Lookout is set up and turned off.

The dot is green when Lookout is ready, orange when it's paused, red when it stopped, and gray when it's off. It pulses while Lookout reads files or downloads. While Lookout reads files and knows how many there are, the chip fills from its left edge with a light Lookout tint to show how far the pass is; the tooltip adds the percentage. After setup, clicking the chip opens **Settings → Lookout**, where the progress card has the details.

### Search by content

Type in the Files search. Spotlight's name matches show first, under **Names · Spotlight**. Lookout's matches follow under **Lookout · by content**. Matches by words appear at once, and matches by meaning join them a moment later. Lookout searches the same scope as the names: **This Mac** or the current folder.

Each Lookout result shows a thumbnail, where the file is, and the passage that matched, with your words highlighted. A chip names its kind, such as **Picture**, **Screenshot**, **PDF · Page 7**, or **Document**. Another says how it matched: **Meaning**, **Exact words**, or **Meaning + words**. A folder with three or more matching files shows as one result, such as **Folder · 5 matching files**, with a stack of thumbnails.

For example, "the dog on the beach" finds the photo, "payment declined error" finds the screenshot, and "pets in the lease" finds page 7 of the lease, even when the lease is in German. For codes and long numbers, such as an order number, exact words count double.

Results that fit less clearly fold under **Weaker matches (N)**. Click it, or press Right, to show them, and press Left to hide them. When nothing clearly fits, Lookout says "Nothing stands out for this" instead of guessing. While Lookout is still reading or waits, a line above its results says that some matches may be missing.

Select a Lookout result to see **Why it matched** in the preview column, such as "Page 7 matched by meaning." Up and Down move through both sections. Return opens the selected result, Space opens Quick Look, and you can drag results out. A folder result opens in the pane.

### Search with a picture

You can search with a picture instead of words:

- Drag a picture over the Hub. The search field opens up and says **Drop to search with this picture**. Drop the picture on it. A PDF or document Lookout has read works too, and says **Drop to find files like this one**. One Lookout hasn't read says **Lookout hasn't read this file yet**, and anything else **Lookout searches with pictures only**; neither can be dropped there. Dropping a file on the search field never types its path into it.
- Copy a picture, or take a screenshot to the clipboard with ⌃⇧⌘4, then press ⌘V in the Files tab.
- Select a search result, or a file while you browse, and click **Find Similar** in the preview column, choose it from the context menu, or press ⇧⌘L. You can also drag a result onto the search field. Find Similar doesn't appear for folders. Kinds of file Lookout doesn't read say so, and so does a document Lookout hasn't read yet.
- Drop one picture, or one file Lookout has read, on the DOKK tile. The Apps tab lists **Find Similar** first among the file actions. Choose it to search with the file in the Files tab.

The picture shows as a chip in the search field. Above the results, a bar shows the picture and how Lookout read it, such as **New picture · read in 0.4 s · not saved**, or **From your index · instant** for Find Similar on a file Lookout already read. The first picture after a while takes about a second, while Lookout wakes its picture reader. Lookout reads the picture on this Mac and never saves it.

The results come in two groups. For a picture: **Looks like it**, with photos and screenshots that look like it, and **About what it shows**, with documents and PDF pages about the same thing. For a document: **Says something similar**, then **Pictures of it**. Each group has its own **Weaker matches**. When nothing clearly fits, Lookout says so. Select a result to see **Why it matched**: your picture beside the match, one sentence, and how close it is, from **Somewhat alike** to **Very close**. The file you searched with never appears in its own results, and Find Similar works on these results too.

Type after the chip to add words to the picture, such as "at night" or "in a glass jar". Lookout then finds what looks like your picture and also fits your words, and file names and text with your words count too. The words appear after the picture's name above the results, beside a **Picture–Words** slider. Move it toward **Words** when your words change what to find ("a tree" next to a beach photo), and toward **Picture** when they only adjust it ("at night"). Each new picture starts in between. **Why it matched** adds a line about your words, and a file that only has your words in its name or text says it isn't much like your picture.

Press ⌫ in the empty search field, or click ✕ on the chip, to go back to the words you searched before the picture. **Back to “…”** above the results does the same. Delete the words you typed after the chip to search with the picture alone again. The clear button or Escape clears everything.

### Lookout settings

**Settings → Lookout** has these options:

- **Search by content** turns Lookout on and off. Turning it off keeps the index, so turning it on again doesn't start over.
- The **progress card** says what Lookout is doing and how far it is. A ring shows the percentage, and the line under the title says **3,210 of 5,202 files · About 6 min left** once Lookout has a steady pace, or **Estimating time left** before that, with the current pace under it. While Lookout walks your folders it says **Looking through your folders…** and how many files it has found so far. When everything is read, the ring turns green: **Up to date · 5,202 files · finished at 10:41**. While reading waits, the card says why: **Paused · Low Power Mode**, or **Waiting for “Backup Drive”** for a folder on a drive that isn't connected. If reading stopped, the card shows the error. **Pause** stops reading until you click **Resume**; what's already read stays searchable. Under the summary, **Pictures**, **Screenshots**, **PDFs**, and **Documents** each show their own count and bar. A last line such as **12 skipped · 3 couldn't be read** opens to list the reasons.
- **Folders** lists your folders with the number of searchable files in each. A folder on a disconnected drive shows **Not connected · results return when it's back**. Lookout keeps what it read there, shows its results again once the drive is connected, and catches up on changes. A folder macOS doesn't allow shows **Not allowed** with **Open Settings**. **Remove** takes a folder and its files out of the index. **Add folder…** adds a folder. macOS may ask about it right then, and Lookout adds it only when it's allowed.
- **Read files on battery too** lets reading continue on battery. Whatever you choose, reading waits in Low Power Mode and while the Mac is warm. Up to 50 new files are read right away in any case, so a new screenshot is searchable in seconds.
- **Model**, **Index on disk**, and **Memory while searching** show what Lookout uses. Searching takes about 250 MB, and about 900 MB after you search with a picture. Lookout gives it back 2 minutes after the Hub closes.
- **Read everything again** reads every file once more. File names stay searchable meanwhile.
- **Delete index and model** asks first, then stops Lookout and deletes what it has read and the downloaded model. While Lookout finishes the file it's reading, the row says **Deleting…**. If that takes longer than 30 seconds, nothing is deleted and Settings asks you to try again. Your files stay as they are. Lookout is then not set up, and setting it up again downloads the model again.

Lookout reads only the folders you pick, on this Mac, and keeps its index here. DOKK downloads the model once from Hugging Face, and that request sends nothing about your files. The file names in the first pass show only on your screen. When usage-data sharing is on, Lookout sends counts only, never file names, paths, or what you searched for.

## Flix Files

**Flix Files** keeps what you opened, downloaded, saved, and screenshotted, so you can drag it straight into the window in front: an upload form, a mail, a chat. It is on by default, with its own tile in the dock's utility section. See [Flix Files](FLIX.md) for how it is built, its privacy rules, and its limits.

### Open it

- **Click the Flix Files tile.** The panel opens above the tile (beside it on a side dock) and springs out of it. Click the tile again, press Escape, or click anywhere else to close it.
- **Press Control-Option-Command-F.** The panel opens at the pointer with the newest item selected and takes the keyboard, so Return opens that item at once. Change the shortcut in **Settings → Flix Files**.
- **Menu bar.** Turn on **Show in the menu bar** for a Flix Files item; a click opens the panel under it. It is off by default.

Hover never opens the panel. Opening it closes DOKK's other popovers and an anchored Hub.

### The tile

The tile shows the newest item's picture. A red badge counts what arrived by itself since you last looked, such as downloads and new screenshots; opening the panel clears it. A plain drag of the tile carries the newest item, so you can drop the file you just downloaded into a browser without opening anything. Option-drag moves the tile among the other utilities. Drop a file from Finder on the tile to keep it in Flix Files. A purple **✦ N fit here** pill above the tile counts items that fit the window in front (see [Fits this window](#fits-this-window)); it reads only the window's accessibility text, when you switch windows.

### The panel

The sidebar lists **All Activity**, **Opened**, **Downloaded**, **New**, **Saved**, **Links** (while web links are on or pages are kept), and **Flagged**, then **Kinds** (Screenshots, Images, Documents, Web documents, Folders, Apps), **Smart Filters**, and **Favorites**. Counts follow the noise switch in the footer. The list groups items into **Just Now**, **Today**, **Yesterday**, and **Earlier**. Each row shows the item's picture, its name, what happened ("Downloaded from billing.example.com", "New screenshot", "Saved"), the folder it is in, a flag when flagged, and when.

- **Select** with a click, Command-click to add or remove, Shift-click for a range. Up and Down move the selection; Shift extends it.
- **Drag** one row or the whole selection out of the panel. As the pointer leaves the panel it fades aside so you can reach the window underneath. After a drop outside, the panel closes; pin it with the header's pin button (or choose **Stay open** in Settings) to keep it open. A cancelled drag brings it back.
- **Favorites** take drops of rows: a folder moves the files there, with **Undo** in the footer; an app opens them with that app. A folder favorite also filters the list to what is inside it. When some files cannot be moved, the others still move and the toast names the ones that stayed. Undo puts back only files that are still the ones Flix Files moved: a file changed, moved, or replaced since stays where it is, and the toast says so. Moves run in the background, so the dock stays responsive; a slow one (to another disk or a server) shows "Moving …" until it is done.
- **Changed files are left alone.** Move to Trash, moving to a folder, Rename, Tidy, and **✦ Move to …** act only on the file a row lists. If the file at that place was replaced or saved again since (a new download with the same name, an edit in another app), nothing happens, the row is refreshed, and the toast says the file changed; do it again to act on the file as it is now. A row Flix Files has just added may say it was "just checked" the first time for the same reason. The same goes for dragging a row onto the Trash in the dock, or moving it (Shift) onto a folder or drive in the dock: if the file changed since Flix Files listed it, nothing is trashed or moved, the dock says which file changed, and dragging it again uses the file as it is now.
- **Search** with Command-F, the magnifier button (it turns into the search field), or just by typing. It matches names, and understands whole sentences (see [Intelligence](#intelligence)).
- **Smart Filters** are saved rules: name contains, folder contains, downloaded from, extension, kind, activity, recent days, or flagged. **New Smart Filter…** builds one; new items join by themselves.
- **Noise** (autosaves, build products, partial downloads, temporary files) is hidden. The footer says how many and offers **Show**.
- Files you drop on the panel, and web addresses dragged in from a browser, are kept as items.

Keys: Return opens, Command-Return shows in Finder, Space opens Quick Look, Command-C copies, Option-Command-C copies the path, Command-K flags, Command-D adds to Favorites, Command-F searches, Delete removes from Flix Files, Command-Delete moves to the Trash, and Escape steps back (search, then the panel).

The context menu offers **Open**, **Show in Finder**, **Rename…**, **Copy**, **Copy Path**, **Send to Shelf**, **Flag**, **Add to Favorites**, **Remove from Flix Files**, and **Move to Trash**. Removing an item never touches the file, and **Undo** brings it back. Flagged items never age out of the history, which keeps up to 5,000 items. **Clear History…** in Settings empties it for good: files you opened before the clear do not come back.

Turning Flix Files off in Settings stops everything it does in the background, from watching folders to reading files for captions; nothing of it starts again until you turn it back on.

Reduce Motion replaces the springs with crossfades. Reduce Transparency draws a solid panel.

### What it tracks

- **Files you open**, from Spotlight's recent-use dates, including folders. This works without any folder access.
- **New, saved, and downloaded files** in the watched folders: Desktop, Documents, Downloads, and iCloud Drive by default. A download's row says which site it came from ("Downloaded from example.com"); the full page address is kept only while **Track web links** is on, and banking, health, and your excluded sites leave no trace at all. Symbolic links in watched folders are not listed. macOS asks before DOKK may read these folders, so Flix Files waits for you: the panel shows a card with **Allow…** buttons, and **Settings → Flix Files** lists each folder with its own button. Nothing is read before you press one. Folders Lookout already reads with your permission are watched without asking again.
- **Apps** you bring to the front, at most once every five minutes per app.

### Fits this window

When the panel opens, Flix Files reads the window that was in front and shows **✦ Fits portal.example.com** at the top of the list: up to three items, each with the window's own words ("asks for “the signed contract”"). The label on the right says how the window was read: **read via Accessibility**, or **~~Accessibility~~ → Vision** when the window's text was not available and Flix Files recognized the text in a picture of that one window, or **→ Apple Intelligence** when Apple Intelligence looked at the picture itself. The card shimmers while it reads and disappears when the window asks for nothing. Opening the panel again on the same window reuses the reading; a new page or conversation is read afresh.

Suggestions match the window's words against names, captions, folders, and download pages. With Lookout set up, they also match by meaning: a file Lookout has read can fit even when its name shares no word with the window. When two files fit equally well, the kind you sent to this app before comes first, and a row says "↺ you've sent PDFs here before".

Flix Files needs Accessibility permission to read a window's text and Screen Recording for the picture; without them it skips those readers and never asks. Apple Intelligence understands what the window asks for when it is available; otherwise plain rules do (request words such as "attach" or "upload", file types, and size limits, in English and German). Turn it off with **Suggest files for the window in front**; **Show "fits here" on the tile** controls the tile's pill, which uses only the window's accessibility text and plain rules, never a picture or a model.

### Uploads that fit

When the window in front states limits ("PDF only · max 5 MB"), Flix Files prepares copies that fit before you drag: pictures (including HEIC) become a PDF or a JPEG, a multi-page TIFF or HEIC becomes a PDF with every page, plain text, Markdown (as written), and RTF documents become a PDF, and pictures over the limit are scaled down. A copy is made only when it can show everything: an animation, a multi-page picture that would have to be a JPEG, and an RTF document with pictures, headers, footers, footnotes, text boxes, comments, or tracked changes go out unchanged. Word (`.docx`, `.doc`), OpenDocument, and RTFD documents are never converted, because a converted copy could silently lose footnotes, text boxes, comments, or tracked changes; they go out as they are. A Fits row shows the copy ("as PDF · 1.2 MB"), and the drag picture says **✦ Upload as PDF · 1.2 MB**. The copy keeps the original's name with its new extension; the original never changes. HTML pages, web archives, Pages, Numbers, Keynote, and other formats go out unchanged. A copy that is not ready yet when the drag starts is skipped too, and so is every copy once you switched to another window. Dropping on the Shelf, the Trash, a folder or app in the dock, the Hub's Files and Apps tabs, or Vapor always uses the original file.

### Sensitive files

With **Sensitive file guard** on, Flix Files checks each file once in the background for an ID or passport, bank details (an IBAN, account and routing numbers, a card), or a key or password file, and blurs its picture in the panel, on the tile, and under the pointer while you drag it. Dragging one out of Flix Files first asks **Send Anyway**, **Not Sensitive** (never asks about that file again), or **Cancel**, whichever app is in front: macOS doesn't say where a drag will land, so it asks every time, also on the way to Finder. After **Send Anyway**, drag it again; for 30 seconds the same files go without that question. Each question counts on its own: if the file is also an older version, the version question follows, and choosing **Use Newer** asks about the newer file if it looks sensitive too. Only files Flix Files may read are checked, and nothing leaves the Mac.

### Web links

**Settings → Flix Files → Track web links** (off by default) keeps the pages around your files: the page a download came from ("Source of “Invoice.pdf”", when the download finished while that very page was in front in a normal browser window; otherwise the download's row keeps only the site's name), a page you dropped a Flix file into ("↑ You sent 2 files here"), and web documents such as Google Docs, Figma, Notion, Linear, Office, and Atlassian pages that stay in front for 30 seconds. **Pages you read**, a separate switch, also keeps any page that stays in front for two minutes while you use the Mac. With a browser in front, **Save this page** at the top of the panel keeps its page, and a web address dragged onto the panel is kept too.

Private and incognito windows are never tracked: a window counts as normal only when Flix Files could read the part of the browser where the private badge would be, and is skipped otherwise. Safari does not show which of its windows are private, so Safari pages are kept only when you save them. Banking and health sites are left out (**Leave out banking and health sites**), and you can add your own sites. Flix Files keeps only the address without its query, the title, and the time; sign-in, password reset, invitation, meeting, short (bit.ly and the like), and share links are not kept at all, even when you save them. That list covers the common services (Discord, Telegram, WhatsApp, Signal, Zoom, Meet, Teams, Slack, WeTransfer, iCloud and Drive shares, and others) and is not exhaustive. Link rows show the site's first letter, or its icon with **Load site icons** on; they open in the browser they came from and drag out as a web address (a `.webloc` in Finder).

### Intelligence

The ✦ features run on this Mac. Apple Intelligence writes captions, names, and summaries; Lookout, when you set it up, adds search by meaning. Without either, Flix Files still groups, searches, and suggests with names, folders, and time. Only **Ask Robi** can send anything off the Mac, and only when you ask. Each helper has its switch in **Settings → Flix Files**. Suggestions for the window in front, the sensitive-file guard, and web links are described above.

- **Search in your own words.** Type a sentence such as "contract sent last week" or "Rechnungen über 1.000 €". After a short pause Flix Files shows what it understood as tokens: an activity ("↓ Downloaded"), a kind, a time ("Last 7 days"), an amount ("Over €1,000"), a folder, a site, and what the file is about. Click ✕ on a token to drop it and widen the search. Rows found through a caption, a folder, or Lookout's reading of the file, rather than their name, carry a **✦ by meaning** chip. The examples under "Ask in your own words" run with one click. A single word without Lookout is a plain name search.
- **Threads.** The sidebar's ✦ Threads section groups the last week's work: files that are about the same thing (with Lookout), share a word in their names, or sit in the same working folder at about the same time. Downloads, the Desktop, and Documents never group files by folder alone. Apple Intelligence names each thread and writes a line about it; until then a thread is named after its folder or shared word. Click a thread to see its files with a card on top: open them all, drag the card to carry them all, or ask Robi about them. **Show Thread** in a row's context menu goes to its thread.
- **Captions and better names.** Files whose names say nothing, such as screenshots, `IMG_4821`, or `document (3).pdf`, get a one-line caption from Apple Intelligence in place of the event line, and a **✦ Rename** pill with a better name. The extension stays; a name already in the folder gets a number.
- **Key facts.** Documents show chips for a due date, a total with its currency, "Needs signature" or "Signed", "Paid", and the number of pages or slides.
- **Folders for downloads.** A file in Downloads offers **✦ Move to …** a folder you already file similar things in: by meaning with Lookout, otherwise when the folder's name appears in the file's name or caption, or for invoices and pictures.
- **Versions.** Files that are versions of one document ("Contract draft v2", "Contract draft v3", "Signed contract") collapse under the newest, with a **3 versions** pill to show the others. Dragging an older one out asks whether to send the newer one instead.
- **Tidy.** The header's wand button collects the renames and moves for Downloads in one sheet; uncheck what you don't want and apply them together, with one Undo.
- **Smart Filter from a sentence.** In **New Smart Filter…**, describe it ("everything for a client", "tax stuff"). Flix Files proposes a name, an emoji, and rules, shows how many files match now, and adds it with **Add to Sidebar**. Rules about what files are about match by meaning when Lookout is set up.
- **Where were you?** On the first open of a day, a card recaps the threads of your last day at the Mac, with buttons to reopen the main thread's files or show the second thread. It appears once per day.
- **More like this.** In a row's context menu: files in Flix Files close to this one in meaning, or without Lookout, files of the same kind from the same folder or with a shared name word.
- **Learning where you drag things.** Rows of a kind you dropped on the app in front before say "↺ you've sent PDFs here before". After a few drops Flix Files says what it noticed. It also notices folders you open at the same time of day and offers a Smart Filter for them once in the sidebar. These counts stay on this Mac; **Forget** in Settings erases them.
- **Ask Robi.** Select files and press Command-R (or **Ask Robi…** in the context menu). Robi suggests questions for the selection (totals and due dates for invoices, what changed between versions) or answers your own. Robi answers with the model chosen in Robi's settings: Claude with your API key sends the question and the selected files' contents to Anthropic; the on-device model keeps everything on this Mac. With Claude chosen and no key saved, the sheet says to add one in Robi's settings. Robi can't act on the files from here.

### Flix Pick

When another app shows an **Open** or **Save** window (a picker), **Flix Pick** puts the files that app most likely wants right beside it: a narrow rail of file icons next to the picker, which opens on hover to show up to five rows. Each row has the file's icon and name, why it is suggested, where it is, and when it was last used. Beside a Save picker the rows are folders.

- **Click** a row to select the file in the picker (a folder: the picker goes there). The app stays in front and its picker keeps the keyboard.
- **Option-click** or **double-click** also presses the picker's button (Open, Import, Save). A Save picker keeps the name you typed.
- **Drag** a row into the picker, as from Flix Files.

The reason line says what stood out: green **Picked here 3×** for what you chose in this app's picker before, purple **Part of …** for a file in the same thread as your last pick, orange **New in Downloads** for something that just arrived, and blue for kinds you drag to this app and files you used lately. Beside an Open picker only files of the types the app says it opens are listed (any file when it says nothing). Beside a Save picker you see the folders you saved to through it before, the folders of your recent files for that app, and folders you worked in lately. Files the sensitive guard flagged are never suggested.

When nothing fits, no rail appears. The **⋯** menu has **Not in** followed by the app's name, which hides Flix Pick for that app, and **Flix Pick Settings…**. In **Settings → Flix Files**, the **Flix Pick** card turns it off and lists the apps you hid it in, each with **Show Again**.

A file that is already listed in the picker is selected in place. Otherwise Flix Pick opens the picker's **Go to Folder** with the file's path, so that sheet flashes for a moment. It waits until you let go of Option, and does nothing if the app or the picker is no longer in front. While a password field has the keyboard it cannot type, and the footer says to drag the row in instead. In a picker's column or icon view, a click still goes to the file, but Option-click and double-click do not press the button, because Flix Pick cannot see what is selected there.

Flix Pick needs Accessibility permission for DOKK; without it, it stays hidden and the Settings card says so. It reads only the Open and Save windows themselves, never other windows. What you pick in them is counted on this Mac with **Learn where I drag things**, and **Forget** clears it. Reduce Motion replaces the slide and spring with fades; Reduce Transparency draws a solid panel. Flix Pick hides when the picker closes, when you switch apps, and when displays change.

## App badges

Enable **Settings → Features → App badges → Show app badges**, then allow Accessibility access using the controls in that card. The setting is off by default and applies to every display. Screen Recording is not required.

DOKK mirrors badge text exposed by application items in the system Dock. A pin and the system Dock match when their paths resolve to the same application. Apps absent from the system Dock and custom-drawn badges may not provide readable text. AX changes trigger a refresh where supported; a fallback five seconds after each completed scan covers missing notifications and permission changes. Long labels are visually truncated, with their full text available to VoiceOver.

A dock that uses **Line** icons marks badges with a ring instead of a red dot. When a badge appears, or its count rises, a red ring draws itself around the glyph and the glyph plays its motion. Pointing at the tile brightens and thickens the ring, and the app-name label adds the count, such as "2 new", plus the newest banner from that app when the Notification Feed is on. If Window Peek opens while that label is showing, the label does not disappear under the panel. It flies into Peek and becomes a strip on the panel's dock side: below the windows, or under the header on a top dock. The strip shows the sender, the count, and up to two lines of the message, and clicking it opens the app. When Peek opens before the label appears, the strip is already in the panel. Reduce Motion skips the flight. Clicking the tile or bringing the app to the front acknowledges the badge: a white ring draws over the red one and then draws out the same way. An acknowledged badge stays quiet, including after a relaunch, until its count rises again; pointing at the tile still shows the count. A badge that arrives while its app is frontmost is acknowledged straight away. Acknowledging is separate from Badge Memory's **Mark checked**. The Notification Feed tile uses the same ring for unread notifications, which clears when the feed opens. Reduce Motion fades the ring in and out and keeps the glyph still. Reduce Transparency drops the ring's glow. VoiceOver reads a ringed badge as new. Apps without a Line glyph keep the red dot. The banner preview is matched by app name, because macOS gives banners no app identity.

AX reads run outside the main actor and do not depend on pointer movement or animation frames. Disabling badges, disabling all docks, and shutdown clear the badges on screen and stop the reader. Sleep, display sleep, and an inactive login session do that too. They leave badge history as it was, and the 15-second grace keeps running from the last successful scan. A failed scan within that grace shows the last badges again. Permission loss clears badges on the next refresh. If scans keep failing after the grace, badges stay clear until one succeeds. Compilation is verified; live badge coverage and performance still need native acceptance. See [the acceptance record](ACCEPTANCE.md#app-badges-dee-10).

### Badge memory

Click an app badge, choose **Badge details** from its context menu, or press **B** in Focus Dock to review observed changes. **Mark checked** explicitly sets the comparison baseline; opening an app leaves it unchanged. History and baseline deletion controls are available in **Settings → Features → App badges → Review badge history**. See [Badge memory](BADGE_MEMORY.md) for retention limits and observation gaps.

## Notification Feed

The Notification Feed keeps the notification banners macOS shows, so you can read them after they disappear. It is off by default. Turn it on in **Settings → Features → Notification Feed → Collect notifications**, then allow Accessibility access with the **Enable** button in that card. DOKK asks macOS for access only when you click **Enable**. The first launch of a version with the feed also shows a DOKK Discovery tip with a **Turn On** button. Turning it on there opens the same Settings page when access is still missing.

A bell tile appears after Shelf on every dock. Its red badge counts what arrived since you last opened the feed, and the bell rings once when a banner arrives (Reduce Motion skips the ring). Click the tile to open the feed. Each entry shows the sending app, how long ago it arrived, and the title, subtitle, and text the banner showed. Click an entry to open the sending app. Its context menu also offers **Copy Text** and **Remove**. **Clear All** empties the feed. Right-click the tile to open, clear, or reach Settings.

Notifications from the same app stack, newest in front, with a count beside the app's name and the older ones peeking out underneath. Click a stack to unfold it; **Show Less** folds it again. The ✕ on a stack, or on an unfolded stack's header, clears that app's notifications, and so does **Clear N Notifications** in its context menu. A single notification is a plain row.

To clear a notification with a gesture, swipe left on it with two fingers on the trackpad, or drag it left with the mouse. A short swipe uncovers a red **Clear** button; a longer or quicker one clears it straight away. Swiping a stack clears the whole stack. Scrolling up and down is not affected.

Opening an app clears its notifications from the feed. Open one from the feed, and DOKK clears every notification with that sender, picking the running app if several share the name. Open the app anywhere else (its dock tile, Command-Tab, Spotlight), and its notifications clear only when the sender's name matches exactly one app. System alerts stay until you remove them. With the feed closed, you see this as a smaller badge.

Turn on **Clear when closed** in the feed's Settings card to empty the feed of everything you saw each time you close it. Notifications that arrive while it is closed stay, marked as new.

With the feed open, the up and down arrows select a notification or a stack, the right arrow unfolds a stack and the left arrow folds it, Return opens the app (or unfolds a stack), Delete removes the notification or clears the stack, Command-C copies its text, Command-Delete clears the feed, and Escape closes an uncovered **Clear** button or the feed. VoiceOver reads a stack as one item, such as "Mail, 3 notifications", with actions to open the app, expand, and clear.

What the feed can see:

- Only banners that appear on screen. Notifications held back by a Focus, apps whose banner style is None, and notifications that arrive while the screen is locked never reach the feed.
- Notifications that were on screen before you turned the feed on are collected only if their banner is still showing.
- Opening the macOS Notification Center sidebar does not add its older notifications.
- macOS gives DOKK the sending app's display name and no app identity. When the name matches exactly one installed app, the entry shows its icon and opens it. Otherwise the entry shows a placeholder and opens nothing. System alerts, such as an app asking to send notifications, are listed under System.
- An entry cannot reopen the notification itself, and removing an entry does not remove the notification from Notification Center.

The feed reads notification text while it is on. That text stays in memory on this Mac. DOKK never writes it to disk, logs it, or sends it anywhere, and usage analytics never include it. The feed keeps the 100 most recent entries. Turning the feed off or quitting DOKK clears it. Reading pauses during sleep, display sleep, and when another user is active, and the feed keeps its entries across those pauses.

The feed depends on how macOS draws its banners, which Apple does not document. A macOS update can change that. If it does, the feed stays empty rather than showing wrong entries. See [Notification feed](NOTIFICATION-FEED.md) for the measurements behind it and what still needs hands-on checking.

## Robi on your windows

Robi, the assistant behind the Launcher's **Ask Robi** button, can also sit on the window you're working in. It is off by default. Turn it on in **Settings → Windows & Focus → Robi → Show Robi on the focused window**, and allow Accessibility with the **Enable** button there. Screen Recording is optional: it lets Robi match the title bar's colour and read regions you pick. The first launch of a version with Robi also shows a DOKK Discovery tip with a **Turn On** button.

Robi is a small face on a tab that grows out of the top edge of the window in front, coloured like that window's title bar. When a window has no room above it, such as a maximized or full-screen window, the tab hangs down inside its top edge like a notch. Robi follows the window as you move, resize, or switch windows, and it never appears on DOKK's own windows, system UI, password fields, or apps you list under **Hidden in**.

**Move Robi.** Press Robi and drag sideways to slide the tab anywhere along the window's top edge, whether it sits above the window or hangs inside. It stops a little short of the corners, with a small give if you pull past them. Robi remembers the spot for that window, and for the app's other windows too, even after DOKK restarts. A press that doesn't move is still a click. You can drag while the question field or an answer is open, but not while you're picking a region. **Settings → Windows & Focus → Robi → Reset Tab Positions** puts Robi back in the middle everywhere.

When the tab hangs inside the window, hold Shift while you drag it to pull it away from the edge like goo. The further you pull, the harder it gets, and when you let go it snaps back with a wobble. With Reduce Motion, Shift-drag moves the tab like a normal drag.

**Ask Robi.**
1. Hover over Robi to wake it. Its eyes open and follow the pointer.
2. Click Robi, or press **⌥⇧⌘R** anywhere. If you have text selected in the app, that selection becomes the context. Otherwise Robi dims the window: drag across the part you mean, or click once for the whole window. Escape cancels. Shift-click Robi to skip the dimming and take the whole window straight away. When you let go of a dragged region, the dashed rectangle flies up into Robi, who looks suitably startled, while the question field is already open; with Reduce Motion it fades where it is.
3. The tab stretches into a question field. Type a question and press Return, or choose one of the actions below it. For text you can edit, the row starts with **Proofread**, **Improve**, **Translate**, and **Make Shorter**. For anything else it starts with **Explain**, **Summarize**, **Translate**, and **Do It**. **More** lists the rest: **Make More Formal**, **Make Friendlier**, **Draft a Reply**, **List To-Dos**, and the actions not already in the row. A moment later, Apple Intelligence may add up to three questions about what you picked, marked with sparkles. Click one to ask it. They are made on this Mac even when Claude answers, and only after you've clicked Robi. Turn them off with **Suggest questions** under **Answers**.
   For the whole window, the question field ends in a small picture button, **Attach picture**. When it's on, a picture of the window goes with every question, next to its text, which helps with charts, images, and layouts. When it's off, Robi still adds a picture when the window has too little text to read. It needs Screen Recording, and Robi remembers your choice.
   Clicking Robi in the question field steps back to picking, and clicking it again closes Robi. Shift-click closes it from the question field or while picking.
4. The answer appears in a card under the tab, with its headings, lists, bold text, code, and tables formatted. When it mentions something in the window, such as a button, a heading, or a line of text, those words are underlined with dots. Click one and Robi shows you where it is: the window dims a little and a ring lands on that spot, then fades after a few seconds. **Copy** puts the answer on the clipboard, **Replace Selection** swaps your selected text for it where the app allows, and **Paste into** pastes it into the app, which is how answers reach terminals. When you ask Robi to do something, with **Do It** or a question of your own, it can propose up to three steps: menu commands, and clicking, switching or typing into things in the window it read. The card lists them, and **Run** (or Return) does them in order. Nothing runs until you click **Run** or press Return. Each step shows its progress as it runs, the button turns green when they all ran, and Robi closes. If a step can't run because something changed, Robi stops there and shows which step it was.

While an answer is being written, **Stop** (or Escape) ends it. What arrived so far stays in the card, marked **Stopped**, and you can still copy or paste it. With Claude, stopping closes the connection to Anthropic, which is how a request is cancelled.

Switching to another window doesn't lose an answer. Robi sets it aside: the answer keeps being written, the card closes, and Robi follows you with a small dot on its face. The dot breathes while the answer is still coming and turns green when it's ready. Go back to the first window and the card is there again, still streaming if it isn't finished. Robi keeps one answer this way. It's dropped when you ask Robi something new, close the window, or leave it for ten minutes. Switching away while you're still picking or typing closes Robi as before.

Circle the pointer around Robi while it's awake and it gets dizzy.

Clicking Robi never activates DOKK, so the app keeps its selection and stays in front. While you type a question, your keystrokes go to Robi's field; closing the card gives the keyboard back to the app.

**Answers.** By default Robi answers with Apple Intelligence on this Mac, and what you pick never leaves it. Under **Answers** you can choose **Claude** instead, with your own Anthropic API key. Pick **Haiku 5.5** for the fastest and cheapest answers, **Sonnet 5.5** (the default) for a balance, or **Opus 5.5** for the most capable and most expensive ones, and set **Medium** or **High** effort. The card's footer names the model that answered. DOKK keeps the key in your Keychain, and your question and its context go from this Mac straight to Anthropic, billed to your Anthropic account. When Claude is chosen and no key is saved, Robi's card asks for one, or answers this question on this Mac instead.

Robi reads a window only when you click it or press its shortcut, and it keeps nothing afterwards: no history, and nothing written to disk. If you share usage statistics, Robi's requests and answers are shared in full, like those of DOKK's other AI features: your question, what you picked, and the answer, never your API key: anything that looks like an API key is removed. Pictures are not sent there. See [Robi](ROBI.md) for how it follows windows, what it can read in which apps, and its limits.

## App Health

App Health records how running apps use CPU, memory, wake-ups, and energy, as training data for a future model that tells a misbehaving app from a busy one. It is off by default and shows no alerts. Turn it on in **Settings → Dock Extras → App Health → Collect app health data**.

Every 20 seconds DOKK notes each app's CPU time, memory footprint, idle wake-ups, and energy, which app is in front, and how long since you last used the keyboard or mouse. If Accessibility is already allowed for DOKK, it also checks whether a few busy or frontmost apps respond; it never asks for the permission itself. Collection pauses while the Mac or its displays sleep and while another user is active. A status line under **Stored data** in Settings says whether DOKK is collecting right now.

With **Labelling mode** on, DOKK now and then asks whether a busy app is behaving as expected. Your answers label the data. The question appears next to the app's dock tile with a line saying what DOKK noticed, such as "Using 140% CPU for 3 minutes in the background". Answer **Expected**, **Misbehaving**, or **Not sure**; after Misbehaving you can say what seems wrong, or skip. The question never takes focus and stays put while you work elsewhere. It goes away by itself after a minute without an answer, and waits while the pointer is over it. Click it once to use the keyboard: Tab or the arrow keys to move, Return or Space to choose, Escape to close. At most eight questions appear in an hour, and its **⋯** menu can stop questions about one app or pause them until tomorrow. Settings shows both and can undo them.

When something feels wrong before DOKK asks, choose **Something's Off Right Now…** from the menu-bar menu. Pick the app from the list of the busiest apps (type to filter, or use the arrow keys and Return), then answer the same question. Escape closes the list without saving anything.

The data stays in a folder on this Mac for 30 days, up to 50 MB. Once there is data, **Show in Finder** at the end of the privacy note opens that folder. It holds app identifiers and numbers only: no window titles, file names, or content. Nothing is uploaded. **Export data…** saves a zip you can share deliberately, and **Delete all data** removes every file. See [App Health](APP-HEALTH.md) for the file format, the rules, and the limits.

## Vapor

Vapor deletes cache and build folders, such as `node_modules` or Xcode's DerivedData, without the Trash. The Trash is slow for folders like these because they hold tens of thousands of small files.

### Turn it on

Choose **Vapor** in the Tools section of the DOKK menu in the menu bar. A glass orb appears on the desktop. Choose it again to hide the orb. The folders you added stay in it for next time, and so does its position on each display. Drag the orb anywhere, on any display. Its highlight and shadow follow a light above the top of the screen.

### Add folders

Drag folders from Finder onto the orb, or onto its panel while the panel is open. Each one drops in as a small folder that tumbles to the bottom. Larger folders are bigger. Drag the orb and they slosh around. Hover over the orb to see how many folders it holds and their total size.

Vapor accepts folders only. It refuses files, apps and other packages, your home folder, its standard folders (Desktop, Documents, Downloads, Library and the like), system locations, and whole disks. The orb shakes and says why. Folders inside your home folder's standard folders are fine: `~/Library/Caches/org.swift.swiftpm` can go in, `~/Library` can't. Nothing inside a system location can.

### Suggestions from Finder

When Finder is in front, Vapor looks at the folder its front window shows. If that folder holds caches Vapor knows, small bubbles float next to the orb, with a line such as "3 caches in dokk-web". Click a bubble to add that folder, or click **Add All**. Click × to stop suggestions for that folder until Finder shows a different one. Nothing is added without a click. `dist`, `build` and `out` are never suggested, because some projects keep them in version control.

Reading Finder's folder needs permission to control Finder. Vapor never asks on its own: the panel shows **Turn On** until you decide. With Accessibility access, suggestions follow you as you move between folders. Without it, they update each time you switch back to Finder.

### Delete

Click the orb to open its panel. Each folder shows its size and file count, and a tag such as "npm packages" or "Xcode build cache". Folders Vapor doesn't recognize get an orange **Not a known cache** tag, so check them before deleting. Click × on a row to take a folder out, or **Clear** to empty the orb without deleting anything.

Press and hold **Hold to Delete** until the button fills. The folders fly into the orb, the orb evaporates them, and they disappear from Finder at once. For the next 5 seconds, **Undo** puts them back where they were. A folder whose place is taken by then, for example by a freshly reinstalled `node_modules`, or whose parent folder was moved, can't go back. It is removed, and the capsule says how many weren't restored. After that, DOKK removes the files in the background and shows how much space was freed. If DOKK quits before it finishes, it finishes on the next launch.

Right-click the orb for **Open**, **Delete All…**, **Clear Without Deleting** and **Hide Vapor**. With VoiceOver, the delete button's action deletes right away, since holding isn't practical there. Reduce Motion places folders already settled and replaces the animations with fades. Reduce Transparency uses solid colors instead of glass.

## Plugins

Plugins let other apps add a tile and a panel to your dock. A plugin comes inside its app: installing the app installs the plugin. Each plugin runs in its own process, so a plugin that stops never takes DOKK down.

**Turn a plugin on.** macOS asks you to approve each new plugin once:
1. Open **Settings → Plugins**. The page and its sidebar row count the plugins waiting for approval.
2. Click **Manage Plugins…** to open the system window, and turn on the plugins you want.
3. A newly approved plugin gets its tile right away, at the end of the plugin section. Plugins waiting for approval never appear in the dock.

**The plugin section.** Plugin tiles sit in their own section between your apps and DOKK's own tiles, such as the Notification Feed, Shelf, and Trash, with a divider on each side. With [DOKK Islands](#dokk-islands) on, the section is its own orchid island. Plugin tiles look like any other tile: the app's icon and, when the plugin has news, a red badge.

**Use a plugin.** Click its tile to open its panel above the tile, and click again or press Escape to close it. Everything below the panel's header comes from the plugin. Click inside the panel before typing; opening it never takes focus from the app you are using. A plugin can instead open its app when you click its tile.

**The tile's menu.** Right-click the tile, or click **⋯** in the panel's header, for these commands:
- **Open Panel** or **Close Panel**
- **Open** followed by the app's name
- **Restart Plugin**
- any commands the plugin adds. Some of them open the panel to show their result there.
- **Unpin from Dock**
- **Plugin Settings…**

**When a plugin stops.** Its tile turns grey with a small restart mark, and its badge hides because it may be out of date. An open panel shows that the plugin stopped and offers **Restart**. Restart from there, from the tile's menu, or from Settings. A plugin that does not answer within 15 seconds of starting counts as stopped too.

**Settings → Plugins** lists every plugin you turned on, with the app it comes from and whether it is running. Use the **Pinned** switch to show or hide a plugin's tile. An unpinned plugin stays installed but does not run. Turning a plugin off completely happens in **Manage Plugins…**.

DOKK checks for newly installed plugins when it comes to the front and when you open the Plugins page.

## DOKK Discovery

**DOKK Discovery** offers occasional local feature tips. A minute after launch, Discovery announces the Notification Feed until you turn it on or choose **Don't show again**. Later launch tips announce DOKK Islands, Robi, Radar's Shift-Command-Space shortcut, and Flix Files. Disable tips in **Settings → Features → DOKK Discovery**. See [Discovery](DISCOVERY.md) for scheduling, privacy, and acceptance limits.

## Settings

Choose **Settings…** from the menu-bar item or app menu.

### Features and per-display defaults

**Settings → Features** collects DOKK's opt-in capabilities: Session Capsules, the Shelf, the Trash tile, and Window Peek with its Window Access and Screen Recording permissions. It sits beside General, above the Defaults section, because everything in it is app-wide.

That is the distinction the sidebar draws. Panes under **Defaults** describe how a dock looks and where it sits, so each display can override them individually. A feature is either on or off for DOKK as a whole; no display holds its own copy. Appearance, Position, and Behavior keep their per-display overrides exactly as before.

### Displays and inheritance

The Settings sidebar retains the appearance/position panes, search, cards, and live previews, and adds connected and remembered displays. App-wide General and Features sit above them. **Defaults** changes the shared values. Selecting a display exposes **Show Dock** and the same controls. Editing a control creates an explicit override; **Use Default** restores inheritance for that control. **Use Defaults** clears all appearance, position, and behavior overrides on that display while preserving its pins and visibility.

With multiple connected desktop displays, selecting a display in the active Settings window outlines that monitor and shows its name. The marker stays across settings categories, works when that display’s dock is disabled, and disappears on Defaults, disconnected profiles, or leaving Settings. Mirrored followers do not receive separate markers.

New displays start enabled and copy the primary display’s current pins once, including an empty list. Later pin changes remain local. Disconnected displays remain editable and recover their settings on reconnect. You can disable every dock and reopen Settings from the menu-bar item to recover.

Display profiles use public ColorSync UUIDs, independent of screen order, names, and primary-display changes. Mirroring renders one dock using the mirror source’s profile; follower profiles remain saved. If macOS supplies missing or duplicate identity, affected docks use temporary state for that connection and Settings reports the limitation. Temporary profiles never replace saved profiles.

Existing settings remain shared defaults under their original preferences key. Legacy pins are retained and migrated to the initial primary profile; each display’s pins are stored separately. Malformed data is reported without silently replacing saved bytes. Unreadable display metadata blocks profile edits; unreadable pins block pin writes for that display. There is no profile deletion or repair screen yet.

### Position and appearance

Choose **Settings…** from the menu-bar item or app menu (⌘, while DOKK is active). The single native Settings window applies valid edits immediately and saves them automatically.

| Control | Range / options | Default |
| --- | --- | --- |
| Icon size | 32–96 points | 48 |
| Maximum magnification | 1.0×–2.0×, in 0.05 steps | 1.4× |
| Item spacing | 0–24 points | 4 |
| Edge | Bottom / Top / Left / Right | Bottom |
| Alignment | Left / Center / Right above or below; Top / Center / Bottom beside | Center |
| Along-edge offset | −1,000 to +1,000 points | 0 |
| Edge distance | 0–300 points | 8 |
| Position relative to | Usable desktop / Screen edge | Usable desktop |
| DOKK tile position | Far end left or top / after any pin / far end right or bottom | Far left or top |

Numeric controls support sliders and locale-aware typed values. Invalid drafts never enter layout calculations; leaving the field restores the last accepted value. **Restore Defaults** on the Defaults page resets shared configuration only and preserves display overrides, visibility, and pins. Unreadable saved settings are left intact and reported in Settings; Restore Defaults explicitly replaces them.

Positive along-edge offsets move right on top and bottom docks and down on side docks. Edge distance measures from the reference frame to the outer edge of the glass. Placement keeps the magnification envelope on the display, so alignment and large offsets can be constrained near an edge. Requested values remain saved across geometry changes. Crowded docks may use smaller icons than requested before scrolling; the requested size returns when space is available.

Top placement always uses **Usable desktop**. Its **Position relative to** picker is disabled and explains the menu-bar and notch restriction. The saved reference choice, including a display override or inheritance, returns when another edge is selected. Top icons stay upright, with indicators above, magnification and labels below, and outward animations moving upward. Activation remains a separate setting; a physical top-edge activation zone can also reveal the menu bar.

A 1.0× maximum disables magnification; Reduce Motion also disables it without changing the saved preference. Glass thickness stays fixed during hover. Icons magnify inward and labels remain upright in a separate inward area. Screen-edge positioning can overlap the system Dock; neither mode changes macOS preferences. Settings resolve separately for each display. Auto-hide and activation behavior can be configured separately in the Behavior pane.

Changing edges reuses the same alignment, offset, edge distance, and activation dimensions. Both side docks order pins and running apps from top to bottom. Pin order and keyboard selection survive edge changes. Switching between horizontal and vertical layout resets scrolling to the start unless keyboard focus requires revealing the selected app; switching between edges on the same axis preserves scrolling. Edge changes apply immediately and cancel obsolete drag and visibility work. Old settings load as bottom placement.

### Background and idle fading

Appearance includes background and idle controls in shared defaults and per-display overrides. Existing installations keep their visible background and do not fade until **Fade when idle** is enabled.

| Control | Range / options | Default |
| --- | --- | --- |
| Show background | On / Off | On |
| Fade when idle | On / Off | Off |
| Fade target | Entire dock / Background only / Icons and indicators only | Entire dock |
| Idle opacity | 0–100% of normal appearance, in 5% steps | 40% |
| Idle delay | 0–30 seconds, in 1-second steps | 3 seconds |
| Fade-out duration | 0–2 seconds, in 0.05-second steps | 0.3 seconds |
| Restore duration | 0–0.5 seconds, in 0.05-second steps | 0.1 seconds |

Turning off the background leaves floating icons with the same geometry and hit regions. When enabled, the background uses native Liquid Glass without a steady opacity modifier. The former Background opacity preference remains stored for compatibility but no longer changes the material; its slider has been removed.

Idle means no interaction with that display's dock. Working elsewhere allows it to fade. Idle opacity multiplies normal appearance. At 50% idle opacity, Entire dock temporarily fades the background and icons to 50%. This intentionally weakens the glass while idle; Icons and indicators only preserves native glass throughout the idle period. Labels, keyboard outlines, launch progress, and error feedback retain full opacity.

Pointer entry, keyboard focus, VoiceOver focus, dragging, menus, mouse-button interaction, and errors restore visibility and prevent further fading during interaction. Even at 0% idle opacity, the dock retains its hit regions and restores on pointer entry. Auto-hide takes precedence; hidden docks do not schedule idle fading, and every reveal starts at normal opacity. Sleep, display refreshes, and teardown cancel stale deadlines. Each dock owns its own idle timing.

Reduce Motion restores instantly and caps fade-out at 0.1 seconds. Reduce Transparency suppresses idle fading and uses an opaque background when enabled, while preserving saved preferences. A hidden background stays hidden. The Normal and Idle samples show the effective appearance; **Play Preview** includes the configured idle delay and cancels when settings change or the view closes.

Compilation is verified; hands-on acceptance for material opacity, restoration timing, and native interaction remains pending in the [acceptance record](ACCEPTANCE.md).

### App visibility and section buttons

Under **Behavior → App visibility**, choose **Show all**, **Hide running apps**, **Collapse running apps**, **Hide pinned apps**, or **Collapse pinned apps**. Each display can override the shared default independently. Only one section can be hidden or collapsed at a time. Show all is the default.

Pinned apps remain in the pinned section while running. The running section contains only unpinned running apps. Hiding a section removes its icons from the dock without changing saved pins or quitting apps.

Collapse replaces a section with a group button showing its app count, including zero. Click the button to expand or collapse the section. The button stays before its apps when expanded. Expansion survives auto-hide, pointer exit, app launches, and sleep while that dock remains alive. Restarting, recreating the dock, or changing its effective visibility choice starts it collapsed.

Group buttons participate in Focus Dock navigation. Press Return or Space to toggle the selected group. VoiceOver announces its action, count, and expanded state. Hidden apps are excluded from navigation and hit testing. Groups follow the dock's icon fading settings while keyboard outlines stay visible.

Hold a valid app drag over a collapsed pinned-group button for 0.5 seconds to expose insertion positions. The section returns to its previous expansion state when the drag ends. Dropping directly on the button appends pins. Completely hidden pins reject direct drops; **Pin** and **Pin on Display** remain available through app menus.

### App-name tooltip presets

Under **Appearance → App names**, choose one complete preset. Every choice combines its design, placement, hover delay, and entrance. Shared defaults and independent per-display overrides work like running indicators. **Classic** preserves the original rounded material label; **Off** hides visual labels while keeping accessible app names.

| Preset | Design | Placement | Hover delay and entrance |
| --- | --- | --- | --- |
| Classic | Rounded material | Inward | Immediate, instant |
| Glass pill | Bordered material capsule | Inward | 0.15 seconds, fade |
| Compact | Small material label | Inward | 0.35 seconds, fade |
| Plain | Text with contrast shadow | Inward | Immediate, instant |
| Bold | Larger semibold text on an opaque plate | Inward | 0.15 seconds, fade |
| Outline | Opaque plate with a fine outline | Inward | 0.20 seconds, fade |
| Accent | Accent-colored capsule | Inward | 0.15 seconds, fade |
| Speech bubble | Material bubble with a pointer | Inward | 0.20 seconds, lift |
| Name card | App icon and up to two name lines | Inward | 0.40 seconds, fade |
| Leading tag | Material label with an accent rule | Before icon | 0.15 seconds, slide |
| Trailing tag | Material label with an accent rule | After icon | 0.15 seconds, slide |
| Leading outline | Compact outlined label | Before icon | 0.30 seconds, fade |
| Trailing pill | Accent-tinted material capsule | After icon | 0.30 seconds, fade |
| Dock caption | Material capsule | Dock center | Immediate, crossfade |
| Dock title | Larger text on an opaque plate | Dock center | 0.20 seconds, crossfade |
| Lift | Rounded material | Inward | 0.20 seconds, lift |
| Pop | Accent-bordered material | Inward | 0.15 seconds, restrained scale |
| Spectrum | Static multicolor border | Inward | 0.20 seconds, fade |

Inward means toward the desktop, adapting to each dock edge. Before and after follow app order within the inward label area. Dock-centered captions stay anchored to the visible resting dock. Labels stay upright and fit within the display and viewport. Before and after try the opposite side when space is limited, then fall back to the icon's inward position.

Keyboard-selected entries show their label immediately. Pointer exit, dragging, menus, hiding, and error feedback clear labels and pending delays. Tooltips remain click-through, do not steal focus, and do not extend auto-hide retention. Showing one does not resize the dock. Section buttons use the chosen design for their localized action label.

The gallery uses the same renderer as the dock. Hovering a card, or moving keyboard focus to it, hides its label and replays that preset's hover delay and entrance beside a sample icon in its placement; leaving the card restores the static label. **Play Preview** demonstrates the selected delay and entrance on an inert sample. Reduce Motion substitutes short fades for movement and scale; Reduce Transparency uses opaque backgrounds. No preset runs a continuous animation.

Compilation is checked separately from hands-on appearance and interaction. See the [acceptance record](ACCEPTANCE.md) for the outstanding runtime scenarios.

### Multi-monitor docks

In **Settings → Features → Multi-monitor docks**, enable secondary docks to show only apps
with visible windows on their display in the running section. Only the running-only app list
is filtered; pins, folders, utility tiles, and Behavior → App Visibility keep their normal
behavior on every display. The primary dock's running list is unchanged.
Finder is the exception: on filtered secondary docks, even its pin appears only when a
visible Finder window occupies that display. The desktop does not count; the pin stays saved.
Screen Recording access is required through the permission controls in Features. If access
or window enumeration is unavailable, docks show their ordinary contents. Disabling the
primary dock also restores ordinary contents on the remaining docks.

Window metadata refreshes every three seconds while this mode has multiple enabled displays.
A spanning window belongs to the display with the largest overlap. Apps with windows on
several displays appear on each relevant dock. Minimized, hidden, and other-Space windows
have no guaranteed assignment; the primary dock keeps their apps available. Finder is an
app icon, not a separate tile per Finder window. This feature does not redirect minimize
animations or provide system Dock minimize targets.

### Auto-hide and activation zones

Choose **Behavior** under Defaults or a display to configure automatic hiding. Every control supports an independent per-display override. Existing installations remain always visible until you turn auto-hide on.

| Control | Range / options | Default |
| --- | --- | --- |
| Automatically hide | On / Off | Off |
| Activation location | Dock position / Screen edge | Dock position |
| Activation length | Dock length / Custom length | Dock length |
| Custom length | 32–8,192 points | 320 |
| Activation depth | 1–90 points | 8 |
| Along-edge offset | −4,096 to +4,096 points | 0 |
| Reveal delay | 0–2 seconds | 0.10 |
| Hide delay | 0–5 seconds | 0.40 |
| Animation duration | 0–1 second | 0.20 |
| Approach indicator | On / Off | Off |
| Approach color | Contrast with wallpaper / Accent color | Contrast with wallpaper |

A dock-position zone starts at the resting glass outer edge; a screen-edge zone starts at the selected physical display edge. Length follows the dock axis and depth extends inward. Dock length follows the resting glass, independently of hover magnification. Geometry fits to the current display without rewriting requested dimensions. The Settings diagram illustrates the zone and the safe approach area. **Show Zone** draws a click-through outline for 10 seconds on the selected connected, enabled desktop display. It updates during edits and closes with Settings or a changed selection.

Resting the pointer in the zone starts the reveal delay; leaving cancels it. The revealed dock stays visible while the pointer is over it or in the connecting approach area, and while you use a mouse button, its context menu, keyboard focus, or VoiceOver focus. After interaction ends and the pointer leaves, the hide delay begins. Re-entering cancels the delay or reverses an ongoing hide. Trigger and approach areas never capture clicks.

#### Approach indicator

Turn on **Glow as the pointer approaches** under **Approach Indicator** to see where a hidden dock will appear. A soft glow rises from the screen edge once the pointer is within 200 points of the activation zone's inner side, and within 120 points of either end. It strengthens as you get closer, then surges over the last few dozen points: each step nearer brightens and widens it more than the one before, with a hot spot under the pointer at the zone. It follows the pointer along the edge, tapers softly at both ends instead of stopping in a line, and fades out over the reveal animation as soon as the dock starts to appear. It only shows while auto-hide has the dock hidden.

**Contrast with wallpaper** draws a light glow on a dark wallpaper and a shadow on a light one, judged from the strip of wallpaper next to the dock edge. macOS posts no wallpaper-change notice, so DOKK re-reads it when an approach begins, at most every 10 seconds. **Accent color** uses the system accent. Reduce Motion keeps the glow's size fixed and changes only its opacity; Reduce Transparency replaces the translucent glow with a solid bar along the zone. The glow is click-through, never takes focus, and does not appear in full-screen Spaces, matching the dock panel.

**Show a ghost of the dock** (on by default) fades a monochrome outline of the dock into the glow during the surge: invisible until roughly 70 points from the zone, faint at about 50, and at full strength at the zone. It sits exactly where the dock will rest, with the dock's glass and each tile at resting size, so it shows both how far you still have to go and what is about to appear. Icons are drawn as grayscale imprints whatever the icon style; tiles drawn from symbols, such as the App Launcher, show as blank slots. The ghost appears first under the pointer and spreads across the whole dock as you close in, rising a few points into place. It is white over a light or accent glow and graphite over a shadow. Reduce Motion drops the rise and the spread and changes only opacity; Reduce Transparency draws crisp outlines without imprints. The ghost is a snapshot from the dock's last layout, so an overflowing dock shows the icons that were scrolled into view when it hid.

**Focus Dock** reveals its target immediately and preserves existing keyboard navigation. Hidden docks have no invisible click targets or accessibility elements. A launch error reveals only its initiating dock and holds it until dismissed; pending launches alone do not prevent hiding.

#### Animation styles

All ten are available immediately, grouped in Settings with a descriptive subtitle. The table describes bottom placement:

| Group | Name | Effect |
| --- | --- | --- |
| Smooth Operators | **Glide & Seek** (default) | Slide down and fade |
| Smooth Operators | Slip Away | Slide down |
| Smooth Operators | Ghost Mode | Fade |
| Taking the Scenic Route | Up, Up & Away | Lift and fade |
| Taking the Scenic Route | Exit Stage Left | Slide left and fade |
| Taking the Scenic Route | Right on Cue | Slide right and fade |
| A Little Drama | Mini Me | Scale and fade |
| A Little Drama | Curtain Call | Vertical wipe |
| A Little Drama | Squeeze Play | Horizontal wipe |
| A Little Drama | Boing Voyage | Bounce and fade |

On side docks, slides move outward through the selected edge; lift and bounce move inward. The former left/right effects move up/down and are named Up & Out and Down & Out. The inward lift is named Into the Room. Wipes close across the thickness or along the length, and scaling anchors at the outer-edge midpoint. Settings previews and descriptions follow the selected edge.

Reveal reverses the selected hiding sequence. **Play Preview** runs an inert sample; selecting a style does not repeatedly trigger live docks. A zero duration makes transitions instant. Reduce Motion replaces movement, scaling, and wipes with a fade lasting at most 0.10 seconds, including in previews. Glass remains fixed-thickness during hover, and visibility effects use a separate presentation transform and clipping envelope.

Auto-hide does not inspect overlapping app windows, use pressure gestures, modify the system Dock, or request permissions. Screen-edge triggering may also reveal the system Dock unless it is [tucked away](#tuck-away-the-macos-dock). Runtime acceptance for these interactions is still pending.

### Tuck away the macOS Dock

DOKK can move the macOS Dock out of the way for you. Click **Tuck Away macOS Dock** in **Settings → Behavior** or on the tour's macOS Dock page. DOKK changes four of the Dock's own settings and restarts the Dock, which takes about a second:

| Dock setting | `com.apple.dock` key | Value while tucked away |
| --- | --- | --- |
| Automatically hide and show the Dock | `autohide` | On |
| Delay before the Dock appears | `autohide-delay` | 10 seconds |
| Size | `tilesize` | 16 points, the smallest macOS allows |
| Position on screen | `orientation` | Left, or Right when DOKK's dock on the main display sits on the left edge |

The macOS Dock is still there. Rest the pointer on its edge for 10 seconds and it slides out. The delay is long enough that it never appears by accident and short enough that you can always reach it, even when DOKK isn't running. ⌥⌘D, the macOS shortcut that turns automatic hiding off and on, also still works.

Click **Restore macOS Dock** to bring it back. DOKK writes back the values you had before, removes the settings that weren't set before so macOS uses its own defaults again, and restarts the Dock. If you changed one of the four settings yourself in System Settings while the Dock was tucked away, DOKK keeps your change.

The switch applies to the whole Mac. It appears at the top of Behavior for shared defaults and for every display, has no per-display override, and **Restore Defaults** doesn't change it. It stays usable when dock settings can't be read, so Restore always works. A small diagram shows where the macOS Dock sits next to DOKK's dock, and the status line says which edge it's tucked away on. Search Settings for *macOS Dock*, *tuck*, or *restore* to find it.

**Quitting DOKK restores the macOS Dock**, so you're never left without a dock. This includes quitting to install an update and logging out. The switch stays on: the next time DOKK starts, it tucks the Dock away again, which restarts the Dock a second time. At login, the macOS Dock can appear briefly before DOKK starts.

When you move DOKK's dock on the main display onto or off the left edge, the macOS Dock switches sides to stay out of its way. That is the only change that restarts the Dock while DOKK keeps running.

If DOKK crashes or is force-quit, it can't restore anything, so the Dock stays tucked away. The next launch picks up where it left off: it keeps the Dock tucked away if the switch is on and restores it if the switch is off. DOKK keeps a note of your previous values in its own preferences until a restore succeeds, so a crash never loses them. If that note itself can't be read and the Dock still has DOKK's values, the next launch returns those four settings to the macOS defaults, so the Dock is visible again. If you delete DOKK while the Dock is tucked away, rest the pointer on the Dock's edge for 10 seconds, turn off automatic hiding in **System Settings → Desktop & Dock**, or run this in Terminal:

```sh
defaults delete com.apple.dock autohide-delay
defaults delete com.apple.dock tilesize
defaults delete com.apple.dock orientation
defaults delete com.apple.dock autohide
killall Dock
```

These commands return the four settings to the macOS defaults, which aren't necessarily the values you had before.

If your organization manages the Dock with a configuration profile, DOKK says so and changes nothing. If macOS rejects a change, DOKK puts back what it wrote and reports it.

Restarting the Dock closes Mission Control, Launchpad, and any open Dock menu, and the screen flickers briefly. DOKK's app badges can blink while the Dock comes back. No permission is needed. Apple doesn't document these keys, so a future macOS version could ignore them.

### Launch at login

Open **Settings → General → Launch at Login** to start DOKK automatically when you sign in. General sits above Shared Defaults and applies to the whole app. Appearance remains the initial Settings pane. Search for login, startup, or automatic launch to find General.

The toggle reflects macOS’s registration status. It stays off until approval is granted. If approval is required, use **Open System Settings…** to open Login Items, or **Cancel Request** to withdraw the registration. Returning to the Settings window refreshes the status, including changes made outside DOKK. An unavailable status provides Refresh and the System Settings link. Errors appear in General without automatic retries.

Turning off Launch at Login prevents future automatic launches and leaves DOKK running. Login startup follows normal startup: configured docks and the menu-bar item appear without opening Settings or deliberately taking foreground focus. General remains usable if display settings have a storage error, and Restore Defaults does not change login registration.

The implementation uses `SMAppService.mainApp`; it stores no duplicate preference and installs no helper or launch-agent plist. Registration is opt-in. Real registration and logout/login acceptance require a consistently signed installed copy; see [acceptance notes](ACCEPTANCE.md#launch-at-login).

## App updates

DOKK uses Sparkle’s update engine with a DOKK-owned native update window. Consent, release notes, download progress, errors, and installation choices use DOKK’s UI. Choose **Check for Updates…** from the DOKK menu, or configure automatic checks in **Settings → General**. Scheduled updates appear as **Update Available…** in the menu without taking focus. You can hide a download and reopen it from **Show App Update…**, or cancel it explicitly. The ready screen offers a restart now or installation when DOKK quits. macOS may still show an administrator authorization dialog. The release process is described in [release instructions](UPDATES.md).
