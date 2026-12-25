# DOKK Hub

The DOKK Hub is one large glass window for apps, windows, and files. It opens from the DOKK tile,
which replaced the App Launcher tile. The header holds the window's traffic lights, the DOKK
wordmark, the **Apps**, **Windows**, and **Files** switcher, and a search field for the visible tab.

Only one Hub exists. It opens above the dock whose tile, Focus Dock, or drop opened it, or where you
last left it from that dock. The Hub
replaced both launcher styles: the Compact popover and the Full presentation that expanded the
dock. The Apps tab carries the whole launcher. Validation status is in the
[acceptance notes](ACCEPTANCE.md#dee-121-dokk-hub).

The glass carries a soft tint in the window background color, white in light mode and near black
in dark mode, so text and icons stay readable over bright or busy wallpapers. Turn off
**Settings → Dock Extras → DOKK Hub → Tint the glass** (on by default) for clear glass. An open
Hub fades to the new setting over a quarter of a second.

## Opening and closing

Click the DOKK tile, press Return on it in **Focus Dock**, or use its VoiceOver action. The Hub
opens on the tab it showed when it last closed. Files opens with keyboard focus in the listing.
Apps and Windows open with focus in the search field. Opening the Hub closes folder stacks, the
Shelf and other dock popovers, Window Peek, drive cards, and Focus Dock.

Drop files on the DOKK tile or on the open Apps tab, or choose **Use in Launcher** from a Shelf
selection, to open the Apps tab in file-action mode. For one picture, or one file Lookout has read,
the file actions start with **Find Similar**, which searches with it in the Files tab. The Windows tab does not accept drops. **Open in Hub** on a folder stack, the Downloads stack, or a drive opens the
Files tab on that folder. See [Open in Hub](#open-in-hub).

### The window

The Hub is always a window, like a Finder window. It stays open after you open an app, a window, or a
file, and when you click elsewhere. Other windows can cover it.

It first opens above the dock: centered on it, 12 points away, on the inner side of whichever screen
edge the dock is on. It is 1,180 by 640 points, shrunk to fit the display with a 16-point margin. It
grows out of the DOKK tile when it opens and shrinks toward it when it closes.

Drag the header to move the window, and its edges to resize it down to 900 by 500 points. The Hub
remembers both:

- Each dock's tile has its own remembered place. If you drag the Hub to another display, the tile you
  opened it from and the tile on that display both bring it back there.
- The place belongs to a display. Rearranging displays keeps the window on the same one. While that
  display is disconnected, the Hub opens above the dock, and the place is used again once the display
  is back.
- A place that no longer fits, for example after a resolution change, is moved and resized to fit.

Once the window was moved or resized, the header shows **Move back to the dock**. It glides the window
back above the dock at the default size and forgets the remembered place.

### Clicking the tile while the Hub is open

- The Hub has keyboard focus and no window covers it: it closes, and the app you last used becomes active again.
- The Hub is behind other windows, on another Space, or minimized: it comes to the front where you
  are, and the tile pulses once. Your Space does not change, and the Hub also appears over full-screen
  apps.
- The Hub is on another display and was opened from there: it moves to this display and keeps its tab
  and search text.

### Closing

The red traffic light and ⌘W close the Hub and reactivate the app you last used. With several browser
tabs open in Files, ⌘W closes the current one first. Escape never closes the Hub; it clears the search.
See [Escape order](#escape-order). Closing the Hub does not stop copies or moves, or an uninstall that
is already running.

### The DOKK tile

On a dock with app icons, the tile is the DOKK mark on a dark face over a rainbow
halo. The halo brightens and grows while the Hub is open, and turns only while the Hub has keyboard
focus or the pointer is on the tile. On a Line dock, the tile glyph stays lit
while the Hub is open. While the Files tab copies or moves files and the Hub is closed, an accent
progress ring circles the tile. VoiceOver reads the tile as **DOKK Hub** and reads the transfer
percentage as its value.

The tile's place in the dock is set under **Settings → Dock → Position → DOKK Hub → Tile position**,
or by dragging it. See [DOKK tile position](GUIDE.md#dokk-tile-position).

## Tabs

The switcher has a sliding selection pill. ⌘1, ⌘2, and ⌘3 select Apps, Windows, and Files. The
Hub saves the selected tab as soon as you switch.

⌘F focuses the header search field. Each tab keeps its own search text, and the field shows that
tab's prompt. The text stays when you switch tabs, and while the Hub stays open. Closing the
Hub clears every tab's search text; Files returns from its results to its
panes. Moving the Hub to another display with that display's tile keeps the text. Typing a character
while a tab's content has focus moves it into the search field.

### Escape order

Each press of Escape does the first of these that applies:

1. The visible tab handles it. Apps cancels Robi, then drops the arrow-key selection. Files closes
   Lookout's onboarding card, closes Quick Look, cancels a rename, or clears a search with a picture
   (the picture and the words). Windows has no Escape step of its own.
2. The Hub clears the visible tab's search.

## Apps tab

The Apps tab is the app launcher: Suggested cards, app browsing, mixed search, Robi, DOKK's tools,
and file actions. See [Apps tab](LAUNCHER.md) for its full behavior.

## Windows tab

The Windows tab shows open windows grouped by app, on every display. A summary bar reads, for
example, **5 windows in 3 apps**. Groups are ordered by their
frontmost window. Apps with only minimized or hidden windows come after them. Within a group,
visible windows come first in front-to-back order, then minimized windows, then windows of hidden
apps. Each window card has a thumbnail and the window title, or the app name when the window has
no title. Minimized and hidden windows show the app icon with a **Minimized** or **Hidden** badge.

The tab lists regular apps only. It skips DOKK, background and menu-bar apps, and windows smaller
than 40 points. Windows on other Spaces are left out. Minimized windows and windows of hidden apps
appear whatever their Space.

Search matches app names and window titles. Every word must appear, ignoring case, accents, and
character width. A word that matches an app name keeps all of that app's windows. The summary
counts follow the search.

The list refreshes when an app launches, quits, hides, or unhides, and when the Space changes.
It also refreshes when another app becomes active. There is no timer.
A window opened, closed, or moved inside a running app appears after the next refresh or when the
tab opens again.

### Permissions

The tab never asks for a permission. Each missing permission shows a hint row with **Open System
Settings**, which opens the matching privacy pane.

| Permission | With it | Without it |
| --- | --- | --- |
| Screen Recording | Window thumbnails | App icons instead of thumbnails. Titles come from Accessibility, or are missing when it is off too. |
| Accessibility | Minimized windows, hidden apps, and raising one exact window | Only on-screen windows of the current Space. A click activates the app instead of one window. |

### Keyboard and activation

- Down and Up move to the nearest card below or above. From the search field, Down moves into the
  cards.
- Left and Right move in reading order. In the search field they move the text cursor.
- Return activates the selected card. With a search and no selection, Return activates the first
  result.

Clicking a card, or pressing Return, unhides a hidden app and raises the window. A minimized window
is restored. Without Accessibility, DOKK activates the app instead. The Hub stays open behind
that window.

## Files tab

The Files tab is a file browser: a sidebar, browser tabs, one or two panes, a preview column, and a
status bar.

### Sidebar and drives

**Favorites** starts with Recents, Desktop, Documents, Downloads, your home folder, and
Applications. Recents comes from Spotlight. **Drives** lists the startup disk and every mounted volume under
`/Volumes`, each with its free space. The list updates when volumes mount, unmount, or are renamed.

External disks, disk images, and network volumes have an eject button. The startup disk does not. While it ejects, the row dims and shows a
spinner. If an app is using the volume, an alert names that app. Panes showing a folder on an
ejected volume move to your home folder.

### Adding folders to the sidebar

Add a folder to Favorites in any of these ways:

- Drag it to the top or bottom edge of a Favorites row, or below the last one. A slot opens and
  shows the row the drop will create. Dropping on the middle of a row still moves or copies the
  items into that folder.
- While a folder is dragged over the Hub, a dashed **Add folder here** row waits at the end of
  Favorites.
- Right-click it and choose **Add to Sidebar**, or select it and press ⌃⌘T. The folder's icon flies
  into its new row. Right-click empty pane space to add the folder the pane shows.

A label under the pointer names what a drop will do: **Add to Sidebar**, **Move to** a folder, or
**Copy to** one. Only folders are added; files, packages, app bundles, and drives are not. A
folder that is already in the sidebar moves to the drop position, or pulses when added again from
the menu. A removed place comes back as that place when its folder is added.

Drag any Favorites row, built-in or added, to reorder it. Drag it out of the sidebar and release
to remove it with a poof, or right-click it and choose **Remove from Sidebar**. A toast offers
**Undo** (⌘Z) for five seconds. **Restore Default Places**, in the Favorites header's context menu
and in **Settings → DOKK Hub**, brings removed places back in their default positions and keeps
added folders.

Added folders are saved as bookmarks, so a folder renamed or moved in Finder keeps its row and
shows its new name. A deleted folder, or one in the Trash, dims and shows a warning; clicking it
explains and offers to remove it. A folder on an unplugged drive dims, reads "not connected", and
works again when the drive mounts. Two rows with the same name show their enclosing folder.

### Browser tabs and split view

⌘T or the **+** button opens a new browser tab with the current folder, sort, and view. ⌘W closes
the current browser tab when there is more than one. With one browser tab, ⌘W closes the Hub.
Click a tab to select it. A tab's close button appears on hover, and middle-clicking a tab closes
it, as in a web browser. Neither closes the last browser tab.

Middle-click a folder to open it in a new browser tab, as with a link in a web browser. This works
on folders in every view, on sidebar rows, and on breadcrumb segments. If a browser tab already
shows the folder in one of its panes, DOKK switches to that tab and makes the pane active instead.
The new tab uses the current view and sort and starts without back history. Shift-middle-click
opens the folder in a background tab at the end of the strip and stays where you are. If a tab
already shows the folder, Shift-middle-click does nothing. Middle-clicking a file, a package such
as an app, or a search result does nothing.

**Split View** in the status bar, or ⌥⌘S, shows two panes side by side. The second pane starts in
Downloads and keeps its folder when you turn split off. Each pane has its own folder, sort,
history, and selection. Both use the browser tab's view. Click a pane, or press Tab or Shift-Tab,
to make it active. The sidebar, back and forward, the keyboard, and the current-folder search
scope apply to the active pane. Split view hides the Kind column.

### Views, sorting, and navigation

The status bar switches between **List**, **Icons**, and **Columns** for the current browser tab.
These views have no keyboard shortcuts, because ⌘1 to ⌘3 switch Hub tabs.

- **List** shows Name, Date Modified, Kind, and Size. Size is the space a file takes on disk.
  Folders show no size.
- **Icons** shows Quick Look thumbnails in a grid, with each file's size or each folder's item
  count.
- **Columns** shows one column per folder, from the nearest sidebar location to the current
  folder.

Click a column header in List to sort by it. Click it again to reverse the order. Name and Kind
sort ascending first, and Date Modified and Size newest or largest first. Names sort the way Finder
sorts them, so "File 2" comes before "File 10". Folders stay on top only when sorting by name. The
sort also applies in Icons and Columns, which have no sort control. Hidden files are never shown.

The breadcrumb bar starts at the nearest sidebar location or volume. Click a segment to go there.
Segments also accept drops; see [Drag and drop](#drag-and-drop).
Back and forward, or ⌘[ and ⌘], move through the pane's last 50 folders. ⌘↑ opens the enclosing
folder and selects the folder you left.

### Preview column and Quick Look

**Show Preview** in the status bar toggles a preview column on the right. One file shows a live
Quick Look preview after the selection settles. A folder shows its icon, and several items show a
fan of up to three icons. Below the preview are the name, kind, size, and modification date, and
for one item the **Open**, **Quick Look**, and **Reveal in Finder** buttons.

Space or ⌘Y opens the system Quick Look panel for the selection. Arrow keys move the selection
while it is open, and the panel follows. Escape or Space closes it.

### Search

Type in the header search field, or start typing over the listing. The scope bar offers
**This Mac** and the active pane's current folder. Results replace the panes in two sections.

**Names · Spotlight** comes first. Spotlight matches file and folder names, ignoring case and
accents. Each row shows the name, location, date modified, and size. Prefix matches come first,
then recently used or modified items. This section collects at most 200 Spotlight results and does
not update while you look at them.

**Lookout · by content** follows. [Lookout](LOOKOUT.md) finds photos, screenshots, PDFs, and
documents in the folders you chose by what they show or say. Each row has a thumbnail, the
location, an excerpt with the matched words highlighted, a kind chip (with the page for a PDF), and
a chip that says whether meaning, exact words, or both matched. A folder whose files keep matching
shows as one row with a stack of thumbnails. Keyword hits appear first, and the meaning results
replace them a moment later. Weaker matches fold under **Weaker matches (N)**. When nothing clearly
fits, the section says so instead of listing guesses. Selecting a Lookout row adds a
**Why it matched** card to the preview column. Lookout searches the same scope as the names.

The scope bar ends with Lookout's status chip, such as **Lookout ready** or
**Reading files · 1,204 files left**. Before setup it reads **Lookout off · Set up** and opens
Lookout's onboarding over the Files tab, and the Lookout section shows a **Set up Lookout** card.
While the model downloads, the section shows a download card with a progress bar, and the names
already work. After setup, the chip opens **Settings → Lookout**. When Lookout has been set up and
turned off, the section is hidden. See [Lookout](GUIDE.md#lookout) for setup and settings.

To search with a picture, drop one on the search field, paste one with ⌘V, or use **Find Similar**
on a result or on a file while browsing: the button in the preview column, the context menu, ⇧⌘L,
or dragging a result onto the field. A PDF or document Lookout has read can be dropped on the field
too, and searches with what Lookout stored for it. While something is dragged over the Hub, the
field widens into a drop well that says "Drop to search with this picture", "Drop to find files
like this one" for a document Lookout has read, "Lookout hasn't read this file yet" for one it
hasn't, or "Lookout searches with pictures only" for anything else. A dragged file is never typed
into the field as its path.
Only the field takes the drop. Every other drop target behaves as before. The picture shows as a
chip in the field. The results start with a bar that shows the picture and how it was read. There's
no names section. Lookout's matches come in two groups, **Looks like it** and **About what it
shows**, each with its own **Weaker matches** fold. A document gets **Says something similar** and
**Pictures of it** instead. Words typed after the chip search together with the picture, and a
**Picture–Words** slider in the results bar sets how much they count. ⌫ in the empty field or ✕ on the
chip removes the picture and brings back the earlier words. See
[Searching with a picture](GUIDE.md#search-with-a-picture).

Down moves from the search field into the results, through the names, then Lookout's hits, then
the weaker hits while their fold is open. Right and Left open and close the fold. Return opens the
selected result, or the first one when nothing is selected. Space opens Quick Look. A folder
result opens in the active pane and ends the search. A file opens in its default app. You can drag
results out of both sections, and folder results accept drops.

### Context menu and keyboard

Right-click an item for **Open**, **Quick Look**, **Reveal in Finder**, **Copy Path**,
**Add to Sidebar** (folders only), **Rename**, **New Folder**, and **Move to Trash**. A single file,
in search results or in the browser, also offers **Find Similar** while Lookout can search.
Right-click empty space for **New Folder**, **Add to Sidebar**, **Reveal in Finder**, and **Copy
Path** for the current folder. When the folders are already in the sidebar, the menu offers
**Remove from Sidebar** instead. Right-click a Favorites row for **Open in New Tab**, **Reveal in
Finder**, **Copy Path**, and **Remove from Sidebar**. **Copy Path** copies plain text, one
path per line. **Reveal in Finder** opens Finder with the item selected.

| Key | Action |
| --- | --- |
| Return, ⌘↓, double-click | Open. A folder opens in the pane. |
| ⌘↑ | Enclosing folder |
| ⌘[, ⌘] | Back, forward |
| Space, ⌘Y | Quick Look |
| ⌥⌘R | Reveal in Finder |
| ⌥⌘C | Copy Path |
| ⌃⌘T | Add the selected folders to the sidebar |
| ⌘Z | Undo removing a sidebar row, while its toast shows |
| ⇧⌘N | New Folder |
| ⌘⌫ | Move to Trash |
| ⌘A | Select all in the active pane |
| ⌘T, ⌘W | New browser tab, close browser tab |
| ⌥⌘S | Split View |
| Tab, Shift-Tab | Switch the active pane |
| Arrow keys | Move the selection. Shift extends it. |
| ⌘V with a picture copied | Search with the picture (search results and listing alike) |
| ⇧⌘L | Find Similar on the selected search result or file |
| ⌫ in the empty search field | Remove the picture searched with and bring back the earlier words |

In Columns, Left opens the parent folder and Right opens the selected folder. Command-click
toggles an item and Shift-click extends the selection.

New Folder creates **untitled folder**, or a numbered name when that exists, and starts renaming
it. Rename edits the name in place, with the file extension left unselected. Return or clicking
away saves, and Escape cancels. Empty names, names with `/` or `:`, and names already in use show
an alert. Move to Trash uses the system Trash, so Finder's **Put Back** works. It asks for no
confirmation and the Files tab has no Undo.

The Files tab has no Copy, Paste, or Duplicate commands for files. To copy, drag with Option.

### Drag and drop

Drag items within the Hub, out to Finder or another app, or in from another app. Folders, empty
pane space, sidebar rows, drives, browser tabs, and breadcrumb segments accept drops. Recents does
not. On a Favorites row, the middle takes the drop and the top and bottom edges add the dragged
folders to the sidebar instead (see [Adding folders to the sidebar](#adding-folders-to-the-sidebar)). Dropping items into the folder they are already in does nothing.

DOKK follows Finder's rule. A drop on the same volume moves the items, and a drop on another volume
copies them. Hold Option to copy on the same volume. When another app offers only a copy, DOKK
copies.

Dropping a picture, or a document Lookout has read, on the header's search field searches with it,
and dragging a search result onto the field runs Find Similar on it (see [Search](#search)).
Moving such a file between panes opens the field's drop well too; moving anything else doesn't. The
field takes no other file, and never inserts a file's path as text. Plain text still drops in.

Hold a drag over a folder, a sidebar place, a browser tab, or a breadcrumb segment to spring-load
it. The folder opens, or the tab is selected, after the system spring-loading delay. A breadcrumb
segment opens that folder in its own pane, so you can climb the path and keep dragging, as with
Finder's path bar.

Dragging out hands other apps ordinary file URLs. If Finder or another app moves the files, that
app does the move.

### Copy queue

Each drop becomes one job. Jobs run one at a time and keep running after the Hub closes. The status
bar shows the job, its progress and percentage, the source and destination folders, and a count
of waiting jobs. Finished items flash briefly in the destination pane, and a **Copied** or
**Moved** message shows for about two seconds.

- **Pause** stops the copy at the next point it can and **Resume** continues it.
- **Cancel** stops the running job and deletes the partly copied item. Items already finished stay
  at the destination. Cancelling a waiting job removes it.
- A failure stops the job and shows the error in the status bar for about two seconds.

The Files tab never replaces a file. A name already in use gets **copy**: `Report.pdf` becomes
`Report copy.pdf`, then `Report copy 2.pdf`. This applies to moves too. A move between volumes
copies each item, then deletes the original for good. The original does not go to the Trash.

A move on the same volume finishes at once and shows no byte progress. While the Hub is closed,
the progress ring on the DOKK tile shows the progress of all queued jobs.

### What the Files tab remembers

DOKK saves the browser tabs, each pane's folder and sort, split view, the active pane, the view,
the selected browser tab, and the preview column. It does not save history, selection, or search.
The first time, the Files tab opens with a split tab showing Documents and Downloads and a second
tab showing Downloads in Icons. A saved folder that no longer exists falls back to your home
folder.

The Favorites list (its order, removed places, and added folders) is saved separately and shared
by the Hub on every display.

## Open in Hub

**Open in Hub** shows a folder in the Files tab's active pane. A closed Hub opens on the display
under the pointer. The command replaces Open in Finder and Show in Finder in these places:

- The context menu and VoiceOver actions of a pinned folder and of Downloads.
- Folders inside an open folder stack. Files in a stack keep **Show in Finder**.
- A drive's hover card, context menu, and VoiceOver actions.

DOKK does not replace Finder system-wide. Double-clicking a folder elsewhere still opens Finder.
In the Hub, **Reveal in Finder** opens the item in Finder. A folder stack that cannot read its
folder still offers **Open in Finder**, because Finder can often open folders DOKK cannot.

## Accessibility and motion

- The switcher, header buttons, cards, rows, and drives have VoiceOver labels and actions. Window
  cards report Minimized or Hidden as their value. File rows offer Open and Quick Look actions.
  Drive rows offer Eject. Browser tabs offer Close Tab. Favorites rows offer Remove from Sidebar,
  Move Up, and Move Down, and announce their new position after a move.
- Reduce Motion: the Hub fades in and out without scaling or moving. The tab switch fades without
  sliding, and the selection pill moves without animation. Hover lifts, entrance staggers, and the
  tile's halo rotation stop. The search field's drop well doesn't pulse, and the picture chip and
  the results fade in instead of springing. In the sidebar, a folder added from the menu appears
  without flying in, the arrival glow fades without its light sweep, removing a row skips the
  poof, and slots open without the spring.
- The picture chip has a VoiceOver label with the picture's name and a Remove action. The results
  bar, Find Similar, and the closeness meter have labels, and Find Similar is a row action.
- Reduce Transparency: the Hub draws an opaque background instead of Liquid Glass, with the tint on
  or off.
- Increase Contrast: the glass tint is stronger. With **Tint the glass** off, the glass stays clear.
- An open Hub follows changes to Reduce Motion, Reduce Transparency, and
  Increase Contrast without reopening.

## Known limitations

- Name search finds only items in the Spotlight index. Folders excluded from Spotlight, unindexed
  volumes, and some network shares return nothing, and the tab does not say why.
- Lookout searches only the folders chosen for it, and only documents, PDFs, images, and
  screenshots. Audio, video, code, and combining a picture with words are Planned. Searching with a
  picture has not been exercised by hand. Its onboarding, macOS's
  folder prompts, and the model download have not been exercised by hand. See
  [Lookout](LOOKOUT.md#known-limitations).
- The Windows tab sees only the current Space, apart from minimized windows and hidden apps.
- macOS asks for permission the first time the Files tab reads Desktop, Documents, or Downloads.
- The Hub has no global keyboard shortcut. Open it from the tile or Focus Dock.
- A folder stack's access-denied view still offers Open in Finder.
- The Files tab has no Copy, Paste, Duplicate, or Undo commands yet. Drag with Option held to copy.
- Cancelling a move between volumes leaves the items that already moved at the destination, as in
  Finder. Only the item in progress is removed.
- Quitting DOKK during a copy or move cancels it and removes the partly copied item. If the volume
  stops responding, DOKK waits up to three seconds and then quits, leaving that partial item behind.
