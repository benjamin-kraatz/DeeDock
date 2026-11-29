# DeeDock acceptance record

For the current validation results, remaining gaps, and reconciliation of open feature tickets,
see [Acceptance gaps](ACCEPTANCE-GAPS.md). The sections below preserve the evidence from each
implementation slice. Statements such as "tests were not run" describe that slice's original
validation, unless a later dated result supersedes them.

## DEE-161 Drop to Place

Implemented on `benn/drag-drop-window-position` to the approved mockup `docs/mockups/drop-to-place.html` (distance zones). Dragging an app icon 180 pt or more from its dock (`DockDragGeometry.placeDistance = 180`) arms Drop to Place: a glass ghost of the window follows the pointer with its top-left corner there, and release opens the app (or moves a running app's front window) to that frame through Accessibility. The 64–180 pt band keeps today's Unpin, and a drag-out unpin now offers a 5-second Undo toast. Window memory, edge tiling, and Shift-to-draw follow the mockup. Behavior is in the [user guide](GUIDE.md#arrange-pins-with-drag-and-drop); the code is in `DeeDock/Dock/DropToPlace/`. One analytics event, `dock_app_placed`, and one counter, `pin_unpin_undone`, were added.

Validation on 2026-11-20: `xcodebuild -project DeeDock.xcodeproj -scheme DeeDock -configuration Debug -derivedDataPath <scratch> build` and `build-for-testing` succeeded with no warnings in the new or changed files. New tests in `DeeDockTests/DropPlacementGeometryTests.swift` cover the zone decision, free placement with shrink and shift, the base size order, the 44 pt magnet and clamping, the 8 pt tiling bands, Shift draw, a second display with negative origins, and trimming a reserving dock from the usable frame. The tests were not run. The app was not launched, and previews were not rendered.

### Known limitations

- Spaces and full-screen apps are untested. The overlay joins all Spaces; a window placed while another Space or a full-screen app is in front may land on a different Space, and macOS may refuse to move a full-screen window.
- Apps that ignore or constrain Accessibility moves (fixed-size windows, some Electron and Java apps, apps that reposition their window after launch) keep the frame they accept. DOKK reads the frame back but does not retry.
- Apps that open several windows at launch: DOKK moves the first focused or main window it finds, which may be a splash screen, a document picker, or a restored window other than the intended one.
- An app with no window that ignores the reopen event times out after about 10 seconds; the pad fades and the app stays open.
- On a display whose dock sits on its left edge, left-half tiling is out of reach within 180 pt of the dock, because the 8 pt band there lies inside the Place distance. Farther along that edge it works. The same applies to right-half tiling with a right-edge dock.
- The window may appear briefly at its default position before it moves, as the mockup's "flashes at default spot" option shows.

### Required hands-on acceptance

None of these scenarios has been exercised.

- [ ] Pinned closed app: 64–180 pt shows **Unpin** and unpins; 180 pt or more shows the ghost springing out of icon size and opens the app with its first window's top-left corner at the drop point. The dock tile bounces as usual.
- [ ] Running app: the ghost reads **Move Here**, the current window shows as a faint dashed **Now here**, and release moves the front window and brings the app forward.
- [ ] Running app that is not pinned: 64–180 pt shows **Farther to Move** and flies back on release; 180 pt or more moves its window.
- [ ] Running app with no windows: release reopens a window and places it.
- [ ] Returning under 180 pt disarms the ghost live; Escape cancels from either band.
- [ ] Folders still unpin at any distance past 64 pt; drives still eject past 64 pt; utility tiles and file drags behave as before.
- [ ] Window memory: quit an app, drag it out, see **Last here · <date>**; dropping near its top-left snaps to **Back Where It Was** and the outline brightens.
- [ ] Left, right, and top edge tiling, and Shift draw (anchor fixed where Shift went down).
- [ ] Free ghost follows the pointer without lag; the native drag image shrinks to a small icon at the ghost's top-left.
- [ ] Landing pad breathes while launching and hands off with a slight grow and fade; a 10-second timeout fades it quietly.
- [ ] Accessibility off: the ghost reads **Open Normally** with the Settings hint; release opens or activates without moving anything and without a permission prompt.
- [ ] Unpin Undo toast above bottom, left, right, and top docks; Undo restores the pin at its old index and survives a relaunch; the toast never takes focus.
- [ ] Two displays, including one left of and below the primary (negative origins); a reserving dock and an auto-hiding dock.
- [ ] Reduce Motion (fades, no breathing) and Reduce Transparency (opaque ghost and toast); light and dark appearance.
- [ ] English and German copy.
- [ ] Debug analytics log: `dock_app_placed` with each `outcome` and `kind`, and `pin_unpin_undone` in `usage_summary`.

## DEE-155 notification feed triage

Implemented on `codex/dee-155-notification-feed-triage` to the approved mockup `docs/mockups/notification-feed-triage.html`. The feed groups notifications into per-app stacks that unfold inline, rows and stacks clear with a two-finger trackpad swipe or a mouse drag, opening an app from anywhere removes its entries, and an opt-in **Clear when closed** setting empties what was seen on close. Five count-only analytics events were added. The design is in [Notification feed](NOTIFICATION-FEED.md#triage-dee-155) and the behaviour in the [user guide](GUIDE.md#notification-feed).

Validation on 2026-11-03: `xcodebuild -project DeeDock.xcodeproj -scheme DeeDock -configuration Debug -destination 'platform=macOS' -derivedDataPath /private/tmp/claude-501/dee155-DerivedData CODE_SIGNING_ALLOWED=NO build` and `build-for-testing` succeeded. New tests in `DeeDockTests/NotificationFeedTriageTests.swift` cover grouping order, folding and selection repair, exact-match auto-clear and system alerts, the unread count after removals, Clear when closed keeping arrivals while closed, the setting's default and decoding, swipe intent, rubber band and release outcomes, and the analytics records and tokens. The tests were not run. The app was not launched, and previews were not rendered.

### Required hands-on acceptance

None of these scenarios has been exercised.

- [ ] With entries from Messages ×2, Mail ×3, Calendar, Slack, and a system alert, the feed shows a Messages stack and a Mail stack with counts 2 and 3, plain rows for Calendar, Slack, and System, and stacks positioned by their newest entry.
- [ ] A folded stack draws at most three cards, each 4 pt lower and 8 pt narrower per side, with no text showing through the front card in light, dark, and Reduce Transparency.
- [ ] Clicking a stack unfolds it in place under the header (sender, count, Show Less, ✕); rows slide out from under the front card. Show Less slides them back.
- [ ] A new notification for an existing stack slides in at the front and the previous front moves behind it.
- [ ] The stack's ✕, the header's ✕, and **Clear N Notifications** fold the stack, then the card fades. The German menu reads "N Mitteilungen löschen".
- [ ] Two-finger swipe left on a row: a short swipe snaps open at the **Clear** button, a long swipe (past 40 %) or a quick flick clears, a swipe right rubber-bands. Clicking the red button clears; clicking elsewhere closes it.
- [ ] Mouse drag left on a row behaves the same, and the release does not open the app.
- [ ] Swiping a folded stack reads **Clear All** and clears the whole stack.
- [ ] Scrolling the list vertically with the trackpad, including slightly diagonal scrolls and momentum, never moves a row sideways. A mouse wheel scrolls normally.
- [ ] A horizontal swipe ends with no list scrolling from its momentum.
- [ ] Clicking a row whose app resolves: the row (or its stack) drops toward the dock, the app's tile bounces as before, the popover closes, and the app comes forward. Repeat with the dock on the left, right, and top edges.
- [ ] With the feed open, Command-Tab to an app that has entries: its entries drop and the others spring up.
- [ ] With the feed closed, click the app's dock tile, use Spotlight, and Command-Tab: the badge drops by the unread entries removed, and reopening shows them gone.
- [ ] Two installed apps that share a name, and a notification from an app that is not installed: activating any app never removes those entries. System alerts stay.
- [ ] **Clear when closed** is off by default. On: close the feed, receive a notification, reopen. Only the new entry remains, with its unread dot.
- [ ] Turning **Clear when closed** on or off in Settings sends `setting_changed` with `key = notificationFeedClearsOnClose`.
- [ ] Keyboard: ↑↓ treat a folded stack as one item, → and Return unfold, ← folds and moves the selection to the front card, Delete clears a selected stack, Command-C on a stack copies its newest entry, Escape closes an open swipe before the feed.
- [ ] VoiceOver: a folded stack reads "Mail, 3 notifications" with the newest banner as its value and offers Open App, Expand, Copy Text, and Clear. Rows in an unfolded stack offer Show Less. Peeking cards are not read.
- [ ] Reduce Motion: nothing slides; arrivals, removals, unfold, and fold cross-fade in 150 ms; the swipe still follows the fingers; the bell does not swing.
- [ ] English and German copy, including "Show Less" / "Weniger", "Clear" / "Löschen", "Clear All" / "Alle löschen", and the **Clear when closed** subtitle.
- [ ] Analytics in the debug log: `notification_feed_row_opened`, `notification_feed_row_removed` with each `method`, `notification_feed_group_cleared`, `notification_feed_cleared_all` with each `source`, and `notification_feed_auto_cleared` carry counts and tokens only, and nothing is sent when a notification arrives.
- [ ] The scroll-wheel monitor is gone after the feed closes: trackpad scrolling elsewhere in DOKK, such as the Hub, is unaffected.

## Running in Background

Implemented on `benn/background-app-dock-status`. On macOS 27, an app whose main process quits while its helpers keep running keeps its tile with a muted indicator, a **Running in Background** line in the hover label, a VoiceOver status and action, and **Stop Running in Background** in place of Quit. The state comes from private Launch Services calls and is off, silently, wherever they cannot be read. The design and safety rules are in [Running in Background](BACKGROUND-APPS.md), and behavior is in the [user guide](GUIDE.md#use-the-dock).

Validation on 2026-10-23: `xcodebuild build-for-testing` for the `DeeDock` scheme succeeds. New tests in `DeeDockTests/BackgroundApplicationTests.swift`, `DeeDockTests/BackgroundApplicationMonitorTests.swift`, `DeeDockTests/LaunchServicesBackgroundReaderTests.swift`, and `DeeDockTests/ApplicationMenuTests.swift` cover the catalog's running-wins rule, tile position across running, background, and running again, removal when the background state ends, the pinned flag, section and secondary-display filtering, the Stop menu projection and its silent routing, process identity, the kernel refusing a stale identity, the SIGKILL pass, a reopen cancelling it, a process listed by only one read, a failed read during Stop turning the feature off, and every kind of malformed Launch Services reply turning the reader off. The tests were not run. The app was not launched, and previews were not rendered. The Launch Services reader and the stop sequence were verified earlier with a standalone harness on macOS 27.0.1, not inside DOKK.

### Required hands-on acceptance

None of these scenarios has been exercised.

- [ ] Quit Cursor, or another Electron app that leaves helpers running. Its unpinned tile stays in the same place with a muted indicator and does not disappear and come back.
- [ ] The hover label shows **Running in Background** under the name with every tooltip preset, with App icons and with Line icons.
- [ ] VoiceOver reads "Running in background" as the status and offers **Stop Running in Background**. Hide, Show, Bring All to Front, and Quit are not offered.
- [ ] The context menu shows **Stop Running in Background** after a separator where Quit would be, and never for a running or closed app.
- [ ] Stop ends the helpers. An unpinned tile then leaves the dock, and a pinned tile stays without an indicator.
- [ ] A helper that ignores SIGTERM is force-quit about 3 seconds after Stop.
- [ ] Clicking a background tile opens the app again, with the launch animation, and the indicator becomes the normal one in place.
- [ ] Reopening the app before the 3-second pass ends keeps its helpers alive, also when the app quits again before the 3 seconds are over.
- [ ] Pinned and unpinned background apps, including one pinned under an older bundle location.
- [ ] Inside an island, the muted indicator uses a faint island tint without the glow.
- [ ] Every indicator style: Dot, Bar, Square, Target Lock, Orbit, Stardust (static while in background), Power Badge, and Hidden (nothing shown).
- [ ] Light and dark appearance, and Increase Contrast.
- [ ] The running and background indicators crossfade, and switch at once with Reduce Motion.
- [ ] A secondary display in satellite mode drops an unpinned background tile, as it drops a running app without windows there.
- [ ] Relaunching DOKK while an app is running in background shows its muted tile once the first read completes.
- [ ] Sleep and wake with an app running in background.
- [ ] On a Mac that is not on macOS 27, quitting such an app removes its tile as before, and nothing about the feature is shown.

## DEE-125 Lookout

Implemented on `feature/dee-125`. Lookout adds search by content to the Hub's Files search: the
names from Spotlight first, then a **Lookout · by content** section with photos, screenshots, PDF
pages, documents, and folders that match what was typed. Two XPC services embedded in DOKK.app do
the work. `LookoutIndexService` indexes the chosen folders into SQLite, and `LookoutQueryService`
embeds queries with EmbeddingGemma 2 on llama.cpp. Onboarding is five steps over the Hub, and
**Settings → Lookout** manages folders, power, and the index. The approved reference is
`docs/mockups/lookout.html`. The design is in [Lookout](LOOKOUT.md), and behavior is in the
[user guide](GUIDE.md#lookout) and [DOKK Hub](HUB.md#search).

Validation on 2026-10-12: the build succeeds, and the 158 Lookout tests in 25 suites in
`DeeDockTests/Lookout/` pass. They cover the crawl rules, the index store, the ranking, folder
grouping, scope, the settings, the engine, the power policy, the search phases, the onboarding
draft and coordinator, folder choice, the model downloader, data removal, and the analytics
payloads. Nothing was seen on screen. Previews were not
rendered, and the app was not exercised by hand. Passing tests do not establish native acceptance.

### Required hands-on acceptance

None of these scenarios has been exercised.

- [ ] Onboarding opens from the status chip, from the **Set up Lookout** card, and from the
  **Search by content** switch in Settings with the Hub closed. Check that it holds an anchored Hub
  open through the folder picker and macOS's prompt, and that sleep, a display change, and ⌘W end it.
- [x] Welcome: the three examples, the privacy line, **Not now**, and **Continue**.
- [x] Choose folders: Desktop, Documents, and Downloads checked, Pictures unchecked, estimates for
  Pictures and added folders, and **Estimate after access** for the protected ones. No macOS prompt
  may appear before the access step. **Add folder…** with a plain folder, a folder inside a chosen
  one, a folder around chosen ones, `/`, the home folder, a folder in `~/Library`, a hidden folder,
  `/Library`, and a link to a folder in `~/Library`. iCloud Drive, a folder in
  `~/Library/CloudStorage`, and `~/Dropbox` must be accepted, and `~/Library/CloudStorage` itself
  refused.
- [x] Access, folder allowed: **Allow…** shows macOS's prompt in context, the row turns to
  **Allowed**, and the Hub takes keyboard focus back.
- [x] Access, folder not allowed: the row shows **Not allowed · Skipped** and **Open Settings**.
  **Continue** stays off until every folder has an answer and one is allowed.
- [x] Access, Open Settings and return: the link opens Privacy & Security › Files and Folders.
  Allow DOKK there, come back, and check that the row turns to **Allowed** without a new prompt.
- [x] Access, already allowed: with every chosen folder allowed, **Continue** on the folders step
  goes straight to the download.
- [x] Access, a folder that needs no prompt, such as Pictures or a project folder: it is marked
  **Allowed** without a prompt.
- [x] Download, fresh: both files download, show **Checking…** and **Ready**, and land in
  `~/Library/Application Support/DDock/Lookout/Models/` (`Lookout-dev/Models/` for a Debug build,
  which downloads its own copy). Note the time and the free space before
  and after.
- [ ] Download, interrupted and resumed: turn Wi-Fi off mid-file, check the error, turn it on, and
  click **Try Again**. The file continues from its partial bytes.
- [ ] Download, relaunch mid-download: quit DOKK during the download, relaunch, walk onboarding to
  the download step, and check that it resumes from `Partial/`.
- [ ] Download, checksum failure, if it can be simulated by changing a partial file: the error
  appears, the partial file is deleted, and **Try Again** downloads it fresh.
- [ ] Download, low disk space: with less than about 1 GB free, the error names the space needed
  and the space free.
- [x] Download in the background: close the card during the download and check the download card
  and the chip's percentage in the Files search.
- [x] First pass: the ring moves, the feed shows file names, recently used files come first, and
  **Start searching** and **Finish in the background** both end onboarding while reading goes on.
  Check the first search after the first pass has no 5-second encoder start.
- [ ] Status chip in every state it can reach: **Lookout off · Set up**, **Downloading model**,
  **Getting ready**, **Reading files**, **Lookout ready**, **Paused** for Low Power Mode, warmth,
  and battery, **Lookout stopped**, and **Lookout off**.
- [ ] Search for a photo by description, such as "the dog on the beach".
- [ ] Search for text inside a screenshot, such as an error message.
- [ ] Search for a PDF page: the result names the page, and **Why it matched** names it too.
- [ ] Search for a passage inside a long document, including one past the first 40 chunks after the
  first pass finished.
- [ ] Search for a code or a long number: the lookup weighting applies and the why card says so.
- [ ] A folder result: a folder with three or more matching files shows its thumbnail stack and
  opens in the pane.
- [ ] Weaker matches: the fold is closed by default, opens and closes by click and by Right and
  Left, and the selection moves out of it when it closes.
- [ ] The honest empty state for a query nothing fits, and the notes while reading or paused.
- [ ] Scope: **This Mac** against the current folder, and a folder search never listing that
  folder as a result.
- [ ] Keyboard in search: Down from the field, Up and Down across both sections, Return on a file,
  a folder, and with nothing selected.
- [ ] Keyboard in onboarding: Return continues, Escape closes, Tab and Space reach the controls,
  and ⌘1 to ⌘3 and ⌘F do nothing while the card shows.
- [ ] Quick Look with Space on a Lookout file, a PDF page hit, and a folder hit.
- [ ] Drag a Lookout result out to Finder and to another app, and drop files on a folder result.
- [x] Reduce Motion: the card, the step slides, the ring, the feed, the result arrivals, and the
  status dot.
- [x] Reduce Transparency: the onboarding card and the result cards draw opaque.
- [ ] Light and dark appearance for the card, every step, the results, the chips, and Settings.
- [ ] German copy in every step, the chip, the results, the why card, the errors, and Settings.
  Check that no text is cut off.
- [ ] VoiceOver: the chip, the card's steps and buttons, the folder rows, the result rows, the
  weaker-matches fold, and the Settings rows.
- [ ] Sleep and wake during the first pass and during the download.
- [ ] Unplug a drive with a chosen folder: Settings shows **Not connected · results return when
  it's back**, its files don't appear in results, and they return without being read again when the
  drive is connected. Lookout then catches up on changes.
- [ ] Power policy: Low Power Mode, a serious thermal state if one can be reached, and battery with
  **Read files on battery too** off. Check that a new screenshot indexes at once in each.
- [x] New files: save a screenshot and check it is searchable within seconds.
- [x] **Read everything again**: names stay searchable while every file is read again.
- [x] **Delete index and model**: the confirmation, then `index.sqlite*`, `Models/`, and
  `Partial/` are gone, `Logs/` and the person's files remain, and Lookout is not set up. Also
  delete during the first pass: the row shows **Deleting…** until the service answers, and the
  files go only then.
- [x] Turn **Search by content** off and on: the Lookout section hides and returns, the index is
  kept, and reading resumes.
- [ ] Memory and lifetime: the index service exits about 60 s after its work ends, the query
  service 120 s after its last query, and the vectors are released 2 minutes after the Hub closes.

### Searching with a picture

Implemented on `feature/dee-125` from `docs/mockups/lookout-image-search.html`: dropping or pasting
a picture into the Files search field, Find Similar on results, the picture chip, and the two
result groups. See [Searching with a picture](LOOKOUT.md#searching-with-a-picture).

Validation on 2026-10-12: `LookoutBench` in Release passed the picture gates on an M4: warm picture
query p95 568 ms at 280 tokens and 240 ms at 140 (limit 600 ms), cold picture search 0.77 s (limit
2.5 s; 1.21 s once with the encoder's first shader compile), and 906 MB peak for the query service
with the encoder (limit 1 GB). Earlier runs measured the 280-token p95 at 553–644 ms, so it sits
near its limit. The DeeDock scheme builds, and the 231 Lookout tests in 32 suites pass, including
new suites for the vector-only ranking, Find Similar's vector, the picture search's phases, the
chip, the drop rules, and the analytics. Nothing was seen on screen, previews were not rendered,
and no drag, paste, or XPC call was made by hand.

None of these scenarios has been exercised.

- [ ] Drag a photo from Finder over the Hub: the field widens into the well, it pulses until the
  pointer is over it, then glows. Drop it: the chip appears, the bar shows **Waking Lookout's
  picture reader…** on the first picture, then **Reading your picture…**, then the two groups.
- [ ] Drag a ZIP file and a folder over the Hub: the orange **Lookout searches with pictures only**
  shows, and nothing drops on the field.
- [ ] Drops elsewhere don't change: files onto a pane, a folder row, a sidebar place, a browser tab,
  and the Apps tab's file drop. Moving a non-picture between panes shows no well.
- [ ] Drag a picture out of Safari or Photos. Note what Photos offers; a file promise alone isn't
  read.
- [ ] The picture reader is warm by the drop: drag in, wait a second over the Hub, drop, and check
  the bar goes straight to reading. Check Activity Monitor for the query service at about 900 MB
  after a picture and about 215 MB in a session with words only, and that it exits 120 s after the
  last search.
- [ ] Paste a screenshot copied with ⌃⇧⌘4 with ⌘V in the field and in the listing, then a picture
  file copied in Finder, then text: only the text pastes as text.
- [ ] Find Similar from the preview button, the context menu, ⇧⌘L, and by dragging a result onto
  the field, on a picture, a screenshot, a PDF page hit (the bar names the page), a document, and a
  name result outside the chosen folders (a picture is read, a document's button is disabled with
  **Lookout hasn't read this file yet**). Folders have no button, and a ZIP shows **Lookout doesn't
  read this kind of file**.
- [ ] Chaining: Find Similar on a result of a picture search, then ⌫ goes back to the first words.
- [ ] Chip: ⌫ in the empty field and ✕ bring back the earlier words; **Back to “…”** does the
  same; the clear button and Escape clear everything; typing starts a search by words.
- [ ] Results: the group order for a picture and for a document, each group's own weaker fold with
  Right and Left, "Nothing stands out here." for an empty group, the honest message, and the file
  searched with missing from its results. Scope **This Mac** against the current folder.
- [ ] Preview: the shorter well, **Why it matched** with Yours ≈ Match, the sentence for each case,
  and the closeness meter; Open, Quick Look, and Reveal stay visible under them; the picture
  searched with shows while it's being read and when nothing stood out.
- [ ] States: not set up (the **Search with a picture** card), downloading (the Pictures model
  message), reading files, and paused ("It still reads your picture…").
- [ ] Reduce Motion: no well pulse, and the chip, the bar, and the rows fade. Reduce Transparency,
  light and dark, German copy without cut-off text, and VoiceOver on the chip, the well, Find
  Similar, and the meter.
- [ ] Analytics in the debug log: `lookout_image_search` with each source and `cold`, and
  `query: image` on `lookout_result_opened`, never a name or a path.

### Find Similar everywhere, more document types, and progress data

Implemented on `feature/dee-125`: Find Similar in the Files browser, dropping documents the index
holds on the search field, the field no longer inserting a dragged file's path, Find Similar in the
Apps tab's file actions after a drop on the DOKK tile, the document types `rst`, `adoc`, `asciidoc`,
`org`, `tex`, `latex`, `textile`, `xhtml`, `mdx`, `srt`, `vtt`, `webarchive`, and `rtfd` with SVG
ignored, and `LookoutEngine.progress`. See [Lookout](LOOKOUT.md#ways-in),
[What gets read](LOOKOUT.md#what-gets-read), and [Progress](LOOKOUT.md#progress).

Validation on 2026-10-12: the DeeDock scheme builds with the services, and the 262 Lookout tests in
35 suites pass, including new suites for the document types (rules, the `.rtfd` crawl and gate,
subtitles, LaTeX, web archives, and an existing index's next sync), Find Similar's new ways in (the
browser, the Apps tab's file actions, and the Hub's field editor refusing file drags), and the
progress model (the pace, the phases, passes, the first walk's growing total, the problem counts in
SQL, and the engine's throttle). Nothing was seen on screen, previews were not rendered, and the app
was not exercised by hand.

The progress card from the separate UI pass is wired to this model: `LookoutProgressTracker`
produces the card's `LookoutProgressDisplay`, and the Files tab's chip fills to its fraction. With
it, the DeeDock scheme builds in Debug, and the 270 Lookout tests in 36 suites pass, the 8 progress
formatting tests included. The card, the Settings pane, and the chip were rendered offscreen from
states the real tracker produced over a simulated first pass, and from the nine samples, in light
and dark, English and German, with a temporary harness that isn't committed. The app was not run.

None of these scenarios has been exercised.

- [ ] Drag a file from the Files tab and from Finder onto the search field while it's being edited
  and while it isn't: no path appears in the field. Drag plain text from TextEdit: it still drops in
  as text. Rename a file in the Files tab and drag a file onto the rename field: no path appears.
- [ ] Drop on the field a picture in the index (the bar says **From your index · instant**), a
  picture outside it (it's read), a PDF and a Markdown file in the index (**Drop to find files like
  this one**, then the document groups), a PDF outside the chosen folders (**Lookout hasn't read
  this file yet**, refused), and a ZIP (**Lookout searches with pictures only**, refused).
- [ ] Move an indexed PDF between panes: the well opens and the move still works. Move an
  unindexed text file: no well. Check the query service's memory doesn't grow for document drags.
- [ ] Browser Find Similar: select a photo, a screenshot, a PDF, and a document in the list, icons,
  and columns views, and use the button, the context menu, and ⇧⌘L. The Files tab switches to the
  picture search with the chip, the bar, and the groups, with no **Back to**. A document outside the
  index shows the disabled button with its reason; a folder has none; before setup there's none.
- [ ] The browsing preview column with Find Similar: Open, Quick Look, and Reveal stay visible under
  a long, three-line name; the well shrinks first.
- [ ] Drop one photo on the DOKK tile: **Find Similar** is first in the file actions, with the
  glyph, and choosing it opens the Files tab's picture search. Drop two files, a ZIP, and an
  unindexed PDF: no Find Similar. Drop with Lookout off: none.
- [ ] Put a `.rst`, `.adoc`, `.org`, `.tex`, `.textile`, `.xhtml`, `.mdx`, `.srt`, `.vtt`,
  `.webarchive` (saved from Safari), and `.rtfd` (saved from TextEdit with a picture) in a chosen
  folder. Each becomes searchable by its words, the subtitles without timings, the LaTeX without
  commands. Edit the `.rtfd` in TextEdit and check it's read again.
- [ ] On an index made before this change: the next sync picks up the new types without reading
  anything else again, and an SVG that failed before leaves the index and its problem count.
- [ ] Settings' progress card during a real first pass: **Looking through your folders…** with a
  count that grows, then **Reading files** with a final total, a pace after about 10 s, and a time
  left that settles. Low Power Mode shows **Paused · Low Power Mode**, and resuming keeps the pace.
  **Pause** and **Resume** stop and continue reading. Unplugging a chosen drive shows **Waiting for
  “…”** with its name. Quitting and relaunching partway keeps the first pass counting from the
  start, and **finished at …** survives a relaunch. Skipped and unreadable files list their reasons
  in English and German.
- [ ] The Files tab's status chip fills to the same percentage as the Settings ring while reading,
  shows no wash while counting or paused, and its tooltip adds the percentage.
- [ ] The **Memory while searching** row wraps cleanly in English and German.
- [ ] Analytics in the debug log: `lookout_image_search` with `source` `browser`, `hub_tile`, and
  `drop` for a dropped document, and `cold: false` for every stored vector.

### Searching with a picture and words (DEE-126)

Implemented on `feature/dee-126`: words typed after the picture's chip search together with it, with a
**Picture–Words** slider in the results bar. See [With words](LOOKOUT.md#with-words).

Validation on 2026-10-28: `LookoutBench combine` on 67 labeled wallpaper cases put the answer first in
58% of cases at the default weight (0.4), against 0% for the picture alone and 13% for the words alone,
and 72% once words in file names count. The `LookoutSimilarSearchTests`, `LookoutPictureSearchTests`,
`LookoutPictureSessionTests`, and `LookoutPicturePresentationTests` suites pass, also 5 times in parallel
under load. DOKK.app was built but not launched.

- [ ] Drop a photo, then type "at night" or "in black": the chip narrows, the words follow the
  picture's name in the results bar, and the results change after a short pause without the
  picture being read again.
- [ ] Typing while the first picture is still being read waits for it and searches once.
- [ ] The slider: moving it re-ranks at once; toward **Words** a subject change ("a tree") wins,
  toward **Picture** the picture's likeness does. A new picture starts at the middle mark again.
- [ ] A file only the words found shows the words chip and "It has the words you typed but isn't
  much like your picture." without the comparison or the meter.
- [ ] Deleting the typed words searches with the picture alone; the next ⌫ removes the picture and
  brings back the words from before it. Escape clears everything.
- [ ] Find Similar on a result of a search with words starts a new picture without the typed words.
- [ ] VoiceOver: the field reads "Add words to search with the picture", and the slider reads
  "Picture and words" with "Words count 40 percent".
- [ ] English and German: the results bar fits the name, the words, the slider, and **Back to**.
- [ ] Analytics in the debug log: `lookout_result_opened` with `query: image_words` and
  `words_weight`, and the `lookout_picture_words_added` and `lookout_picture_weight_changed`
  counters in `usage_summary`.

### Known gaps from code review

- A picture dragged out of a browser that also carries its address as plain text may still insert
  the address while the field is being edited, because it's text to the field editor.
- Release signing and notarization of the nested XPC services, and a CMake step in CI, are pending
  with Esi.
- Audio, video, and code are Planned. Reading the words in a dropped screenshot is Planned.
- The Files tab has no "Try Lookout" card with example searches, so the mockup's idle hint ("Or drop a
  picture on the search field to find ones like it.") has nowhere to go yet.
- The engine can pause reading, but no control offers it yet.
- Settings has no controls for skipped subfolders or file types yet.

## DEE-121 DOKK Hub

Implemented on `feature/dee-121`. The DOKK tile replaces the App Launcher tile and opens the
DOKK Hub: one glass panel with **Apps**, **Windows**, and **Files** tabs, anchored above its tile
or detached as a normal window with the pin button. The Hub replaces both launcher styles. The
Compact popover, the Full presentation that expanded the dock, its morph, **Back to dock**, and
the Appearance **Launcher style** setting are gone. Folder stacks, Downloads, and drives offer
**Open in Hub** instead of Open in Finder or Show in Finder. The approved visual and interaction
reference is `docs/mockups/dokk-hub.html`. Behavior is described in [DOKK Hub](HUB.md) and
[Apps tab](LAUNCHER.md).

Validation on 2026-10-09: the integration build
`xcodebuild build-for-testing -project DeeDock.xcodeproj -scheme DeeDock -configuration Debug -derivedDataPath /tmp/dee121/DD-int CODE_SIGNING_ALLOWED=NO`
returned **TEST BUILD SUCCEEDED** with no errors. The log is `/tmp/dee121/build-int2.log`. New
Swift Testing files cover Hub geometry, the Apps and Windows models, the Files model, file sorting,
collision naming, and the transfer queue (`DeeDockTests/Hub*Tests.swift`). They were compiled and
not run, following `AGENTS.md`. The app was not launched and previews were not rendered.
Compilation does not establish native acceptance.

### Required hands-on acceptance

None of these scenarios has been exercised.

- [ ] Open from the tile, Focus Dock Return, and VoiceOver. Close with Escape, the close button,
  ⌘W, an outside click, and another app taking focus. Check that Escape and the close button
  reactivate the previous app and that an outside click does not.
- [ ] Anchored: the pointer aims at the tile on bottom, top, left, and right docks, with
  magnification, a scrolled dock, and the tile at both ends and after a pin. The dock stays
  revealed under the Hub with auto-hide on.
- [ ] Detached: pin and unpin, move, resize to the 900 × 500 minimum, reopen at the saved frame,
  and click the tile to bring the window forward with a pulse.
- [ ] Multiple displays, including negative origins and mixed backing scales. Open from a second
  display's tile while the Hub is open on the first. Unplug the display of a detached Hub and
  reopen it.
- [ ] Holds: a context menu, a file chooser, a confirmation dialog, Quick Look, and a drag over
  another app keep an anchored Hub open. A running transfer keeps it open through outside clicks.
- [ ] Tabs: ⌘1–⌘3, ⌘F, last-used tab on reopen, separate search text per tab, typing over
  content, and the Escape order in each tab. Input-method composition in the search field.
- [ ] Apps tab: Suggested cards and their reasons, sort chips, every options-menu item, Robi with
  ⌘Return and Escape, a file drop on the tile, and a Shelf handoff. Compare with the launcher
  checks under DEE-8.
- [ ] Windows tab with and without Screen Recording, and with and without Accessibility. Check
  thumbnails, titles, minimized and hidden windows, the permission hints and their buttons,
  arrow navigation, activation, and Open Radar.
- [ ] Files tab: drag between split panes on one volume (move) and to another volume (copy),
  Option to copy, spring-loading into folders, sidebar places, and browser tabs, and a drag out
  to Finder and to another app. Drop files in from Finder.
- [ ] Copy a large folder to a USB drive. Pause, resume, and cancel it. Check the partial item is
  removed, the progress ring on the DOKK tile with the Hub closed, and collision names
  (`name copy`, `name copy 2`).
- [ ] Eject a drive from the Files sidebar, including one that an app is using, and check that a
  pane showing it moves to the home folder.
- [ ] Quick Look with Space and ⌘Y, arrow keys while it is open, and the preview column for one
  file, a folder, and several items.
- [ ] Spotlight search in This Mac and in the current folder, an unindexed volume, opening a
  folder result and a file result, and dragging a result out.
- [ ] List, Icons, and Columns views, sorting, breadcrumbs, back and forward, ⌘↑, rename, New
  Folder, Move to Trash with Put Back, and saved browser tabs after a restart.
- [ ] Open in Hub from a pinned folder, Downloads, a folder inside a stack, a drive's card, and a
  drive's context menu. Check the macOS privacy prompts for Desktop, Documents, and Downloads.
- [ ] VoiceOver labels and actions, keyboard-only use, light and dark appearance, German copy,
  Reduce Motion, and Reduce Transparency.
- [ ] Spaces and full-screen apps: an anchored Hub over a full-screen app, a detached Hub on its
  own Space, and the Windows tab after a Space change.
- [ ] Sleep and wake, and a display change, with a transfer running and the Hub anchored and
  detached.

### DEE-144 glass tint

Implemented on `codex/dee-144-hub-glass-tint`. The Hub's Liquid Glass now carries a fill of the
window background color between the glass and the content: 40 % in light mode, 45 % in dark mode,
and 70 % with Increase Contrast. **Settings → Dock Extras → DOKK Hub → Tint the glass** turns it
off. The switch is on by default, and settings saved before it existed decode as on. Reduce
Transparency keeps the opaque background. The opacities were chosen from contrast estimates, not
tuned on screen.

Hands-on acceptance still needed:

- [ ] Light and dark mode over a bright photo, a white window, and a busy wallpaper, anchored and
  detached. Primary and secondary text, the tab switcher, and the search placeholder read clearly,
  and the glass still shows the desktop.
- [ ] Turn the switch off and on with a detached Hub open: the tint fades out and back.
- [ ] Increase Contrast and Reduce Transparency, switched on and off with a detached Hub open:
  the glass follows, and focus and scroll positions stay put.
- [ ] The detached window's shadow, which macOS draws from the window's alpha and now includes the
  tint.

### Known gaps from code review

- File search depends on the Spotlight index and does not say when a location is not indexed.
- The Windows tab sees only the current Space, apart from minimized windows and hidden apps.
- There is no global shortcut for the Hub.
- A folder stack's access-denied view still offers Open in Finder.
- Files has no Copy, Paste, Duplicate, or Undo. A cancelled move between volumes leaves the items
  that already moved at the destination.

## DEE-115 notification feed

Implemented on `feat/notification-panel`. An opt-in Notification Feed reads NotificationCenter banners through Accessibility and collects them in memory. A movable bell tile shows an unread badge and opens a popover. Settings → Features → Notification Feed holds the switch, the Accessibility row, and a transparency note. A launch-announced Discovery tip offers **Turn On**. Analytics send counts on open and close and the toggle through `setting_changed`, never text, app names, or arrivals. See [Notification feed](NOTIFICATION-FEED.md) for the design and the hands-on checks still required.

Validation on 2026-10-06: `xcodebuild -project DeeDock.xcodeproj -scheme DeeDock -configuration Debug -destination 'platform=macOS' -derivedDataPath /tmp/dokk-build/DerivedData CODE_SIGNING_ALLOWED=NO build` succeeded. New unit tests in `NotificationFeedTests.swift` and `DiscoveryEngineTests.swift` were compiled with `build-for-testing` and not run. The app was not launched. No banner was read through the shipped code, and previews were not rendered. Compilation does not establish native acceptance.

## Flix Files removed

Flix Files (DEE-163) is gone; Flix Pick (DEE-164) stays. PostHog showed nobody browsing the
activity stream. Removed: the Flix Files dock tile and its slot in the utility order, the panel
with its sidebar, list, search, Smart Filters, Favorites, flags, Tidy, the morning card, More like
this, Ask Robi, and Quick Look, the menu bar item, the ⌃⌥⌘F shortcut and its recorder, Fits this
window and the tile's ✦ pill (window reading and the front-window observer), upload conversion,
web links (link tracking, Save this page, site icons), version families, folder suggestions, the
drop questions, drops onto the tile, the Discovery tip, and the toasts and notices. 341 String
Catalog keys went with it; 10 new keys carry Flix Pick's page. Every `flix_*` event except Flix
Pick's, `flix_folder_access`, and `flix_drag_memory_forgotten` is removed, with the counters and
person properties only Flix Files produced (see [ANALYTICS.md](ANALYTICS.md#flix-pick)).

Kept, because Flix Pick ranks from it: the history and its sources (Spotlight, the folder
watcher), the read policy, Threads, the file analysis (captions and document kinds), the
sensitive file guard, and pick memory. [FLIX.md](FLIX.md) now documents Flix Pick and that
pipeline.

Dependent behavior changes:

- Settings → Flix Files is now **Settings → Flix Pick** (same section identifier). Its one
  **Show Flix Pick** switch is on only while Flix Files' master switch and Flix Pick's own are
  both on, and writes both, so someone who had turned Flix Files off finds Flix Pick off.
  Placement, behavior, web links, window suggestions, folder suggestions, the Apps switch, the
  Robi engine row, and the debug card are gone. Saved settings still decode; the keys of removed
  options are ignored and dropped at the next save.
- Apps are no longer recorded in the history, and the sources no longer read a download's page.
- Drags: `FlixDragSession` is a plain file drag. Folder and drive tiles, the Trash, the Shelf, app
  tiles, Hub Files, Hub Apps, and Vapor read dragged file URLs directly again: no Flix drag
  carries converted copies any more, and the identity check of Flix rows before a move or the
  Trash is gone with them (a Flix Pick row dragged onto the Trash now acts like a Finder drag).
- Discovery: the `flix` tip is gone; grouped tile menus keep their 210-second slot.
- Lookout loses `embed(text:)` and `contentMatches(for:limit:)`, which only Flix Files' search
  used; Threads keep `storedVectors(forPaths:)`. Robi's `RobiFileQuestion` (Ask Robi) is removed.

Data on disk is left alone: `history.json`, `analysis.json`, `threads.json`, `sensitive.json`,
and `memory.json` keep working; `library.json`, `links.json`, the site icon cache, and the
`flix.morning.lastShownDay` default are no longer read. None of them grows any more, so there is
no cleanup code. A converted copy left in the temporary `DOKK Flix Conversions` folder by a crash
is no longer removed at launch; macOS clears the temporary folder.

Tests for removed code are deleted (conversion, drop safety, file commands, links, the list and
placement, the query parser, share links, the shortcut, window fits, gating); the remaining Flix
tests were trimmed to what is kept. On 2026-11-29, `xcodebuild -project DeeDock.xcodeproj -scheme DeeDock -configuration Debug
-destination 'platform=macOS' -derivedDataPath <isolated folder> CODE_SIGNING_ALLOWED=NO build`
and the same command with `build-for-testing` succeeded (`** TEST BUILD SUCCEEDED **`), with no
new warnings in the changed files. No tests were run, and the app was not launched.

- [ ] After updating, the dock shows no Flix Files tile, and the utility tiles keep their order.
- [ ] Settings → Flix Pick shows the switch, hidden apps, what it learns from, the watched
  folders, the helpers, the history, and the privacy note, in light, dark, and German.
- [ ] With Flix Files switched off before the update, Flix Pick is off; turning it on starts the
  sources and the rail.
- [ ] Flix Pick still shows beside an Open picker for a file picked there before, and a row dragged
  into the picker arrives as the file.

## DEE-169 Flix Pick changes

Flix Pick now follows Open pickers only, shows up only when it has a confident reason, opens a row
with ⌃1–⌃5, and reports where the chosen file stood for every picker it followed. PostHog drove
the cut: beside Save pickers the rail showed 44 times in 30 days and was used 0 times, and in Open
pickers 50 of 67 known picks were files the rail did not list. [FLIX.md](FLIX.md#how-flix-pick-works)
has the details.

Built:

- Open pickers only. `FlixPickPickerKind` has just `.open`; a `save-panel` window or sheet is not
  a picker and is never read. Gone with Save: folder rows and their ranking, the `where popup`
  control and its value-changed notification, `folderChanged` events, learning a Save folder at a
  press, the fitting-files weight, and the Save strings, hints, and VoiceOver actions (Go There,
  Save Here). Folders picked in Save pickers earlier stay in `memory.json` and are skipped.
- Confidence gate. A candidate becomes a row only when it was picked in this app before or shares
  a Thread with this app's latest pick (`FlixPickSignals.isConfident`), and the Thread counts only
  while that pick is at most 14 days old (`FlixPickCandidates.threadFreshness`).
  `FlixPickCandidates.suggestions(for:limit:)` returns `FlixPickSuggestions`: `rows` (confident,
  at most five shown) and `ranked` (the ten best by score, never shown). With no row the rail
  stays hidden, but the picker is still followed, learned from, and measured. The weights are
  unchanged.
- ⌃1–⌃5 (`FlixPickHotkeys`): an active session event tap, key-down only, installed only while the
  rail is on screen beside an Open picker. ⌃ with no other modifier on the number-row keys 1–5
  puts that row into the picker and presses Open, like ⌥-click (trigger `keyboard`). The key is
  swallowed only when the row exists; every other key passes on untouched, and none is stored or
  reported. Each open-rail row shows its "⌃1" key cap under its time.
- Measurement. `flix_pick_picker_closed` is sent for every followed Open picker, shown or not,
  with `shown`, `chosen_rank`, `candidate_rank`, and `chosen_source` (`row`, `candidate`,
  `history`, `untracked`, `none`), from the pure `FlixPickStanding`. `flix_pick_no_candidates`
  gains `reason` (`no_candidates`, `not_confident`), and `flix_pick_used` `trigger` gains
  `keyboard` ([ANALYTICS.md](ANALYTICS.md#flix-pick)).
- Settings copy: the summary ("Likely files beside other apps' Open pickers"), the help text with
  the gate and ⌃1–⌃5, the privacy footnote about the keys, and the **Folders** switch ("For apps
  that open folders, such as code editors.").

Verified: `xcodebuild … build-for-testing` (scheme DeeDock, Debug, isolated derived-data folder)
succeeded.

Tests: `./scripts/build-and-test.sh` passed on 2026-11-29 (1464 tests in 188 suites), including the new
`recencyAloneKeepsTheRailHiddenButStillRanksTheFile`.

Hands-on acceptance:

- [ ] TextEdit or Preview, File › Open, with a file picked there before: the rail shows it in
  green; ⌃1 opens it.
- [ ] An app with no picks yet: no rail. `flix_pick_no_candidates` arrives with
  `reason = not_confident`, and after the picker closes `flix_pick_picker_closed` with
  `shown = false` and a `chosen_source`.
- [ ] A Save picker: no rail at all.
- [ ] With the rail showing, digits and ⌥-digits typed into the picker's search field still arrive
  there.
- [ ] With only two rows, ⌃1 opens the first row and ⌃3 passes through to the picker, which beeps
  or ignores it.
- [ ] A password field with Secure Input has the keyboard: ⌃1 does nothing.
- [ ] VoiceOver on a row offers two actions, Select in Picker and Open.

## DEE-157 Atmosphere removed

Atmosphere is gone, with no replacement. Settings → Atmosphere and its sidebar entry and search
keywords, the ambient and corner-décor panels on every display, the focused-window light, wallpaper
and app-icon color sampling, the Foundation Models Mood palette, the Image Playground corner
image, the `atmosphere` value of `setting_changed` `area` and of `settings_viewed` `section`, and
the `atmosphere_mood_palette` AI span are removed. Atmosphere had no Discovery tip, no menu
items, and no events of its own. 58 String Catalog keys went with it. Nothing that Atmosphere
started is left running: its two-second gate timer, sleep/wake/Space/activation observers,
wallpaper reads, focused-window Accessibility subscriptions, window captures, and model sessions
all belonged to `AtmosphereController` and its parts, which are deleted.

Dependent behavior changes:

- Discovery's fullscreen check converts the target screen to Quartz coordinates with
  `DisplayQuartzFrame.quartzFrame`, a move of the old `AtmosphereDisplayLayout.quartzFrame`
  with the same formula. Discovery's own window-coverage test and timer are unchanged.
- The Settings sidebar's first group lists General and Dock.

Atmosphere kept its data in two keys of DOKK's standard UserDefaults: `atmosphere.settings.v1`
(the settings document, window light included) and `atmosphere.decor.v1` (the generated corner
image as PNG data). It wrote no files; Image Playground's temporary file belongs to the system.
`AtmosphereCleanup` runs once at launch, off the main actor. It removes those two keys, then sets
`cleanup.atmosphere.v1`. No other key is touched.

`AtmosphereCleanupTests` covers removing both keys while neighbouring keys survive, a second run
leaving restored keys alone, and a Mac that never used Atmosphere.

On 2026-11-03, `xcodebuild -project DeeDock.xcodeproj -scheme DeeDock -configuration Debug
-destination 'platform=macOS' -derivedDataPath /private/tmp/claude-501/dee157-DerivedData
CODE_SIGNING_ALLOWED=NO build` and the same command with `build-for-testing` succeeded, with no
new warnings in the changed files. No tests were run, and the app was not launched.

## DEE-153 Clipboard Museum removed

Clipboard Museum is gone, with no replacement. Its window, slideshow, Settings → Features →
Clipboard Museum page, the **Clipboard Museum…** items in the menu-bar menu and app menu, the
Hub Apps tool tile, the Discovery tip, the on-device curator labels and image analysis, and the
`clipboard_museum` and `clipboard_capture_enabled` events, the `clipboard_redact_secrets` and
`clipboard_curator_enabled` feature settings, the `clipboardMuseum` value of
`launcher_tool_opened` and `discovery_callout`, and the `clipboard_wall_label` AI span are
removed. 115 String Catalog keys went with it.

Dependent behavior changes:

- Discovery loses its only clipboard recipe, so it no longer polls `NSPasteboard.changeCount`.
  The `clipboardChanged` signal and the watcher timer are removed. The Notification Feed,
  Islands, Robi, and Radar announcements are unchanged. A stored `discovery.state.v1` that names
  `clipboardMuseum` as used or dismissed still decodes; the entry matches nothing.
- The Hub Apps tool row lists Local History, App Compare, and System Settings Clone.
- Shelf keeps its own clipboard paste (`Application Support/<bundle id>/Clipboard`), which never
  shared code or storage with the Museum.

The Museum kept clipboard copies on disk. `ClipboardMuseumCleanup` runs once at launch, off the
main actor. It deletes `Application Support/<bundle id>/ClipboardMuseum` (`collection.json`,
`Images/*.png`, `Vault/*.sealed`), then sets `cleanup.clipboard-museum.v1`. The Museum wrote no
UserDefaults keys. Nothing outside that folder is touched, and when Application Support or the
bundle identifier can't be resolved the cleanup skips rather than fall back to another folder. A
folder that cannot be deleted is logged and retried at the next launch.

The vault key (login keychain, generic password "DOKK Clipboard Museum", service
`<bundle id>.clipboard-museum`, account `vault-key`) is deliberately left. Deleting from the
file-based keychain can show a password or access prompt at launch, and there's no reliable way to
suppress it. With the sealed files gone the key decrypts nothing; anyone who wants it gone can
delete it in Keychain Access.

`ClipboardMuseumCleanupTests` covers the deletion, a neighbouring folder surviving, a second run,
a Mac that never used the Museum, a failed deletion retried, and an unresolvable folder skipped.

## DEE-152 window list removed from app menus

An app tile's context menu no longer lists the app's windows. **Loading Windows…**, the window
rows, the **No Windows** and **Windows Unavailable** rows, the minimized marker, and the menu's
own window discovery and its cancellation are removed, with three unused String Catalog keys.
The fix PR #394 proposed for the menu's window session was not ported.

Window Peek, the tile's VoiceOver window actions, and file handoff keep their own window
discovery and select windows through the same menu controller. `app_menu_action` still sends
`select_window`, now only from VoiceOver. The menu's commands, Badge Memory, App Melt, Islands,
and the app's own Dock menu rows keep their order. The menu still takes the dock's tracking hold
when it opens and releases it when it closes. The macOS Dock's window rows stay filtered out of
the app's own rows, so no window list returns through them.

On 2026-11-03, `xcodebuild -project DeeDock.xcodeproj -scheme DeeDock -configuration Debug
-destination 'platform=macOS' -derivedDataPath /private/tmp/claude-501/dee152b-DerivedData
CODE_SIGNING_ALLOWED=NO` succeeded for `build` and `build-for-testing`, compiling the app and
test targets. No tests were run, and the app was not launched.

## DEE-156 Find a Window removed

Find a Window is gone, with no replacement. The **Find a Window** item in the DOKK menu and the
app menu, the global Command-Shift-Space hot key, the Focus Dock `/` key, the Hub's
**Capture & image search…** menu item, and the window itself are removed: live title search,
**Choose Windows…** and **Capture Selected** (OCR of up to four windows), **Search Images with
AI**, and the Saved Capsules tab with its capsule detail and delete. So are the
`window_search_activated` and `window_search_closed` events, the `window_search` values of
`tool_opened` and `focus_dock_command`, the `window_search_image_match` AI trace, 53 String
Catalog keys, and `WINDOW_SEARCH.md`.

The Hub's Apps-tab search kept what it used. `WindowSearchService` (metadata-only window
discovery and exact-window activation), `WindowSearchSource`, `WindowSearchResult`,
`WindowSearchMatcher`, and `WindowSearchIndex` moved from `Dock/Search` to `Launcher/Search`.
The index keeps only the live and saved scopes; its captured scope and image results are gone.
Matching, ranking, and the "yesterday" rule are unchanged, so Hub window and Capsule results
are the same as before. Session Capsules, Breadcrumbs, the window-context capture service,
Radar, Window Peek, and the app context menu's window list are untouched.

Find a Window kept captures in memory only and stored no preferences, so there is nothing to
clean up at launch. Radar's and Robi's Carbon hot keys share the old signature under their own
IDs and are unaffected.

On 2026-11-03, `xcodebuild -project DeeDock.xcodeproj -scheme DeeDock -configuration Debug
-destination platform=macOS -derivedDataPath /private/tmp/claude-501/dee156-DerivedData CODE_SIGNING_ALLOWED=NO build`
and `build-for-testing` both succeeded, compiling the app and test targets. No tests were run, and the app was not launched.

## DEE-150 Dock Modes removed

Dock Modes and the workspace recipes built on them are gone, with no replacement. PostHog never
received a `mode_switched` event. Settings → Modes, the menu-bar **Dock Mode** submenu, the
Focus Dock **M** picker, Prepare Workspace and its progress window, Snapshot workspace, mode
results in the Hub search, the `modes` analytics section value, the `mode_switched`,
`dock_mode_activated`, `mode_edited`, `workspace_prepared`, and `workspace_recipe_*` events,
the `mode_picker` Focus Dock command, and the `dock_mode_count` property are removed.

The active mode owned each persistent display's pins, the shared App Visibility, and each
display's App Visibility override. The keys that held those values before modes
(`dock.pins.v3.<display>`, `dock.settings.v1`, `dock.displays.v1`) stopped changing when
modes arrived. `DockModesMigration` runs once at launch, before the stores load. It writes the
active mode's values back to those keys and then removes `dock.modes.v1`. Inactive modes and
recipes are discarded. The modes key goes only after every write succeeds, so a quit midway
repeats the same writes. Missing, corrupt, or invalid mode data leaves the other keys as they
are; the old store fell back to them in that case. An unreadable settings or profiles
document is skipped, since only an explicit reset may replace it. Every other setting and
per-display override never belonged to a mode and is untouched.

Dependent behavior changes:

- App Visibility edits are saved as shared settings and display overrides, like every other
  dock setting. Settings no longer names a mode beside the control.
- App suggestions no longer record the active mode. Stored contexts that hold a mode identifier
  still decode; the identifier is ignored, and its feature region stays zero.
- Settings shows a remembered display's saved pins while it is disconnected, as it did through
  the active mode.
- The Drives and Action Tiles settings keep their Move Up and Move Down commands
  under new string keys with the same translations.

`DockModesMigrationTests` covers the active mode surviving unchanged, a second run and a run
after an interrupted cleanup, missing, corrupt, and invalid mode data, and per-display overrides
across a reconnect in a different order.

On 2026-10-27, `xcodebuild -project DeeDock.xcodeproj -scheme DeeDock -configuration Debug
-derivedDataPath /tmp/dee-150-dd build-for-testing CODE_SIGNING_ALLOWED=NO` succeeded,
compiling the app and test targets. No tests were run, and the app was not launched.

## DEE-149 deprecated extras removed

Dock Sims with AI icon rumours, Pin weather (icon rust), Quarantine stamp, Patch bay, and
Magnetic Edges are gone, with no replacement. Every launch already turned them off, so no
install was using them. Their settings pages, the **Settings → Features → Deprecated**
section and its `deprecated` analytics section value, the Quarantine menu-bar item and
toolbar buttons, the Sims context-menu care actions, the `patch_bay` analytics event, the
`dock_rumour_compose` and `dock_rumour_revise` AI traces, and the launch-time retirement
code are removed. Atmosphere, soap bubbles, and Dock Modes stay.

Dependent behavior changes:

- Opening apps, documents, folder stacks, Shelf items, and Window Peek no longer checks
  quarantine records.
- Dragging a pin no longer snaps to screen edges or other pins, and no pin is parked off
  the dock. A drag released outside every dock unpins as before.
- Opening an app from the dock no longer reports it to Patch bay with the active Dock Mode.
  Dock Modes themselves are unchanged.

`DockSettings` no longer has `magneticEdges`; older documents that carry the key still
decode, and the key is dropped on the next save. The Sims, Pin weather, Quarantine, Patch
bay, and magnetic-placement UserDefaults keys stay unread. DOKK has no legacy-key cleanup
to add them to.

On 2026-10-27, `xcodebuild -project DeeDock.xcodeproj -scheme DeeDock -configuration Debug
-derivedDataPath /tmp/dee-149-dd build-for-testing CODE_SIGNING_ALLOWED=NO` succeeded,
compiling the app and test targets. No tests were run, and the app was not launched.

## DEE-148 Focus Sessions removed

Focus Sessions, the Boss Fight skin, Focus breathing (including its macOS Focus filter App
Intent), and Focus debt are gone, with no replacement. Their settings pages, the timer
button in Settings → Modes, **Dock Mode → Start Focus Session** in the menu bar, the timer
tile and panel, the `focus_session` analytics event, the `focus_session` mode-switch source,
and the `badge_memory_collect_focus` setting are removed. Dock Modes stay.

Dependent features keep working without them:

- Badge memory keeps history, baselines and Mark checked. The digest tab, the collection
  toggle and digest storage are removed. Older `dock.badge-memory.v1` documents still
  decode; their digest fields are ignored and dropped on the next save.
- Local History records pin events only. Stored session events (`sessionStarted`,
  `sessionPaused`, `sessionResumed`, `sessionFinished`, `sessionDismissed`) are dropped
  while decoding, so they neither fail the load nor appear as unrecognized markers. The
  next save writes the document without them. Other unknown kinds still decode as before.
- Session Capsules lose the handoff from a finished session. Capsule creation,
  breadcrumbs and Launcher checkpoints are unchanged.
- The update idle gate no longer checks for an open Focus Session panel.

`dock.focus-sessions.v1` and the `dock.focus-breathing.*` keys stay in UserDefaults
unread. DOKK has no legacy-key cleanup to add them to.

On 2026-10-27, `xcodebuild -project DeeDock.xcodeproj -scheme DeeDock -configuration Debug
-derivedDataPath /tmp/dee-148-dd build-for-testing CODE_SIGNING_ALLOWED=NO` succeeded,
compiling the app and test targets. No tests were run, and the app was not launched.

## DEE-86 product name

For the week around 14 February, 21 July, 22 August, and 14 November, interface copy says
BIG DIKK. The week is that date and the three days on either side, in the local Gregorian
calendar. The on-disk app name stays `DOKK.app`. Unit tests cover the window and the
replacement. They were not run in this environment, and the app was not launched, so the
menu bar, About panel, and wordmark were not checked on a Mac.

## DEE-83 external volumes

Implemented on `feature/dee-83`. Mounted USB sticks, SD cards, and external disks get tiles
between the Shelf and Trash, one per volume, on every dock. Disk images (on by default) and
network shares (off by default), and Time Machine backups (off by default) have their own switches in Settings › Dock Extras › Drives.
The list follows NSWorkspace mount, unmount, and rename notifications. Nothing polls.

- **Click** shows the volume root as a folder stack, like Downloads. Grid or list is stored per
  display and volume.
- **Hover** opens the volume card after the Window Peek hover delay. It shows the name,
  capacity with a bar, Open in Finder, Eject, and whether anything has files open. Free space
  and usage are read when the card opens.
- **Eject** dims the tile and turns its badge into a spinner. The tile leaves only after the
  unmount succeeds. The card then shows “Safe to Remove” and closes after about two seconds.
  The card button, context menu, VoiceOver action, and drag all run the same flow.
- **Drag off the dock** past the unpin distance ejects. “Eject” appears under the drag image
  and above the dock before release.
- **Refusal** keeps the card open and names the blocking apps, for example “A file is still
  open in Preview.” Processes that are not apps, including macOS system processes, appear by
  name with Show in Finder for their program file. Each app gets Show and Quit, and the eject retries once every quit app has
  exited. Try Again and Eject Anyway (forced through Disk Arbitration) are also offered.
  Eject Anyway asks first.
- **File drops:** dragging files onto a drive tile highlights it and shows a label beside the
  cursor, “Copy to “Stick”” with a “⇧ Move” hint. Holding Shift switches the label to an orange
  “Move to “Stick””. Dropping copies or moves into the drive's root; the drive's stack opens to
  show progress and errors. ⌘ drags (move-only from Finder) are refused with the dock's
  rejection message, and ⌥ keeps a copy. Names already on the drive refuse the batch, so nothing
  is overwritten.
- **Spring-loading:** resting on a drive tile during a file drag opens its stack. Resting on a
  folder inside opens it, as far down as the folders go. In a drive's stack the back button
  widens to name the parent while a drag is over the stack; dropping on it lands in the parent,
  and resting on it climbs one level. Pinned-folder stacks keep copy-only drops and a plain back
  button.
- **Hard disks:** “Ask before ejecting hard disks” (on by default) asks in the card before
  ejecting a fixed external disk. Removable media ejects right away. If the tile is scrolled out of view,
  the card has nowhere to attach, so a system alert asks instead.
- **Hide and reorder:** the tile's context menu and VoiceOver offer Hide from Dock. A hidden
  drive stays mounted and leaves every dock. Manage Drives… opens Settings › Dock Extras › Drives,
  where “Drives in the Dock” lists every remembered drive in dock order with its status
  (Connected, or when it was last connected). The eye shows or hides a drive. Dragging a row
  reorders it live, and the docks follow at once. The row menu has Move Up, Move Down, and,
  for a disconnected drive, Forget Drive. In the dock, dragging a drive tile along the other
  drive tiles opens a gap and reorders on release; pulling it clear of every dock still ejects.
  VoiceOver offers Move Left/Right (Up/Down on side docks). Order and hidden flags are shared by
  every display and stored in `dock.volume-arrangement.v1`. New drives join at the end, and a
  reconnected drive returns to its place. Up to 64 drives are remembered; beyond that, the
  drives disconnected longest are forgotten, but hidden ones are always kept.
- **Time Machine backups:** a Time Machine destination is its own kind and gets no tile unless
  “Show Time Machine backups” (off by default) is on. DOKK recognizes a destination by the
  `com.apple.backupd.*` or `com.apple.timemachine.*` extended attributes on the volume root, or
  a `Backups.backupdb` folder, none of which need Full Disk Access. macOS refuses to list a
  backup disk without Full Disk Access, so with the switch on and no access the stack shows
  “No access” with Open in Finder, Full Disk Access Settings…, and Retry. Any other folder
  stack that macOS refuses to list gets the same view; the settings button appears only when
  privacy protection (`EPERM`) is the cause, not file permissions (`EACCES`). A backup disk
  asks before ejecting, like other fixed disks. DOKK never requests or changes the grant.
  Limits: a network share the user mounts in Finder is not recognized as a backup destination,
  and the share macOS mounts for backups is hidden from Finder and DOKK alike.
- **Slow shares:** a mount change lists mounts from the kernel's cached table (`MNT_NOWAIT`),
  which tells local volumes from shares without contacting a server. Local volumes are read
  and published first. Each share is then read on its own, at most one read per share at a
  time, outside the Swift concurrency thread pool. A slow or unresponsive server delays only its
  own tile. Until its read returns, a share already in the dock keeps its last tile; a new share
  appears once its read finishes. The backup-destination check only runs on volumes that can
  appear at all. While the share switch is off, shares are not read at all. Turning it on reads
  the mounted shares at once; turning it off removes their tiles. The Drives switch does not
  stop share reads, because Manage Drives still lists shares as connected while it is off.

While an eject runs, the card stays open until it succeeds or fails; outside clicks and Escape
do not close it, and hovering the dimmed tile again shows the eject in progress.

DOKK closes its own stack on a volume before ejecting it, and when Finder announces an unmount,
so the stack's directory watcher does not block the eject.

API limits: `proc_listpidspath` only sees the current user's processes. A root daemon such as
Spotlight can refuse an eject; it is named only when macOS reports it as the unmount's
dissenter, and its name and path then come from the kernel process table. Event-only watchers, such as a Finder window
on the volume, are excluded because they never block an unmount. When nothing is named, the card says “Something is still
using this volume.” Shells resolve to their terminal app through the parent chain. There is no
public API for active file transfers, so the card reports open files instead of the mock-up's
“no transfer active.” Volume icons come from `NSWorkspace.icon(forFile:)`, as in Finder.

Out of scope: Mike's proposed section for permanent access to all disks. Benn asked a
follow-up question on DEE-83 that is still unanswered.

Validation: the Debug build and test build succeed with an isolated DerivedData folder. Swift
Testing coverage in `VolumeTests` covers classification and exclusions, mount order for late share reads, the visibility
switches, placement before Trash, selection repair, stack identity, blocker resolution,
capacity math, settings decoding and app-wide resolution, and sticky card phases. Tests,
previews, app launch, and hands-on interaction were not run.

### Required hands-on acceptance

- Plug in a USB stick, an external SSD, and mount a `.dmg`. Confirm tiles, icons, badges,
  tooltip names, and order (Shelf, volumes, Trash) on every display. Toggle each switch in
  Settings. Mount a network share with the share switch on and off.
- Mount an SMB share, then disconnect the server from the network (or block it with a
  firewall) so the share stops responding. Plug in a USB stick: its tile must appear at once,
  and the share's tile must stay.
- With the share switch off and an unresponsive share mounted, mount and unmount a stick and
  confirm DOKK never stalls. Turn the switch on: a responsive share appears without a remount.
- Click a volume: the stack opens on its tile; click again to close. Switch grid and list,
  eject and reinsert, and confirm the choice persists.
- Hover: confirm the delay, the capacity bar, the status line, and that moving from the tile
  into the card keeps it open. Confirm hover never steals focus.
- Eject an idle stick from the card, the context menu, VoiceOver, and by dragging it off the
  dock. Confirm the dimmed tile, the farewell, and that macOS shows no warning on unplug.
- Open a file from the stick in Preview, then eject: confirm the refusal names Preview, Show
  brings it forward, Quit retries and ejects. Repeat with a Terminal tab `cd`'d into the
  volume. Confirm Eject Anyway asks first and ejects.
- Eject the SSD with confirmation on and off.
- Start an eject from the card, click elsewhere, and confirm the card stays until the result.
  Close it after a refusal, hover the tile during a slow eject, and confirm it shows “Ejecting…”.
- Confirm a refusal caused by a system process shows its name, “macOS system process”, and
  Show in Finder.
- Drag files from Finder onto a stick tile: confirm the highlight, the cursor label, and that
  Shift flips it to Move while the pointer is still. Drop with and without Shift; confirm the
  source stays or leaves. Drop a name that already exists and confirm nothing is replaced.
- Rest on the tile until the stack opens, spring two folders deep, climb back with the back
  button, and drop at each level. Confirm a ⌘ drag shows the rejection and drops nothing.
- Check Reduce Motion (fades instead of springs), Reduce Transparency (opaque card), German
  copy, left, right, and top dock edges, and sleep/wake with a volume attached.
- Hide a stick from its context menu: the tile, card, and any open stack leave every dock and
  the stick stays mounted. Show it again from Settings. Reorder rows by dragging and with the
  row menu while the docks are visible. Drag tiles along the drive run in the dock on two
  displays, then confirm a pull off the dock still ejects. Unplug a drive, confirm “Last
  connected”, plug it back in, and confirm it returns to its place. Forget a disconnected drive.

Hide and reorder validation: one Debug build of the app and test target with an isolated
DerivedData folder. `VolumeArrangementTests` covers arrival order, last-seen stamps, gap-index
moves, hiding, pruning, and persistence. The tests, previews, app launch, and hands-on
interaction were not run.

- Time Machine: with a browsable backup disk attached, confirm no tile and no row in “Drives in
  the Dock” by default. Turn on “Show Time Machine backups” and confirm the tile, its badge, and
  the row. Without Full Disk Access, click the tile and confirm “No access”, that Open in Finder
  opens the disk, and that the settings button opens Privacy & Security › Full Disk Access.
  Grant access, reopen DOKK, and confirm the stack lists the backups.

Time Machine validation: one Debug build of the app and test target with an isolated DerivedData
folder. `VolumeTests` covers the kind, its default-off switch, marker attribute names, and the
two refusal causes. Detection and both refusal codes were observed with a throwaway script on one
Mac whose backup volumes are hidden from Finder. The tests, previews, app launch, hands-on
interaction, and the Full Disk Access grant were not run.

## DEE-76 update awareness and idle install

Implemented for direct distribution only. A scheduled Sparkle offer shows a dismissible
callout on the main display, a menu-bar badge, a Settings badge on General and Software
Update, an animated update tile before Trash on every dock, plus a pip on
DOKK’s own tile. Reduce Motion
keeps the tile and pip static. Dismiss, opening the Update window, install, and skip clear the
indicators. The same offer stays quiet until a later identity or the next launch.

**Install & relaunch when idle** is on by default. Settings and the ready-to-install Update
window share the switch. The ready-window switch is not on the onboarding tour. Idle install
waits until no dock has been used for 10 minutes and blocks on pin drag, an open Focus panel,
the Update window, a file picker, a dock popover, Window Peek, or menu tracking. One attempt;
otherwise install-on-quit.

Automatic checks are on by default and hourly. A silently downloaded update is adopted through
Sparkle's `willInstallUpdateOnQuit` delegate hook and waits at the ready screen. Its badge and
update tile show at once; its callout waits two hours unless idle install is off. After an automatic
install the menu-bar badge and **Latest Version Installed…** stay until opened, with a one-time
callout, and the update tile. The window then lists the notes of every version since the previous one.

Validation: English and German strings are in the catalog. Model tests cover dismiss policy,
cold discovery, staged-offer callout timing, the installed notice, the changelog version
range, idle gates, and the one-shot install. The direct target and the tests compile. Tests,
preview rendering, app launch, and native visual or interaction acceptance were not run.
Compilation does not prove Sparkle discovery, the silent-download hand-off, callout
placement, or relaunch.

### Required hands-on acceptance

- Let a scheduled check find an update. Confirm the main-display callout, menu-bar badge,
  Settings badges, and the dock update tile. Dismiss the callout and confirm the marks stay gone until
  quit and relaunch, or until a different offer.
- Open the Update window from the callout, menu, and Settings. Confirm the marks clear.
- Enable idle install in Settings and on the ready screen. Confirm it does not run while
  dragging a pin, while the Focus panel is open, or while the Update window is up. Confirm
  one relaunch when idle, and install-on-quit if idle never comes.
- Let an hourly check download an update silently. Confirm the badge and update tile without a
  callout, the ready screen from the menu, and one relaunch after 10 minutes without dock use.
- After that relaunch, confirm the callout, the update tile, the menu-bar badge, and **Latest Version
  Installed…**. Open it and confirm the notes since the previous version, that the notice
  clears, and that **Check for Updates…** starts a new check.
- Turn idle install off and confirm the ready callout appears at once.
- Click the update tile in each state and confirm it opens the Update window or the changelog.
- Confirm the callout drops from under the menu bar as a bead, opens into the island, and folds back
  on **Dismiss**. Confirm its primary button grows the same island into the update panel, with the
  copy in front of the glass and nothing drawn outside it while it grows.
- Open the update panel from the menu, Settings, and the update tile with no callout showing. Walk
  checking, available, downloading, ready, up to date, and an error; confirm the island resizes per
  phase, long notes scroll inside it, Return triggers the primary action, and Escape closes it.
- Confirm clicks beside and below the island reach the windows behind it, in both sizes, and that
  the panel never activates DOKK. Check a full-screen Space and a display change while it is open.
- Confirm Reduce Motion keeps the update tile static and only fades the callout. Confirm German and English. Confirm
  onboarding does not show the idle switch.

## DEE-74 DDock Discovery

Implemented on `feature/dee-74`: local recipe catalog, FIFO queue, 69-second presentation cadence, session and daily caps, durable dismissal and usage suppression, and a nonactivating English/German callout. Settings → Features → DDock Discovery provides the global switch. The first recipe suggests Clipboard Museum after three observed clipboard changes and five calm seconds. Capture remains opt-in. DEE-153 removed that recipe with the Museum. See [Discovery](DISCOVERY.md) for policy, platform limits, and pending acceptance.

Validation on 2026-09-11: `xcodebuild -project DeeDock.xcodeproj -scheme DeeDock -configuration Debug -destination 'platform=macOS' -derivedDataPath /tmp/dee-74-build CODE_SIGNING_ALLOWED=NO build` succeeded with the macOS 27 SDK, Swift 5, and MainActor default isolation. Generated string symbols and new source target membership compiled. The final build reported only the App Intents metadata warning. Automated tests, previews, and native interaction checks were not run. Compilation does not establish native acceptance.

## DEE-36 dock as timeline

Implemented on `cursor/dee-36-dock-timeline-dfa6`. DDock records its own pin edits into `dock.local-history.v1`. (It also recorded Focus Session transitions until DEE-148 removed them.) **Browse Local History** (menu bar, or **H** in Focus Dock) treats that display's dock chrome as a time axis. Position along the resting glass maps oldest to newest. Escape or **H** again leaves the timeline. Folder presentation and bookmark refreshes are not events.

The event model keeps `Kind.unrecognized` so DEE-45 can add playback markers without a second store. New pin events also store post-change `pinIDs` and an archive of resolvable pins. Recording is on by default and limited to 500 events or 90 days. **Show pins while browsing** is off by default, including on older documents. When it is on, the glance follows the playhead immediately. Arrow keys apply that pin order at once. Pointer scrub waits 200 ms on one event. The glance card sits in a taller inward reserve so it is not clipped. Resting on the card does not move the playhead. Leaving the timeline, or turning the toggle off, restores saved pins. Preview never writes `savePins` or records new history. **Settings → Features → Local History** can pause recording and clear the log. Corrupt bytes are reported and never overwritten.

This environment has no Xcode. Compilation, generated string symbols, and native interaction were not run.

### Required hands-on acceptance

- Pin, unpin, and reorder on one display. Confirm those events scrub on that dock and that a folder Grid/List change does not add an event.
- Load history saved by a build with Focus Sessions. Confirm its session events no longer appear and pin events remain.
- Open Browse Local History with no stored events. Confirm the privacy empty state. Pause recording, pin an app, and confirm nothing new appears. Clear history and confirm the empty state returns.
- With **Show pins while browsing** off, scrub and confirm pins stay as they are. Turn it on, pause on an older pin event, and confirm the dock icons change after a short pause, then return when you leave the timeline. Confirm saved pins did not change.
- Confirm the system Dock is unchanged and that no Screen Time or other-app activity appears.
- Exercise keyboard-only operation (H, arrows, Escape), VoiceOver, Reduce Motion, Reduce Transparency, sleep/wake, and auto-hide while the timeline is open.

## DEE-32 Metal running indicators withdrawn

Removed on 2026-09-10 so Release archive on `xcode-27` does not need MetalToolchain.
See Linear [DEE-32](https://linear.app/d-zwei/issue/DEE-32/release-ship-archive-fails-missing-metal-toolchain-on-xcode-27) and the failed ship [run 34455065795](https://github.com/benjamin-kraatz/DeeDock/actions/runs/34455065795).

`DeeDock/Dock/Views/RunningIndicatorShaders.metal` and `DockIconAura` are gone. The synchronized Xcode group no longer has a `.metal` file to compile. Appearance keeps Dot, Bar, Square, Target Lock, Orbit, Stardust, Power Badge, and Hidden. Saved Plasma, Hologram, Solar Flare, Prism, Lava Chrome, Singularity, Glitch, Neon, and Aura values load as Dot.

The Release workflow was not changed. `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` stay 0.2.2 / 19.

No Xcode build, archive, or tests were run in this environment. Native acceptance of the remaining SwiftUI indicators is unchanged from the earlier running-indicator records.

## DEE-26 app suggestions

Implemented on `codex/dee-26`. The opt-in Suggested section shares Launcher app controls,
supports grid and list layouts, and keeps a frozen ranking with separate selection identities
for ordinary and suggested occurrences. Settings include enable, pause, exclusions, reset,
and optional inline feedback prompts. English and German resources include all 31 new keys.
See [app suggestions](LAUNCHER-SUGGESTIONS.md) for behavior and retention limits.

Focused unsigned Debug compilation passed with Xcode 27, Swift 5, MainActor default isolation,
and approachable concurrency:

```sh
xcodebuild -project DeeDock.xcodeproj -scheme DeeDock -configuration Debug \
  -derivedDataPath /tmp/DeeDock-DEE26-build CODE_SIGNING_ALLOWED=NO build
```

The packaged English and German `Localizable.strings` files contain all 31 suggestion keys.
Compilation does not establish interaction quality. Log: `/tmp/DeeDock-DEE26-build.log`.

The authorized focused test run passed 20 tests in three Swift Testing suites using
`scripts/test-launcher-suggestions.sh`. The runner copies the production sources to a temporary
package with Swift 5, MainActor default isolation, and the relevant concurrency flags.
Coverage includes off and pause gating, preceding context, dwell, startup and session gaps,
reset races, exclusion reversal, stale feedback, prompt cooldown and persistence, expiry,
corrupt storage, the 16 MiB storage cap, and navigation through duplicate and partial rows.
Log: `/tmp/DeeDock-DEE26-tests.log`.

The existing Xcode test target cannot compile because several unrelated production dependencies
are absent from its source membership. The focused Xcode attempt reported WindowActionModels,
BossFightConfiguration, DockFilePreview, ActionTilesController, and badge dependencies.
Only DEE-26 source membership was added. The full suite was not run or repaired.

The [Core ML prototype and chronological comparison](LAUNCHER-SUGGESTIONS-MODEL.md) support
the initial baseline choice. Core ML and the production baseline each hit 108 of 120 synthetic
outcomes in their top three. This proves the evaluation mechanics, not usefulness on real habits.
No live history was collected or uploaded during implementation. No personal model ships.

Native acceptance remains open for keyboard and VoiceOver behavior, four dock edges, long
German labels, Reduce Motion and Reduce Transparency, multiple displays, app removal and moves,
Spaces and full-screen apps, sleep and wake, user switching, permission-denied idle readings,
and exact screen-lock behavior. Safe deterministic previews were added but not launched.
Real chronological quality, results by history age, ranking stability, and idle energy remain unmeasured.
Public session notifications do not guarantee a screen-lock boundary, so foreground duration
is omitted rather than treating unattended time as active use. DEE-26 is not native-acceptance complete.


### Selectable Core ML engine follow-up

Added a temporary Development picker to App Suggestions settings. The weighted baseline remains
selected by default. Core ML trains locally from the same retained examples using a bundled empty,
updatable nearest-neighbor seed. Switching preserves consent and history, cancels stale predictions,
and takes effect on the next Launcher opening. Preparing and unavailable states are explicit;
model failure does not silently use the baseline.

The focused unsigned Debug app build passed with Xcode-beta:

```sh
DEVELOPER_DIR=/Applications/Xcode-beta.app/Contents/Developer \
xcodebuild -project DeeDock.xcodeproj -scheme DeeDock -configuration Debug \
  -derivedDataPath /tmp/DeeDock-DEE26-CoreML-build CODE_SIGNING_ALLOWED=NO build
```

Log: `/tmp/DeeDock-DEE26-CoreML-build.log`. Direct resource inspection confirmed the packaged
model is updatable with the expected input and outputs. All seven added English and German
strings are packaged; existing catalog entries are unchanged.

The isolated focused runner passed **32 tests across five suites** using Xcode-beta, including
actual model updates and inference, concurrent requests, cancellation, history invalidation,
isolated abandoned-file cleanup, preference migration, baseline score preservation, and failure
without fallback. Log: `/tmp/dee26-coreml-final-focused-tests.log`. The full Xcode test target
remains outside this validation for the dependency issues recorded above.

No app launch, native Settings interaction, live-history collection, or real-world engine quality
comparison was performed. The original single-batch prototype timings do not describe the new
batched production rebuild. See [model evidence](LAUNCHER-SUGGESTIONS-MODEL.md) for that limitation
and the remaining performance and quality measurements.


### Evidence gates and Debug inspector follow-up

Both engines now require enough retained history and candidate-specific support, distinct UTC dates,
reconstructed neighbor agreement, and a close enough matching example. Defaults are 30 examples,
three supporting neighbors, two dates, 60% agreement, squared distance at most 2.0, and 15 neighbors.
The 60% agreement default allows at most one candidate. These defaults have not been validated
against real user habits; abstention is not an accuracy guarantee.

Debug builds expose runtime tuning and a native inspector. The inspector includes editable controls,
frozen replay, a side-by-side engine comparison, complete score adjustments, failed gates,
reconstructed neighbors, qualified history, preparation and inference timing, cache reuse, and the
actual loaded neighbor parameter. Replay uses a separate model and does not enter learning or
impression paths. Release ignores saved Debug overrides and compiles out the inspector and its
frozen history controller.

The final isolated beta runner passed **47 tests across six suites** with no warnings or errors.
The Debug-only tuning and replay tests ran, including persistence, clamping, restored defaults,
frozen input, unchanged serialized learning, and reset racing replay. Core ML tests verify changed
votes when k changes, actual parameter values, cache reuse, empty history, and per-call diagnostics.
Log: `/tmp/dee26-evidence-final-focused-tests.log`.

The focused unsigned Debug build passed using Xcode-beta and the same scheme and derived-data path
as the Core ML follow-up above. Log: `/tmp/dee26-evidence-debug-build.log`.

The unsigned Release build also passed with Xcode-beta, `-configuration Release`, and
`-derivedDataPath /tmp/DeeDock-DEE26-evidence-release`. Log: `/tmp/dee26-evidence-release-build.log`.
Binary string inspection found the inspector/controller type names and Debug preference key in
Debug and absent in Release, consistent with the source guards. Release emitted existing unused
result/token warnings in unrelated badge and Launcher code plus the App Intents metadata warning.
The catalog preserves every existing entry; all 86 additions across these Core ML follow-ups have
translator comments and packaged English and German values. Project plist and diff checks passed.

No app launch, automated visual test, native inspector interaction, or real-history quality evaluation
was performed. Hands-on acceptance should exercise tuning inside the inspector, replay and capture
latest request, translated layouts, keyboard/VoiceOver access, and privacy actions while replaying.


### Synthetic Debug inspector follow-up

Checkpoint `03538a9` records the preceding Core ML, evidence-gate, and inspector implementation.
The subsequent synthetic mode adds six deterministic scenarios, independent strength/noise controls,
a seeded generator, simulated time, and chronological playback over 60 future outcomes.
It uses fictional app identifiers in an isolated in-memory session and works without enabling activity
collection. Replay and playback do not touch the live recorder, impressions, consent, or history repository.

All **61 focused tests across seven suites passed** using Xcode-beta, with no warnings or errors.
Coverage includes all six scenarios, deterministic identities, bounded chronological records, outcome/input
separation, off-consent replay with unchanged real history bytes, label-neutral distance ties, delayed outcome
learning, preserved event spacing after clock advancement, drift metrics, and reset/source-change/cancellation.
A complete 60-step run finished with 60 attempts per engine and zero model failures. Its last snapshot contained
only the 59 previously revealed outcomes, proving the final target was not supplied as training input.
Log: `/tmp/dee26-synthetic-final-focused-tests.log`.

Unsigned Debug and Release builds both passed with Xcode-beta using the existing DeeDock scheme.
Logs: `/tmp/dee26-synthetic-debug-build.log` and `/tmp/dee26-synthetic-release-build.log`.
Debug derived data: `/tmp/DeeDock-DEE26-CoreML-build`. Release derived data: `/tmp/DeeDock-DEE26-evidence-release`.
Release retained the previously recorded unrelated unused-result/token warnings and App Intents metadata warning.
Binary inspection found the synthetic generator, session, and controls in Debug and absent in Release.
All 45 added catalog keys have translator comments and packaged English/German values; existing entries
are unchanged. Project plist and diff checks passed.

No app launch or native visual/interaction acceptance was performed. Hands-on acceptance remains for source
switching, generation, seeded reproduction, tuning during inspection, Stop/resume, date controls, translated
layouts, and accessibility. Synthetic coverage and hit rates do not establish real-history quality.


### Core ML default and developer-only settings

Core ML is now the default engine. The engine picker, engine mutation API, override loading,
tuning controls, inspector, and synthetic tools are guarded by `#if DEBUG`. Release ignores
Debug override preferences. Legacy engine values in shared consent preferences are ignored,
while enable/pause, exclusions, and feedback preferences remain intact. Explicit Debug engine
choices use the separate `launcher.suggestions.debugEngine.v1` key.

The focused runner passed **61 tests across seven suites**, including both missing and legacy
baseline preference migration, explicit Debug baseline persistence, and unchanged consent bytes.
Log: `/tmp/dee26-dev-only-final-focused-tests.log`. The Debug build passed with Xcode-beta;
log: `/tmp/dee26-default-debug-build.log`. Source guards provide the developer-only acceptance
evidence requested for this final change. Native interaction remains unverified.

Recorded on 2026-09-02 with macOS 27.0 (26A5425a) and Xcode 27.0 (27A5252f). Earlier sections retain historical observations; the final section records the current folder-stack slice.

## Compilation

The focused Debug app build succeeded. The shared scheme's test build also succeeded, including the unhosted `DeeDockTests` target. No test cases were executed and no automated visual suite was run.

Commands used:

```sh
xcodebuild -project DeeDock.xcodeproj -scheme DeeDock \
  -configuration Debug -destination 'platform=macOS' \
  -derivedDataPath /tmp/DeeDock-build build

xcodebuild -project DeeDock.xcodeproj -scheme DeeDock \
  -configuration Debug -destination 'platform=macOS' \
  -derivedDataPath /tmp/DeeDock-build build-for-testing
```

The initial command-sandbox build failed because Xcode's Swift macro helper produced malformed responses. Building outside that command sandbox succeeded; this did not disable the app's App Sandbox. App sandbox and signing settings remain enabled and unchanged.

Local artifacts are at `/tmp/DeeDock-build/Build/Products/Debug/DeeDock.app`; build logs are `/tmp/DeeDock-build.log` and `/tmp/DeeDock-test-build.log`. These temporary artifacts are not release packages.

## Interactive observations

- DeeDock opened as a native panel with real app icons, running dots, a material background, a favorites separator, and hover labels. Captured states included magnified and resting icons.
- The accessibility tree exposed app names, running/not-running values, and Keep in Dock/Remove from Dock actions.
- A running app's context menu exposed Open and Keep in Dock.
- Ghostty was pinned, observed in favorites after quitting and reopening DeeDock, and then unpinned to restore its original running-only status.
- Clicking the Calendar favorite launched it and changed the running state. Calendar was closed again, and DeeDock subsequently returned its indicator to Not running.
- Focus Dock appeared in the native app menu. Choosing it displayed a focus ring and Finder label; Right moved the ring and label to Safari. Return and Escape paths were exercised, but return-to-previous-app focus was not independently established.
- Quit DeeDock and reopening were exercised during the build/inspection cycle.

These observations establish the specific behaviors above, not complete visual or interaction parity with the system Dock. The UI inspection tool may raise/activate its target, so it cannot by itself prove that normal pointer interaction preserves the foreground app.

## Remaining hands-on acceptance

- With a text field active in another app, move across DeeDock and its transparent margins. Confirm hover never steals keyboard focus and clicks in unused margins reach the underlying app. Repeat while apps join or leave the dock.
- Use Focus Dock, arrows, Return, and Escape; confirm the intended application becomes active and Escape restores the previous application. Check activation with minimized, hidden, and windowless applications.
- Check horizontal overflow and keyboard scrolling with enough running apps to exceed the display width.
- Compare glass, shadows, icon movement, label placement, and click targets against the macOS Dock on light and dark desktop content.
- Exercise VoiceOver, Reduce Motion, and Reduce Transparency. The implementation includes these behaviors; system settings were not changed during inspection.
- Reconfigure/unplug/reconnect displays, including displays with negative origins and different scaling. Confirm each enabled logical display keeps its own configured dock within its usable frame, as implemented in slice 2.
- Exercise normal Spaces, full-screen apps, Mission Control, and sleep/wake. The panel joins normal desktop Spaces; it does not request full-screen auxiliary overlay behavior. Exact OS behavior still needs hands-on acceptance.
- Exercise unavailable favorite apps and failed launches. Check the visible error message, dismissal, and removal of missing favorites.
- Confirm idle resource use and smoothness with Instruments before making performance claims; verify complete observer/panel teardown under repeated lifecycle changes.

## Boundaries

The app uses public AppKit/SwiftUI APIs and local preferences. It does not modify system Dock preferences, grant permissions, install a login item, reserve desktop work area, or manage other apps' windows through Accessibility APIs. Application-icon clicks use AppKit's app-wide hide request when the selected app is foreground; reopening and minimized-window behavior remain delegated to Launch Services and the target app. Exact system Dock parity is not promised.

Placement uses the primary display's `visibleFrame`. When the system Dock auto-hides, macOS may not reserve space for it, so its temporary reveal can overlap DeeDock. Avoiding that overlap, persistent per-monitor choices, auto-hide, activation zones, drag reordering, and the wider configuration roadmap remain later slices.

## Copy and localization update

The app actions now read **Pin** and **Unpin**. All app-owned UI copy is managed in `DeeDock/Resources/Localizable.xcstrings`, including conditional accessibility labels and interpolated errors. The catalog contains English values and translator comments; other languages have not been added. Application names and underlying system error descriptions still come from macOS.

The focused Debug app build succeeded with derived data at `/tmp/DeeDock-localized-build`. The compiled English strings resource was inspected and contains all 16 catalog entries, including correctly emitted positional placeholders. No tests or automated visual checks were run for this update; animation behavior was not changed.

## Organization and preview refactor

App composition, models, persistence, workspace operations, observable state, native windowing, and SwiftUI components now live in focused files and folders. Shared interfaces have Swift documentation comments, with critical invariants documented at coordinate conversion, stable magnification, focus reentrancy, cancellation, and persistence boundaries. Existing placement, animation constants, ordering, storage keys, and launch behavior are retained.

Xcode MCP `BuildProject(buildForTesting: true)` succeeded on 2026-09-02 for the DeeDock scheme, compiling the app, Debug preview declarations, and the unhosted test target against the four extracted shared sources. The build log confirms compilation and linking of `DeeDockTests`; no tests were executed. The final successful build log is `/var/folders/q5/16skxm0d1rlgnyf53r13c1rm0000gn/T/ActionArtifacts/default/BuildProject/BuildProject-Log-20260902-191904.txt` (temporary local artifact).

Preview fixtures are deterministic and use inert actions. Preview rendering, automated visual checks, and runtime interaction were not exercised for this refactor. Prior interactive observations above describe the earlier build; the remaining hands-on acceptance still applies.

## Fixed-height magnification surface

The glass now keeps its resting height during pointer magnification. Icons remain anchored at the bottom and can extend above the glass within the existing panel envelope. Label placement clears the enlarged icon. Native pointer handling includes each exposed app-button frame, clipped to the viewport, while leaving unused transparent margins available to the underlying app.

A focused `xcodebuild` Debug `build-for-testing` for the DeeDock scheme succeeded with derived data at `/tmp/DeeDock-magnification-build`; Xcode MCP was unavailable because its transport was closed. The log is `/tmp/DeeDock-magnification-build.log`. The only build warnings reported skipped App Intents metadata extraction because these targets do not depend on AppIntents. The new geometry regression test compiled but was not executed, and the magnified-state preview was not rendered.

Hands-on acceptance still needs to confirm constant glass height while moving between icons, labels above enlarged icons, clicking the exposed icon area, and click passthrough in empty space above the glass, including during horizontal scrolling. No runtime or automated visual acceptance was performed for this change.

## Position and appearance settings slice

Native Settings now exposes icon size, maximum magnification, alignment, horizontal offset, bottom distance, and usable-desktop/screen-edge positioning. Usable desktop remains the default. Valid edits save immediately, display fitting preserves requested preferences, and Restore Defaults leaves pins untouched. Invalid saved settings use defaults without overwriting the saved bytes until an explicit reset.

The focused Debug app and test-target compilation succeeded using `xcodebuild ... build-for-testing`, with derived data at `/tmp/DeeDock-settings-build` and log `/tmp/DeeDock-settings-build.log`. Xcode MCP remained unavailable (transport closed), so the command-line build was used. Only skipped App Intents metadata extraction warnings were reported. No tests were executed, no previews were rendered, and no automated visual checks were run.

New tests cover settings defaults, numeric validation/normalization, persistence and reset without changing pins, unreadable settings preservation, both placement references with negative origins, alignment/offset clamping, overflow, and the maximum magnification envelope with fixed glass height. Settings and maximum-size dock previews use isolated state and do not read or write real preferences.

Runtime acceptance remains unexercised for this slice: opening/reopening the same Settings window through both menus and the ⌘, shortcut, live sliders and numeric entry (including locale decimal separators), reset while editing, persistence after restart, focus preservation, screen-edge placement, labels and click targets at maximum size, Reduce Motion/Transparency, keyboard/VoiceOver use, and display changes/wake. Build success does not establish native feel or runtime acceptance. Implementation stops here for review; multiple docks have not been started.


## Slice 2: one dock per monitor

Implemented after the committed Settings redesign (`3a3114f`), preserving its sidebar artwork, search, pane transitions, cards, sliders, numeric fields, and inline previews. Added display scope, visibility controls, individual inheritance actions, and remembered disconnected displays. All new production copy is in `Localizable.xcstrings`; previews use deterministic in-memory display fixtures.

### Implementation contracts

- One shared catalog owns workspace observation, running order, icon caching, and duplicate-suppressed launches. Each panel owns its own render store, hover, scrolling, selection, hit regions, effective geometry, and launch-error feedback. Cache pruning uses all active docks.
- A coordinator owns global pointer monitors and reconciles enabled logical desktop surfaces. Existing panels are reused on arrangement, geometry, and settings changes. Disabled/disconnected panels are stopped and released. Only one panel can own keyboard focus; removal restores the previous application when available.
- ColorSync UUIDs identify persistent profiles. Primary-first discovery preserves legacy pins and seeds new displays once from current primary pins, including an intentionally empty list. Changing the primary display does not transfer profiles.
- Mirroring uses the source profile for one panel and preserves follower profiles. Duplicate/missing UUIDs become session-local identities, with a Settings warning and no saved-profile replacement.
- Shared defaults retain the original settings key. Metadata and each display's pins have separate keys; original pins remain intact. An initial-primary marker makes interrupted migration retryable. Malformed data produces localized errors and blocks affected writes rather than replacing saved bytes.
- Per-setting overrides inherit independently. Resetting shared defaults does not clear overrides, visibility, or pins; Use Defaults on a display clears only its overrides. All docks may be disabled while Settings and Quit remain available.
- Panel removal invalidates its completion token without cancelling a shared launch. Application shutdown removes observers and monitors, closes panels, and cancels launch tasks. Cancellation cannot undo a request already submitted to Launch Services.

### Compilation and authored coverage

The focused Debug app and unhosted test target compiled successfully with Xcode 27 on 2026-09-02:

```sh
xcodebuild -project DeeDock.xcodeproj -scheme DeeDock \
  -configuration Debug -destination 'platform=macOS' \
  -derivedDataPath /tmp/DeeDock-displays-build build-for-testing
```

Result: **TEST BUILD SUCCEEDED**. Log: `/tmp/DeeDock-displays-build.log`. Xcode MCP was attempted but its transport was closed, so the focused command-line fallback was used. Only skipped App Intents metadata extraction warnings were reported. The existing Swift language mode, signing, sandbox, deployment target, and dependencies are unchanged.

Added tests cover legacy migration, preserved empty lists, primary-first/one-time seeding, independent pins, primary reassignment, inheritance and explicit-equal overrides, resets preserving visibility and pins, offline profile edits, interrupted migration, corrupt-byte preservation, session-only identity, mirrored/disabled display selection, pointer/fallback focus routing, stale panel completions, shared launch suppression, and shutdown cancellation. Existing geometry coverage remains for negative origins, display fitting, overflow, and fixed-height magnification. The tests use isolated preferences and a controlled application service; they do not launch real applications.

**No test cases were executed. No previews were rendered, no automated visual checks were run, and no hands-on app acceptance was performed for slice 2.** Compilation establishes neither passing assertions nor native interaction quality. Native panel reconciliation, monitor teardown, and actual focus restoration still require runtime checks beyond the policy/session tests.

### Remaining hands-on acceptance for the current build

- Show simultaneous docks on displays with different scaling and negative origins; confirm placement uses each display's current frame and usable frame.
- Hover, magnify, scroll, and select independently. Confirm fixed glass height, exposed-icon clicks, labels, transparent click passthrough, keyboard overflow access, and no foreground-app activation from hover.
- Pin/unpin locally, including an empty primary list before attaching a new monitor. Restart and reconnect to confirm independent persistence and one-time seeding.
- Change shared defaults and individual overrides; confirm untouched controls follow defaults and individual/all override resets preserve visibility and pins. Edit a remembered disconnected display and reconnect it.
- Disable every dock and recover through Settings. Exercise Focus Dock under the pointer and its fallback order. Disable or unplug the keyboard-focused dock and verify restoration to the previous app.
- Change primary display, rearrange, disconnect/reconnect, and enable/disable mirroring. Verify source-only rendering and follower profile restoration. Where hardware permits, exercise missing/duplicate display identity and its session-only warning.
- Launch from one dock while interacting with another; verify duplicate suppression and failure placement. Disconnect the initiating display before completion and confirm no stale UI or disruption elsewhere.
- Check light/dark appearance, Reduce Motion/Transparency, VoiceOver, keyboard-only Settings, normal Spaces, full-screen apps, Mission Control, and sleep/wake.
- Quit with multiple panels and with a pending launch; verify all panel/monitor/observer resources are released. Measure performance separately before claiming idle-use or frame-rate results.

Public display UUIDs can be unavailable or ambiguous for some hardware/virtual-display configurations; this is reported rather than guessed from a name or screen position. DeeDock does not reserve desktop work area or modify the system Dock. Screen-edge positioning or a transient system-Dock reveal may overlap it. Actual mirroring/Spaces behavior remains subject to macOS and hardware acceptance.

Changes are left uncommitted for review. Slice 2 stops here; auto-hide, activation zones, pin-management screens, profile deletion, and release work remain outside scope.


## Slice 3: auto-hide, activation zones, and ten animation styles

Implemented on 2026-09-03, preserving the existing Settings design and display-profile behavior. Automatically hide defaults to off. Shared defaults and individual display overrides now include activation location/width/height/offset, reveal and hide delays, animation style, and duration. Numeric controls preserve whole-point and 0.05-second precision. Missing behavior data in older settings receives defaults; malformed present data still reports an error without replacing saved bytes.

### Implemented behavior and ownership

- Each panel owns a visibility state machine, monotonic scheduling, and cancellable animation/deadline tokens. Pointer movement does not restart dwell deadlines. Native deadlines resample the actual pointer before applying a delayed action, and fresh input can cancel an expired but undelivered deadline. Settled idle docks schedule no visibility work.
- Activation can follow the resting glass bottom or the physical screen bottom. Dock-width or custom zones are centered on the resting dock with an independent horizontal offset and clamped to the display. A click-through connecting area retains the revealed dock while the pointer travels upward to it.
- Mouse interaction, the owning context menu, explicit keyboard focus, accessibility focus, and a visible error hold the dock open. Context menus use a scoped AppKit bridge with native open/close callbacks. Pending application launches do not hold visibility; errors appear and hold only on the initiating dock.
- Focus Dock reveals immediately. Fully hidden content is excluded from hit testing and accessibility. Scroll/application state persists across hiding, while pointer magnification resets. Disabling, disconnecting, wake/Spaces/display changes, and quitting invalidate stale work as appropriate; shared launch ownership remains unchanged.
- Ten styles use semantic storage identifiers: Glide & Seek, Slip Away, Ghost Mode, Up, Up & Away, Exit Stage Left, Right on Cue, Mini Me, Curtain Call, Squeeze Play, and Boing Voyage. They are grouped into Smooth Operators, Taking the Scenic Route, and A Little Drama. Style selection is static; explicit Play Preview animates an inert sample.
- Animation samples provide scale, translation, opacity, and masks to both SwiftUI presentation and native hit handling. A fixed native window envelope accommodates movement, clips at display boundaries, and preserves fixed glass height during magnification. Reversal begins at current progress. Reduce Motion uses a fade capped at 0.10 seconds; duration zero is instant.
- The deterministic diagram and ten-second Show Zone outline share production activation geometry. The outline is nonactivating and click-through, follows valid edits, and closes on selection/category change, actual Settings-window close, disappearance of its display, expiration, or shutdown. Preview leases reject stale expirations after replacement.
- All new production labels, group names, style names/subtitles, units, and help text are in Localizable.xcstrings. SwiftUI previews use in-memory settings and an explicit Reduce Motion fixture without changing system settings.

### Compilation and authored tests

Xcode MCP `BuildProject(buildForTesting: true, tabIdentifier: "windowtab-a2fQL021MS")` succeeded. The app and unhosted test target compiled; the test bundle was linked and signed. The final successful build log is:

`/var/folders/q5/16skxm0d1rlgnyf53r13c1rm0000gn/T/ActionArtifacts/default/BuildProject/BuildProject-Log-20260903-093540.txt`

The preceding full test compilation log is `BuildProject-Log-20260903-093155.txt` in the same temporary directory. New Swift actor-isolation diagnostics found during implementation were resolved. The remaining warnings only report skipped App Intents metadata extraction because the targets do not depend on AppIntents. Swift language mode, deployment target, signing, sandbox, and dependencies are unchanged.

New tests cover legacy decoding and corrupt-byte preservation; individual behavior inheritance and resets; all ten semantic style round trips; dimension/timing validation; screen/dock zone anchors; negative origins, clamping, overflow and magnification-independent zones; all animation endpoints, inverse transforms and masks; two-stage bounce; independent docks; dwell/hide cancellation; reversal continuity; interaction holds; immediate focus reveal; hidden content eligibility; zero-duration and Reduce Motion behavior; stale deadlines after geometry changes/teardown; and bounded preview leases. Scheduling tests use a manually advanced clock, not sleeping or live windows.

**No tests were executed. No app was launched for acceptance, no previews were rendered, and no automated visual checks were run.** Successful compilation does not establish passing assertions, native menu/focus behavior, animation smoothness, or Dock-like feel.

### Remaining hands-on acceptance

- Compare every style against its described motion at zero, default, and maximum duration. Exercise rapid pointer exits/returns during dwell, reveal, hide delay, and hiding, including interrupted bounce/wipe transitions. Check for jumps, clipping, input lag, and unintended clicks.
- Use both activation anchors with elevated docks, large offsets, custom widths/heights, overflow, different scaling, and negative screen origins. Confirm the invisible trigger and connecting area remain click-through, magnification stays stable, and transformed/masked click targets match visible content.
- Exercise right-click and Control-click menus from another active app. Keep a menu open beyond the hide delay, move outside the dock, select/cancel actions, and confirm the originating dock remains visible and does not activate DeeDock merely from hover.
- Exercise Focus Dock, arrows, Return, Escape, mouse-down holds, VoiceOver focus/actions, failed launches, and error dismissal. Confirm hiding removes accessibility elements and focus restoration still works when a dock is disabled or unplugged.
- Configure different displays independently; change Defaults and individual overrides, including controls matching the current default. Confirm resets preserve pins and visibility and hidden docks do not appear just because running apps or geometry refresh.
- Play Settings previews repeatedly, change styles during playback, close/reopen Settings, and use Show Zone while editing/switching displays or categories. Confirm the outline expires after ten seconds without capturing clicks or stealing focus.
- Exercise light/dark appearance, Reduce Motion/Transparency, multiple monitors, mirroring/unmirroring, primary-display changes, normal Spaces, full-screen apps, Mission Control, sleep/wake, and clean quitting during a transition/menu/preview/launch.

These native scenarios remain unexercised for this build. Display-edge activation can also reveal the system Dock; DeeDock neither changes its preferences nor reserves desktop work area. Window-overlap detection, pressure gestures, broader drag behavior, and performance guarantees are outside this slice. No new permissions or machine settings were requested or changed.

## Application icon show/hide toggle

Ordinary app-icon clicks now check the live foreground application. A matching foreground app receives AppKit's app-wide hide request. A closed, background, or hidden app keeps the existing `NSWorkspace.openApplication` path, which launches or activates without creating a second instance. Bundle identity takes priority so moving a pinned application does not break the match; bundle-less references fall back to their standardized application URL.

The primary icon action is separate from explicit Open. Context-menu Open, Focus Dock Return, file opening, and drag spring-loading never hide an app. All display docks still share duplicate suppression, cancellation, and error ownership through `ApplicationCatalog`. A rejected hide request produces localized feedback on the initiating dock. The sandbox and entitlements are unchanged, and the feature does not use Accessibility APIs or inspect individual windows.

The focused Debug app build and a subsequent `build-for-testing` compilation succeeded with derived data at `/tmp/DeeDock-show-hide-build`. The initial `build-for-testing` attempt exposed the scheme's missing test-target dependency and stopped before app compilation; building the app first allowed the same test-source compilation to succeed. Xcode still reports that `DeeDockTests` is missing its discovered dependency on `DeeDock`.

No tests were executed. The app was not launched, no previews were rendered, and no automated visual checks ran. Hands-on acceptance still needs to confirm foreground hide, hidden-app restoration, background activation, closed-app launch, multi-window app-wide hiding, multiple Spaces, full-screen apps, and rapid repeated clicks.

Implementation changes are left uncommitted for review. Pause after slice 3; further roadmap work requires a new request.

## App organization slice 1: drag-and-drop

Implemented on 2026-09-03 after the user selected and approved the app-organization plan. Includes per-display pin reordering, running-to-pinned insertion, multiple Finder application imports, copying pins between displays, and deliberate drag-out-to-unpin. Cross-display copying was explicitly included during planning. No later placement or appearance features were started.

### Behavior and implementation

- Native AppKit source tracking distinguishes a click from movement beyond 5 logical points. Internal pasteboards expose an opaque session token rather than file URLs; the active coordinator resolves its source display and application identity. AppKit destination callbacks accept same-dock moves and cross-dock copies.
- Temporary render slots show insertion gaps without editing the store or preferences. Resting geometry drives insertion while magnification is settled; overflow autoscrolling runs only during active dragging, including over the running section when necessary to reach off-screen pins.
- Successful pin edits use one save. Existing identities are relocated, incoming duplicates are removed, and cross-display copies preserve source pins. Failed writes retain saved state and show the existing error UI on the affected dock.
- Drag-out unpinning requires an explicit release, a pinned source, at least 64 points beyond its resting visible bounds, and no destination dock under the pointer. Cancellation and accepted destination drops take priority. AppKit failure alone never authorizes removal; late source callbacks must match the active native session.
- Finder batches are validated off the main actor before any pin commit. Non-apps, inaccessible bundles, mixed batches, and DeeDock itself are rejected. Worker cancellation and session tokens prevent late imports from changing replacement sessions. The existing pointer policy reveals hidden docks; native destination entry validates the payload after reveal, avoiding stale pasteboard reads during unrelated mouse drags.
- Source/destination holds integrate with auto-hide; normal visibility resumes after completion. Conflicting profile edits, display/placement changes, sleep, Space transitions, removal, and shutdown invalidate drag state. Temporary event monitors, import/cleanup tasks, and scrolling timers have explicit teardown.
- `ApplicationReference` adds optional bookmark data while preserving older pin decoding and stable identities. Scoped resource leases cover metadata, icons, and asynchronous launches. The app retains its sandbox and read-only user-selected-files setting and adds `com.apple.security.files.bookmarks.app-scope`; signing mode, language mode, deployment target, and dependencies are unchanged.
- Move Left/Right are available in native menus, VoiceOver actions, and Option–Left/Right during Focus Dock. Pin on Display lists other connected enabled docks, appends absent pins, and preserves existing destination positions. All app-owned copy uses the string catalog. Insertion, empty-dock, rejection, and removal feedback have inert previews.

### Compilation and authored coverage

The focused app and unhosted test target are compiled with:

```sh
xcodebuild -project DeeDock.xcodeproj -scheme DeeDock \
  -configuration Debug -destination 'platform=macOS' \
  -derivedDataPath /tmp/DeeDock-drag-build build-for-testing
```

Result: **TEST BUILD SUCCEEDED**. Build log: `/tmp/DeeDock-drag-build.log`. The only reported build warning was skipped App Intents metadata extraction because these targets do not depend on AppIntents.

A subsequent normal Debug app build using the same command with `build` instead of `build-for-testing` also returned **BUILD SUCCEEDED**; log: `/tmp/DeeDock-drag-app-build.log`. Its signed entitlements were inspected: App Sandbox, read-only user-selected files, app-scoped bookmarks, and the normal Debug `get-task-allow` entitlement. Xcode's build-for-testing artifact adds temporary testing permissions; that artifact must not be used as evidence of normal sandbox restrictions.

The string catalog parses with `jq empty`, the entitlement file passes `plutil -lint`, and `git diff --check` is clean. These are static checks, not runtime sandbox or native-interaction acceptance.

Added Swift Testing cases cover both reorder directions and boundaries, ordered batch insertion and duplicates, preserved bookmark metadata, transient gap identities, cross-display pin independence, running state after unpinning, explicit-release/cancel/committed-drop precedence, the removal threshold, scrolling coordinates, invalid Finder batches, bookmark failures and backward-compatible decoding, corrupt-byte preservation, stale session completion, and visibility-hold release/teardown. Tests use isolated stores and inert application services; importer fixtures use temporary bundles and injected bookmark data rather than launching apps or granting access.

**No test cases were executed. No app was launched, no previews were rendered, and no automated visual checks or hands-on acceptance were performed.**

### Required hands-on acceptance

- Verify native click-versus-drag behavior and context clicks without foreground-focus changes. Exercise Escape both before and after the drag threshold, outside release, and rejection over another dock; confirm cancelled drags never unpin.
- Reorder first/last pins, pin a running app, populate an empty dock, import multiple apps, and repeat imports containing existing pins. Verify insertion feedback and saved order after restart.
- Import an application from a user-selected restricted folder and restart DeeDock. Verify metadata, icon, and launch access from the stored bookmark, then exercise a moved or unavailable app.
- Exercise magnification settling, gap motion, Reduce Motion/Transparency, maximum sizes, horizontal overflow and edge scrolling in both directions, and transparent-margin click passthrough.
- Copy between displays with negative origins and different scaling. Test existing destination pins, rejected/disabled destinations, disconnects during dragging, conflicting settings/pin edits, sleep/wake, Spaces, and quitting mid-drag.
- Drag from Finder toward hidden activation zones at configured delays, including a stationary pointer during reveal, and verify destination holds and cleanup after successful, rejected, and cancelled sessions. Native AppKit tracking-loop delivery and foreground-app focus require runtime verification.
- Exercise native menu moves, Option-arrow reordering, VoiceOver move/copy actions, boundary-disabled actions, selection retention, and destination-specific save errors.

These checks are still pending. Compilation establishes neither drag-event delivery nor native interaction quality. The changes stop here for review and remain uncommitted.

## Settings display identification

Added an automatic, static accent outline and localized “Editing this display” badge naming the selected physical monitor. The marker appears only while the Settings window is active and more than one connected desktop surface exists. It follows display-profile selection and remains across Appearance, Position, and Behavior. Disabled docks are still identifiable; Defaults, disconnected profiles, and mirrored followers do not receive a marker.

The overlay uses a nonactivating AppKit panel with click-through content and no keyboard/main-window eligibility or accessibility focus target. Its frame uses the selected display’s full frame in logical points, including negative origins, and the badge sits below the visible-frame top inset. SwiftUI follows Reduce Transparency; no animation is used. Settings window/app notifications handle closing, reopening a retained window, focus changes, minimization, and app hiding. Display snapshots refresh placement and connectivity, and quitting explicitly closes the panel. Preview fixtures create no native overlays or preference changes.

The focused Debug app build (`xcodebuild -project DeeDock.xcodeproj -scheme DeeDock -configuration Debug -destination 'platform=macOS' -derivedDataPath /tmp/DeeDock-drag-build build`) succeeded. Log: `/tmp/DeeDock-display-indicator-build.log`. The only build warning was skipped App Intents metadata extraction. The string catalog parses and the diff passes whitespace checks.

No tests, automated visual checks, app launches, or hands-on acceptance were performed for this change. Remaining acceptance: identify both monitors while switching profiles/categories; select Defaults and disconnected profiles; disable a dock; close/reopen/minimize Settings and switch apps; rearrange/unplug displays; check negative origins, scaling, notch/menu-bar placement, mirroring, full-screen Spaces, contrast, Reduce Transparency, and click/focus passthrough. Full-screen auxiliary participation is requested through a public AppKit API; actual Spaces behavior remains unverified.

## Feature 2: Left and right edge placement

Implemented on 2026-09-03 against `13adfdc`, including the user's committed item spacing, glass padding, and source-display Settings changes.

### Behavior and compatibility

- Defaults and display profiles support Bottom, Left, and Right. Each edge uses one shared alignment, offset, and edge distance. Positive offsets move right below and down beside the display. Pins keep their order; both side docks read top to bottom.
- `DockEdge` maps canonical dock geometry into physical top-left content coordinates. Placement converts those rectangles into AppKit screen coordinates. Icons, selection markers, running dots, separators, labels, scrolling, drag insertion, and native hit testing use the selected edge. Icons remain upright and magnify inward while glass thickness stays fixed.
- Activation length follows the dock axis; depth extends inward from the glass or selected screen edge. The Settings diagrams and Show Zone overlay use production geometry. Directional animation offsets, anchors, and masks use the same transformation as native input. Side-specific names and descriptions match their direction.
- Up/Down and Option-Up/Down navigate and reorder side docks. Menus and VoiceOver expose Move Up and Move Down. Cross-display copies support every source/destination edge pair. Finder imports, duplicate handling, bookmark access, and the 5-point drag and 64-point unpin thresholds remain in place. Transparent source-label space holds visibility without extending the unpin threshold; another dock still protects a rejected destination. Animated portions outside the visible mask cannot accept insertion.
- Edge changes clear obsolete hit regions, cancel active drag/import work through the existing owner, and invalidate visibility deadlines. Keyboard selection stays in the store. Horizontal/vertical changes recreate scrolling presentation and reveal the selected app when keyboard-focused; left/right changes keep scroll position. A geometry change alone does not reveal a hidden dock.
- Internal position and activation names now describe axes rather than bottom-only dimensions. Explicit Codable mappings preserve existing field names, alignment raw values, animation identifiers, and preferences keys. Missing edge defaults to bottom in shared settings and inheritance in display overrides. Unknown or null edge values refuse loading without replacing saved data.
- UI copy remains in the string catalog. Added inert previews cover both sides, magnification, long labels, overflow, empty content, insertion feedback, errors, and reduced-motion/transparency appearances. No preview launches apps or changes real preferences.

### Compilation and authored coverage

The focused Debug app build and the unhosted test-target build use the existing DeeDock scheme:

```sh
xcodebuild -project DeeDock.xcodeproj -scheme DeeDock \
  -configuration Debug -destination 'platform=macOS' \
  -derivedDataPath /tmp/DeeDock-edge-build build

xcodebuild -project DeeDock.xcodeproj -scheme DeeDock \
  -configuration Debug -destination 'platform=macOS' \
  -derivedDataPath /tmp/DeeDock-edge-build build-for-testing
```

Final results: **BUILD SUCCEEDED** for the app and **TEST BUILD SUCCEEDED** for the app plus test target. Logs are `/tmp/DeeDock-edge-app-build.log` and `/tmp/DeeDock-edge-test-build.log`. The normal final app build reported no warnings. The test build reported only skipped App Intents metadata extraction because the targets do not depend on AppIntents.

The initial sandboxed build could not run Swift macro plugins; subsequent builds ran outside that sandbox. This does not change the app's App Sandbox setting. The string catalog passes `jq empty`, the Xcode project passes `plutil -lint`, and `git diff --check` is clean.

New Swift Testing coverage checks legacy field compatibility, edge round trips, malformed-byte preservation, individual inheritance and resets, pin preservation, all edge alignments and reference frames, signed offsets, negative origins, clamping, overflow, fixed glass thickness, inward magnification, coordinate inverses, activation boundaries, all ten oriented animation masks, reduced-motion samples, vertical insertion/autoscroll, all nine cross-edge copy pairs, selected-app retention, keyboard direction mapping, and stale visibility callbacks. Existing model tests use the renamed interfaces. The test target explicitly includes the shared edge model.

**No tests were executed. No app was launched, previews rendered, or automated visual checks performed.** Compilation does not establish passing assertions, native event delivery, animation quality, or Dock-like feel.

### Remaining hands-on acceptance

- Place docks on different edges across multiple monitors. Check top/center/bottom alignment, positive/negative offsets, zero and maximum distance, usable-desktop versus screen-edge references, negative display origins, scaling, and display unplug/reconnect.
- Compare bottom placement with the committed baseline. On both sides, check upright icons and labels, outer running/selection markers, inward magnification, fixed glass thickness, readable errors, empty docks, and transparent-margin click passthrough.
- Exercise vertical scrolling and autoscrolling, Finder batches, running-to-pinned insertion, all mixed-edge copy directions, deliberate outside unpinning, Escape, rejected destinations, and settings changes during a drag. Verify saved order after restart.
- Exercise Focus Dock, parallel and perpendicular arrows, Option-arrow moves, native context menus, VoiceOver actions, and error dismissal. Confirm pointer interaction does not steal foreground focus and selected apps stay visible after an axis change.
- Check both activation anchors, offsets, custom dimensions, elevated docks, and pointer travel through the connecting region. Play every animation on both sides, including reversal, zero duration, Reduce Motion, and Reduce Transparency. Verify Show Zone and Settings previews follow edge edits and close correctly.
- Check ordinary Spaces, full-screen apps, Mission Control, mirroring, sleep/wake, and quitting during a transition or drag. Existing native collection behavior is unchanged; actual OS behavior remains unverified for this feature.

Top placement, idle fading, background controls, and system Dock coexistence settings are outside this feature. No permissions, system Dock preferences, signing settings, language mode, deployment target, or dependencies were changed. Stop here for user review.

## Top placement and fixed usable-desktop reference

Added on 2026-09-03 after the Bottom/Left/Right checkpoint `b564d85` at the user's request.

Top is available in shared defaults and per-display edge overrides. It keeps horizontal ordering and keyboard controls, with upright icons, indicators above, and magnification, labels, and callouts below. The shared coordinate transformation also maps activation, insertion, scrolling, animation masks, native hit testing, and previews. Top and Bottom share a scrolling axis, so switching between them retains scroll position.

For Top, **Position relative to** displays **Usable desktop** and is disabled. A caption explains that this avoids overlapping the menu bar and notch. A shared model rule selects the effective reference for both placement and Settings diagrams without rewriting the stored reference or its inheritance. The reference override status and reset action are hidden while Top is selected; they return with the saved choice on another edge. Activation location remains independent, and its top-specific help explains that physical screen-edge activation can also reveal the menu bar.

Authored coverage now includes Top in edge persistence, geometry, animation, input, and cross-display copy cases. Added assertions cover the forced usable-desktop frame, unchanged encoded reference values, inherited and explicit display requests, and restoring those requests after switching edges. Inert previews cover Top with magnification, long labels, overflow, reduced appearance settings, insertion feedback, errors, empty content, and a disabled reference picker whose saved choice is Screen edge.

Compilation succeeded with the existing scheme and build configuration:

```sh
xcodebuild -project DeeDock.xcodeproj -scheme DeeDock \
  -configuration Debug -destination 'platform=macOS' \
  -derivedDataPath /tmp/DeeDock-edge-build build-for-testing

xcodebuild -project DeeDock.xcodeproj -scheme DeeDock \
  -configuration Debug -destination 'platform=macOS' \
  -derivedDataPath /tmp/DeeDock-edge-build build
```

Results: **TEST BUILD SUCCEEDED** and **BUILD SUCCEEDED**. Logs are `/tmp/DeeDock-top-test-build.log` and `/tmp/DeeDock-top-app-build.log`. Both reported only skipped App Intents metadata extraction. The string catalog parses and the diff passes whitespace checks. No signing, sandbox, language-mode, deployment-target, or dependency settings changed.

No tests were executed, app launched, or automated visual checks performed. Runtime acceptance remains pending for the disabled picker and subtitle, defaults and override restoration, menu-bar auto-hide, notched and unnotched displays, mixed-edge monitors, negative origins, display rearrangement, scrolling and drag destinations, native menus and focus, VoiceOver, all animations and activation zones, Spaces/full-screen behavior, and sleep/wake. The placement restriction uses the existing display visible frame supplied by macOS; compilation does not establish behavior when reserved system UI changes. Stop for review before committing this addition.

## Running indicator styles

Withdrawn Metal styles are recorded under [DEE-32](#dee-32-metal-running-indicators-withdrawn). The gallery below describes the earlier set.

Added on 2026-09-03 before the planned background and idle-fading work.

Appearance offers fifteen styles for running applications: Dot, Bar, Square, Neon, Aura, Target Lock, Orbit, Stardust, Power Badge, Glitch, Plasma, Hologram, Solar Flare, Prism, and Hidden. A responsive thumbnail gallery replaces the original four-option segmented picker. The choice persists in shared defaults and can be overridden or reset independently per display. Existing saved defaults without the field use Dot; absent display overrides inherit. Unknown style values fail decoding through the existing settings error handling. The Hidden value is an explicit choice, separate from an absent override.

Dot, Bar, and Square follow all four physical dock edges. Bars run along the edge. Neon frames the icon, Aura backlights it, Target Lock adds corner brackets, Orbit adds an arc and satellites, Stardust adds colored stars, Power Badge adds a lightning badge, and Glitch adds offset silhouettes and pixel strips. Icon decorations stay upright and inside the icon square. All effects are static, with no timers or continuous animation. Reduce Transparency replaces blurred backlighting with solid artwork. Keyboard selection and launch progress render above these decorations. Hidden preserves the reserved indicator strip, icon positions, and hit regions. Settings samples use the same marker view, with alternating running and inactive sample apps. New copy and search terms are in the string catalog.

The former `isSelected` button flag is now `isKeyboardSelected`. It marks navigation after choosing **Focus Dock**, not the foreground application or hover. Keyboard selection keeps its accent outline with every running-indicator style. The old selection bar no longer replaces the running marker, so selection and running state remain separate. Running-state accessibility text is unaffected by hiding the visual marker.

Validation used the focused Debug app build:

```sh
xcodebuild -project DeeDock.xcodeproj -scheme DeeDock \
  -configuration Debug -destination 'platform=macOS' \
  -derivedDataPath /tmp/DeeDock-indicators-build build
```

Result: **BUILD SUCCEEDED**, recorded in `/tmp/DeeDock-indicators-expanded-build.log`. The initial sandboxed attempt could not load Swift macro plugins; the successful build ran outside that sandbox. The only warning reported skipped App Intents metadata extraction because there is no AppIntents dependency. The string catalog parses and the diff passes whitespace checks.

No tests were executed, app launched, or automated visual checks performed. Inert gallery previews cover all fifteen styles, including side placement, dark appearance, and an explicit reduced-transparency variant. Existing button previews cover keyboard selection and launch progress. Hands-on acceptance remains pending for light and dark appearance, magnification, reduced transparency, Focus Dock navigation, display overrides and reset, persistence after restart, and mixed-edge monitors. Background visibility and idle fading remain outside this change.


### Four Metal indicator styles

Plasma, Hologram, Solar Flare, and Prism fill the four remaining cells at a five-column gallery width. The gallery remains adaptive at other widths. Each style uses a stitchable Metal color function on an icon-sized rectangle, with transparent space in the center and premultiplied alpha. Plasma draws electric filaments, Hologram draws a diffraction rim and scan lines, Solar Flare draws a rayed corona, and Prism draws a spectral octagonal bevel.

The shader functions use arithmetic without texture reads, layer sampling, particle simulation, timers, or a continuous animation loop. They redraw through the existing SwiftUI rendering lifecycle. Reduce Transparency changes translucent light to solid bands. All four remain static under Reduce Motion. These are implementation constraints, not measured GPU or battery results. Artwork stays inside the icon bounds and beneath keyboard focus and launch progress.

The bridge uses Apple's [SwiftUI colorEffect shader API](https://developer.apple.com/documentation/swiftui/view/coloreffect(_:isenabled:)), checked against the installed macOS SDK. The synchronized Xcode source group includes the Metal file without manual project edits. No frameworks, dependencies, deployment changes, or signing changes were added.

The focused Debug app build succeeded. `/tmp/DeeDock-indicators-metal-build.log` records both `CompileMetalFile` and `MetalLink`; the output app contains `Contents/Resources/default.metallib`. The only warning was the existing skipped App Intents metadata extraction. The string catalog parses and the diff passes whitespace checks. New inert previews show all four shaders on application icons at 32, 64, and 96 points; the gallery also has dark and reduced-transparency previews.

No tests, live visual checks, or GPU profiling were run. Remaining acceptance includes runtime shader resolution, visual contrast on real icons, all dock edges, magnification, hidden/revealed docks, focus and launch overlays, reduced transparency, display scaling, and GPU cost with multiple running apps across displays.


## Background controls and idle fading

Added on 2026-09-03 after the running-indicator work. Appearance now provides Show background, Background opacity, Fade when idle, Fade target, Idle opacity, Idle delay, Fade-out duration, and Restore duration. Every control supports independent display inheritance and reset. Background opacity snaps to 10% steps and idle opacity to 5% steps; idle delay snaps to 1-second steps and defaults to 3 seconds. Duration controls use 0.05-second steps. Existing saved settings receive the new defaults only when their keys are absent; malformed shared values and unknown targets retain the existing load-error handling. Explicit false and zero overrides remain distinct from inheritance.

Background visibility affects material, border, shadow, and separator without changing geometry. Idle fading can target all artwork, only the background, or only icons and running indicators. Opacity multiplies normal appearance. Labels, keyboard outlines, launch progress, and error feedback remain at full opacity. Native hit regions and accessibility availability do not depend on idle opacity, including at zero.

Each panel owns a cancellable idle deadline through the existing monotonic scheduler. Repeated pointer updates preserve the deadline. A fresh pointer sample and generation check precede fading. Pointer interaction, menus, dragging, keyboard focus, accessibility focus, and errors restore the dock. Only fully revealed docks schedule idle work; auto-hide transitions restore the idle multiplier immediately. Sleep suspends idle timing, display and Space refreshes reset it, and panel teardown cancels callbacks. Opacity animations have their own scope so magnification springs cannot override fade timing. There is no idle polling or continuous animation loop.

Reduce Motion makes restoration immediate and caps fade-out at 0.1 seconds. Reduce Transparency suppresses idle fading and makes an enabled background opaque. Both preserve stored preferences. Settings contains Normal and Idle samples plus cancellable playback using the configured delay and durations. Inert previews cover floating icons at zero opacity, side placement with background-only fading, dark appearance, reduced accessibility settings, and display overrides. Preview accessibility values are injected because the SDK environment properties are read-only.

### Validation

The focused Debug app build succeeded with the existing project and scheme:

```sh
xcodebuild -project DeeDock.xcodeproj -scheme DeeDock \
  -configuration Debug -destination 'platform=macOS' \
  -derivedDataPath /tmp/DeeDock-idle-build build
```

Result: **BUILD SUCCEEDED**, recorded in `/tmp/DeeDock-idle-build.log`. The initial sandboxed attempt could not access the installed Metal toolchain; the successful build ran outside the sandbox. The final build reported only skipped App Intents metadata extraction because there is no AppIntents dependency. The string catalog parses and the diff passes whitespace checks. No dependencies, entitlements, signing settings, language mode, deployment target, or system Dock preferences changed.

After the final default and step adjustments, the feature-only snapshot also passed the focused Debug app build. It used `/tmp/DeeDock-fade-delivery` as its source and `/tmp/DeeDock-fade-delivery-build` for derived data; `/tmp/DeeDock-fade-delivery-build.log` records **BUILD SUCCEEDED**. This confirms compilation without the separate uncommitted indicator and layout work.

No tests were authored or executed for this feature. No app was launched, previews rendered, or automated visual checks performed. Compilation does not establish native appearance or interaction acceptance.

Remaining hands-on acceptance:

- Check background off, zero opacity, and partial opacity on light and dark desktops, on all four edges and at different display scales. Confirm the glass shadow and separator disappear together and geometry stays stable.
- Check each fade target, percentage composition, every slider's steps and typed input, shared defaults, individual overrides, resets, and saved values after restart.
- Exercise zero and maximum delays and durations, pointer restoration at zero opacity, entering during a fade, rapid leave/re-enter, native context menus, mouse holds, dragging, keyboard focus, VoiceOver, and error dismissal. Confirm the first click still activates its app and hover does not steal focus.
- Combine fading with auto-hide and each reveal animation. Verify fresh full-opacity reveals, no stale deadlines after settings changes, independent displays, unplug/reconnect, sleep/wake, Spaces, full-screen apps, and quitting during a delay.
- Toggle Reduce Motion and Reduce Transparency while fading and during preview playback. Verify immediate restoration, opaque enabled backgrounds, hidden backgrounds staying hidden, preserved preferences, and preview cancellation on Settings navigation or closure.

The pre-existing running-indicator and layout edits remain in the working tree. The background and idle-fading feature is ready for delivery.


## Preserve native glass outside idle fading

On 2026-09-03, the user reported that lowering Background opacity made the dock lose its glass appearance. Source inspection confirmed that the setting applied alpha to the entire rendered glass effect. Apple's [public Glass configuration](https://developer.apple.com/documentation/swiftui/glass) and the installed SDK expose variants, tint, and interaction, but no independent material-opacity control. The reported visual degradation is consistent with whole-effect alpha; it was not reproduced in a live UI session here.

Removed the steady Background opacity slider. Enabled backgrounds now use native glass at full strength, regardless of the legacy stored opacity. The old value and display override remain encoded for compatibility; no preferences are rewritten. Show background still enables floating icons, and Reduce Transparency still selects an opaque native background. The live dock and Settings samples use the same calculation.

DockBackgroundView now bypasses the opacity modifier at full visibility and draws no material at zero. Its animatable opacity interpolates between those branches during intentional idle fading. Partial idle fading still reduces the rendered glass effect; selecting Icons and indicators only keeps the glass intact while dimming icons. This change does not claim independently adjustable glass transparency.

Validation: the focused Debug app build uses the existing DeeDock scheme and `/tmp/DeeDock-idle-build` derived data. Result: **BUILD SUCCEEDED**, recorded in `/tmp/DeeDock-glass-opacity-build.log`. The only warning was skipped App Intents metadata extraction. No tests, app launch, or automated visual checks were performed. Runtime acceptance remains required for native backdrop sampling after restoration, partial idle fading and reversal, saved legacy opacity values, background on/off, both accessibility settings, and Settings samples. Existing unrelated work remains intact.

## Per-dock app visibility and tooltip presets

Added on 2026-09-03. Behavior now provides five mutually exclusive visibility choices. One enum represents Show all, Hide running apps, Collapse running apps, Hide pinned apps, or Collapse pinned apps. Pinned apps retain their group while running. The catalog and saved pin lists remain complete.

Collapsed groups have a count-bearing section button, including when empty. Expansion is local to the panel session and resets on an effective visibility-policy change or panel recreation. App events, auto-hide, and geometry refreshes preserve it. Typed entry identities distinguish applications from section actions. Rendering, keyboard selection, hit regions, accessibility, and insertion geometry consume the same projected entries. Removed entries cannot re-register stale hit rectangles during an exit animation.

A valid drag dwelling on the pinned-group button for 0.5 seconds temporarily expands its pins. Completion or cancellation restores the prior state. Button drops append; expanded insertion positions map back to saved pin indices without counting the control. Completely hidden pins reject direct drops, while existing menu commands remain available. Native panel resizing and entry changes use a 0.18-second transition, with immediate changes under Reduce Motion.

Appearance includes eighteen bundled app-name presets plus Off. Each choice includes design, placement, hover delay, and entrance. The gallery and inert preview use the production renderer. Placements adapt to all four edges; labels are upright, width-limited, and clamped to the viewport. Before/after placements try the opposite direction before centering. Dock captions use the resting visible dock and a stable inward anchor independent of the hovered icon's magnification.

Each panel owns cancellable tooltip timing through the existing monotonic scheduler. Target changes, menus, dragging, hiding, error feedback, sleep, and teardown invalidate pending work. Keyboard labels bypass delays. Tooltips do not capture input, extend activation retention, or resize the panel when shown. Reduce Motion limits entrances to short fades; Reduce Transparency replaces material with opaque backgrounds. Settings playback also observes actual window closure because the Settings scene can retain its SwiftUI tree.

Both settings support shared defaults, explicit per-display overrides, remembered displays, individual resets, and existing reset-all behavior. Missing legacy keys use Show all and Classic. Explicit Show all and Off remain distinct from absent overrides. Unknown enum values retain existing load-error handling. All new app-owned copy uses generated string-catalog symbols and translator comments.

### Validation

The focused Debug app build and test-target compilation succeeded. Test sources were compiled with `build-for-testing`; **no test cases were executed**. Commands:

```sh
xcodebuild -project DeeDock.xcodeproj -scheme DeeDock \
  -configuration Debug -destination 'platform=macOS' \
  -derivedDataPath /tmp/DeeDock-sections-build build

xcodebuild -project DeeDock.xcodeproj -scheme DeeDock \
  -configuration Debug -destination 'platform=macOS' \
  -derivedDataPath /tmp/DeeDock-sections-build build-for-testing
```

Logs are `/tmp/DeeDock-sections-build.log` and `/tmp/DeeDock-sections-test-build.log`. The sandboxed attempt could not access the installed Metal toolchain. Builds outside that sandbox succeeded. The only remaining warning was skipped App Intents metadata extraction because the target has no AppIntents dependency.

Authored regression cases cover visibility membership, running and unavailable pins, empty groups, independent expansion, selection repair, stale hit-region rejection, drag dwell and cancellation, insertion mapping on all four edges, legacy settings, explicit overrides, remembered-display persistence, resets preserving pins, tooltip timing, keyboard labels, Off, placement fallback, and activation retention. New source dependencies are registered with the existing test target. The string catalog parses and the diff passes whitespace checks.

Inert previews cover the gallery, collapsed sections on every edge, expanded running apps, zero pins, long names, overflow, dark appearance, and reduced motion/transparency. No app was launched, no preview was rendered, and no automated visual checks were performed. Compilation does not establish passing assertions or native interaction quality.

### Remaining hands-on acceptance

- Exercise all visibility modes, empty groups, live launches/quits, pinning/unpinning, count updates, expansion, resizing, and overflow. Confirm focus and app order survive changes.
- Use pointer, Focus Dock, Return/Space, and VoiceOver with section buttons. Confirm hidden apps cannot receive clicks, keyboard selection, or accessibility focus.
- Drag from Finder and another dock onto collapsed pins, wait for expansion, insert at each boundary, cancel, and drop onto the button. Verify temporary expansion restores and hidden pins reject drops without unpinning the source.
- Inspect every tooltip preset against light and dark desktops, with long names, all four edges, magnification, scrolling, mixed scale factors, and negative display origins. Confirm dock-centered labels stay fixed and tooltip regions never capture clicks or extend hiding delays.
- Check rapid hover changes, pointer exit, menu tracking, errors, Reduce Motion/Transparency, and Settings preview cancellation on window close or navigation.
- Combine sections and tooltips with all auto-hide styles and idle fading. Check separate display overrides, disabled docks, restart/reconnect, Spaces, full-screen apps, and sleep/wake.

Existing uncommitted work is preserved. No signing, dependency, entitlement, language-mode, deployment-target, or system Dock preference changes were made. No files were staged or committed.

## Open files from DeeDock

Added on 2026-09-03. Available application icons accept existing files, document packages, and folders in either section. Validation checks the complete batch, preserves order and granted URLs, and removes duplicates. Application bundles still use pin import; mixed application and document batches are rejected. Web URLs, pasted content, and file promises are outside this slice. The receiving application decides which document types it supports.

The native drag coordinator owns payload validation and routes document targets through clipped icon geometry and the existing animation coordinate conversion. Metadata work runs outside pointer callbacks. Checking and rejected batches cannot be dropped. Document feedback uses an accent outline and localized target text without pin-insertion gaps. Either collapsed section temporarily expands after a 0.5-second document hover and restores its previous state when dragging ends. Completely hidden sections remain hidden.

Historical behavior, superseded for application icons by DEE-12: spring-loading used the AppKit destination protocol and system hover and Force Click preferences. Activation requests contained no documents. Actual drops and confirmed picker selections create independent catalog requests, including repeated batches while an app is launching. Temporary security-scope access remains owned through validation and handoff. Display removal invalidates its UI callbacks without discarding an accepted request; shutdown cancels owned tasks. Submitted OS operations cannot be rolled back, and a successful handoff does not establish that every document appeared in the receiving app.

Open Files… is available through app context menus, VoiceOver actions, and Command-O in Focus Dock. One app-owned native picker captures its original target, accepts multiple files and folders, and treats packages as items. Repeated commands bring that picker forward. The initiating dock remains visible until dismissal; removing it cancels the picker. Cancellation restores the originating dock selection or external application only while DeeDock still owns foreground focus. No document bookmarks, history, or preferences are stored.

### Validation status

The narrow Debug app build succeeded using the DeeDock scheme and `/tmp/DeeDock-documents-build` derived data. The log is `/tmp/DeeDock-documents-build.log`. The successful build required access to the installed Metal toolchain outside the sandbox and reported the existing skipped App Intents metadata extraction warning. Test sources also compiled with `build-for-testing` before the user authorized test execution.

Authored Swift Testing cases cover classification with temporary fixtures, mixed and invalid batches, order and duplicates, metadata refresh, balanced resource ownership, clipped targets on all four edges, non-destructive operation selection, temporary section expansion, spring target changes, activation without document delivery, repeated requests, stale callbacks, shutdown, display removal, and picker target capture and cancellation. Existing pinning and unpinning cases remain in the test target. These cases passed in the full test run recorded below. Inert previews cover checking, valid targets, rejection, long app names, and reduced transparency.

During hands-on use, the user reported that dwelling with a Finder file over ChatGPT failed to foreground the app. The console warned that AppKit attempted to make a non-key dock panel key, once per dock entry. Moving to another icon during the same drag also failed to activate it. Debugger breakpoint counts confirmed calls to the panel's key-window method and zero calls to the hosting subclass's spring entry or activation methods. Runtime inspection found that NSHostingView's own spring-loading eligibility was false despite the subclass's protocol implementation.

The native destination now uses a plain NSView containing the SwiftUI hosting view. Both drag and spring-loading callbacks belong to that outer view; ordinary input and accessibility remain with the child. No private APIs were added to the application. Subsequent breakpoint counts confirmed native spring entry and activation. Direct NSRunningApplication activation still failed to foreground the target in the user's check, so spring activation now uses NSWorkspace.openApplication for running and closed apps. The user confirmed that foreground activation works through this path while holding the file drag.

Xcode's RunProject tool rebuilt and launched that version successfully with no build errors. Its log is `/var/folders/q5/16skxm0d1rlgnyf53r13c1rm0000gn/T/ActionArtifacts/default/RunProject/RunProject-Log-20260903-162733.txt`. App and test-source compilation then succeeded through BuildProject with buildForTesting enabled; its log is `/var/folders/q5/16skxm0d1rlgnyf53r13c1rm0000gn/T/ActionArtifacts/default/BuildProject/BuildProject-Log-20260903-162848.txt`. That check compiled tests without executing them. No automated visual tests ran.

Escape cancellation has an observed platform limitation on the development Mac. In the user's hands-on check after spring activation, both the file attached to the pointer and the dock outline remained after Escape. A follow-up confirmed that Escape cancels before activation, but does not cancel after activation even when the pointer leaves DeeDock. The local Escape handler received no hits; native exit and end callbacks did arrive. The user then reproduced the cancellation failure by dragging from Finder and switching apps with Command-Tab without using DeeDock. This establishes that the failure also occurs independently of DeeDock; it does not establish behavior on other macOS versions or machines. Foreground activation and cancellation before activation are confirmed for these checks. Escape after an app switch remains a documented limitation, and the remaining acceptance scenarios are still outstanding. Temporary agent-added debugger breakpoints have been removed.

On the user's subsequent request to run tests, Xcode RunAllTests initially reported 199 passing and two failing tests. Both failures were stale assertions in existing tests: the importer fixture compared equivalent directory URLs with different formatting, and the activation-envelope test expected transparent viewport padding to belong to the glass activation zone. After correcting those assertions, the complete DeeDock suite passed: **201 passed, 0 failed, 0 skipped**. No production behavior changed for those corrections. The result bundle is `/var/folders/q5/16skxm0d1rlgnyf53r13c1rm0000gn/T/ActionArtifacts/default/RunAllTests/Test-DeeDock-2026.09.03_16-37-07-+0200.xcresult`. Passing model and lifecycle tests do not establish the remaining native interactions below.

### Remaining hands-on acceptance

- Drop a Finder document, multiple documents, a document package, and a project folder onto running and closed apps. Verify the documents actually appear separately from successful OS handoff. Try duplicate URLs, missing files, mixed app/document selections, and unsupported receiver types.
- Keep holding the drag over an icon, activate through native dwell or Force Click, and continue into the app's window. Move rapidly between icons, leave and re-enter, press Escape, and confirm hovering alone sends no documents.
- Exercise overflow scrolling, all four edges, gaps, clipped icons, unavailable apps, auto-hide activation, both collapsed sections, and completely hidden sections. Confirm document feedback has no pin-insertion gap and temporary expansion restores.
- Use context menus, Command-O, and VoiceOver. Confirm picker cancellation, captured targets, repeated commands, app-list changes, focus restoration, and inaccessible targets. Check Reduce Motion and Reduce Transparency.
- Repeat on multiple displays and Spaces, remove the initiating display during a picker and accepted request, and exercise sleep/wake. Confirm ordinary application activation preserves the ongoing external drag. Recheck application-bundle pinning, internal reorder, and dragging out to unpin.

The pre-existing panel-controller retention change and Xcode recovered-reference group edits remain outside this feature commit.

## Launch at login

General is an app-wide Settings pane above Shared Defaults. Appearance remains the initial selection; localized search terms include login, startup, and automatic launch. General has no display overrides or Restore Defaults action and remains independent of configuration storage errors.

The toggle reads `SMAppService.mainApp.status`. Only enabled registration turns it on. Pending approval keeps it off and disabled, with Open System Settings… and Cancel Request. Missing or unknown status provides Refresh and the System Settings link. Registration controls are disabled during a request, and both successful and failed operations reread macOS status. Errors appear inline without automatic retries or opening System Settings.

The application delegate owns the injectable controller. Settings appearance and the existing window-activity bridge refresh status without polling. Closing Settings does not cancel accepted requests; shutdown cancels owned work and suppresses late callbacks. Already-submitted system operations cannot be rolled back. Normal startup still restores docks and the menu-bar item without explicitly opening Settings or taking foreground focus. No helper, launch-agent plist, or mirrored preference was added.

### Validation status

The narrow DeeDock Debug build was attempted through Xcode MCP. It identified missing generated-string argument labels and unsupported preview environment overrides; both were corrected. The next build was cancelled by an interaction in Xcode. No successful build of the final source state is recorded. The user then requested committing and pushing the current work without further validation.

Swift Testing cases were authored for status mapping, approval gating, registration, unregistration and approval cancellation, external changes, failure followed by status refresh, explicit retry, overlapping and repeated commands, and shutdown before submission or after submission with late success/failure. The service fixtures do not access real login-item registration. These new tests have not been compiled or executed. Inert previews cover all statuses, each pending operation, and long error text in a narrow dark presentation. Previews and automated visual checks were not run.

Static review checked the separate General navigation path, initial Appearance selection, localized search matching, storage-error independence, and window-activation refresh wiring. The string catalog parses and retains all prior entries. Native controls provide keyboard and accessibility semantics, while feedback uses opaque cards and static text; their hands-on behavior remains unverified.

### Remaining hands-on acceptance

- Use one consistently signed installed copy. Enable Launch at Login, inspect Login Items in System Settings, and verify the toggle is on only after approval. Disable it externally, return to DeeDock Settings, and verify the status refreshes.
- Where pending approval is available, cancel the request and verify it is withdrawn. Disable an enabled registration and verify DeeDock keeps running. Close Settings during unregistration and reopen it to inspect the final status.
- Search for login, startup, and automatic launch. Navigate between General, Shared Defaults, and displays. Verify General has no overrides or reset action and works with an unreadable dock configuration fixture.
- Check keyboard navigation, VoiceOver labels and feedback, long translated text, light/dark appearance, Reduce Motion, Reduce Transparency, and increased contrast.
- With user control of logout, verify automatic startup after signing out and back in. Confirm configured docks and the menu-bar item return without Settings opening or deliberate focus transfer. Disable registration and repeat. Quit DeeDock before each logout or otherwise exclude macOS session restoration so it cannot be mistaken for login-item startup.

No real registration changes, logout/login cycles, or machine-setting changes were performed during implementation. The existing panel retention change, recovered-reference group, and concurrent Xcode build-number change are retained in the requested clean-tree delivery.

## First-launch onboarding

Adds a seven-page tour shown once on first launch, reopenable from the menu-bar item and the app menu. Sources live in `DeeDock/Onboarding`, split into `Models`, `Persistence`, `State`, `Windowing`, and `Views`. `OnboardingStep` and `SystemDockReservation` stay free of SwiftUI so the unhosted test target does not need the settings view layer; step artwork lives in `Views/OnboardingStepPresentation.swift`.

The tour is presented after `coordinator.start()`, so the real docks exist behind it. `OnboardingRepository` stores `{ completedVersion }` under `onboarding.v1`. Reaching the end, opening Settings from the last page, and closing the window all record completion; reopening from a menu never rewrites the record. Unlike the settings repositories, an unreadable record is treated as already completed rather than surfaced as an error, so a stray byte cannot make the tour reappear on every launch. Reading never rewrites the stored bytes.

One page writes a setting, through the existing `DockSettingsStore.update`: placement sets `edge`. (Since 2026-10-06 the macOS Dock page can also write `com.apple.dock`, but only through the [tuck-away switch](#tuck-away-the-macos-dock).) It does not touch per-display overrides and goes through the same validation and save path as Settings. Every other page changes nothing. The writing page carries a prompt line and pointer affordances and the others carry neither, which is the tour's only signal of which is which.

An interactive running-indicator gallery was built and then removed at the user's direction. Showing six apps each wearing a different marker asked a person to choose a global style by clicking an individual app, a mapping with no meaning, and it depicted a dock no screen can produce. The page is a demonstration again: one coherent dock cross-fading between styles.

Illustrations reuse production code rather than re-creating it: `DockGeometry`/`DockPlacement` for placement, `DockSampleView` for the magnification sweep and the indicator demonstration, `DockDisplayDiagram` for the display page, and `DockVisibilityController` with `DockAnimationGeometry` and `DockPresentationModifier` for the auto-hide page. `DockSampleView` gained an optional `pointerAlong`, which defaults to its previous behavior. The macOS Dock page is drawn separately because it depicts the system Dock, where reusing the DeeDock diagram would be misleading.

Each page runs at most one ambient task, started by `.task` and cancelled by SwiftUI when the page leaves, so a page a person has moved past animates nothing. `SystemDockMonitor` observes `NSApplication.didChangeScreenParametersNotification` and removes its observer when the view disappears and when the window controller stops; nothing polls.

### System Dock detection

`SystemDockReservation` compares each screen's `frame` and `visibleFrame` and reports the non-top edge whose inset exceeds one point. The top inset is excluded because the menu bar and notch always reserve it. When this page was built, the app ran in the App Sandbox, which cannot read `com.apple.dock`. App Sandbox has since been turned off (`ENABLE_APP_SANDBOX = NO`, see `docs/DEVELOPMENT.md`), so the preferences are now readable. The measurement stays because it reports what a person actually sees, whatever the stored values say. The status is therefore worded as reserved space rather than as the state of a preference. Writing `com.apple.dock` is allowed only through the explicit, reversible [Tuck away the macOS Dock](#tuck-away-the-macos-dock) switch. Turning on automatic hiding releases the band and clears the status; moving the Dock to another edge does not, which is correct.

### API limitation

`SettingsWindowOpener` reaches the SwiftUI `Settings` scene through `NSApp.sendAction(Selector(("showSettingsWindow:")))`. `@Environment(\.openSettings)` is delivered only to views inside the `App` scene graph, and the tour is an AppKit-hosted window, so that action is unavailable to it. No public symbol exposes the selector. The call reports whether it was accepted and nothing depends on it: the menu-bar item and ⌘, remain the documented routes to Settings, and the tour's final page says so.

### Validation status

`xcodebuild build` and `build-for-testing` both succeeded for the Debug app and the unhosted `DeeDockTests` target, using the same commands recorded in the Compilation section. The suite was executed once at the user's implicit request during implementation and passed: 132 tests across 25 suites, including the two new suites. The user then asked that tests not be run again, and none were run after that point; later source changes to the placement and indicator pickers are compiled but not re-tested.

New tests cover reserved-edge detection for each edge, menu-bar-only insets, released space, sub-point rounding, negative screen origins, empty frames, and multi-display aggregation; and tour navigation ordering, clamping at both ends, skip applying only to the macOS Dock page, direction tracking, first-launch presentation, completion, an older completed version, unreadable data, and a value of the wrong type. Four onboarding sources were added to the Xcode **Test Model Sources** group and the test target's Sources phase.

Previews cover every page, both system-Dock states, the placement picker on all four edges, an indicator style outside the curated gallery, dark appearance, Reduce Motion, Reduce Transparency, and accessibility text sizes. Previews use scratch `UserDefaults` suites and a stub login service, so none of them registers a login item or writes the real completion record. Previews were not run.

Layout was inspected by the user at several points during implementation and corrected in response: the window height was reduced and its content made scrollable, the placement handles were moved outside the screen diagram after they were found to cover the dock, and the indicator gallery was first corrected — four of six options rendered as nothing because only `DockRunningIndicator` was applied and not `DockIconIndicator` — and then withdrawn in favor of a demonstration.

### Remaining hands-on acceptance

- Delete `onboarding.v1` and launch. Confirm the window is centered and focused, the docks are already visible behind it, and every page animates.
- Walk forward and back through all seven pages. Confirm the slide direction reverses, only the visible page animates, and closing part-way through does not re-present the tour on the next launch.
- On the macOS Dock page, confirm the status reads as reserving space, open Desktop & Dock from the button, turn on automatic hiding, and confirm the status clears without returning to DeeDock. Turn it off and confirm it returns. Confirm Skip works, and that nothing in `com.apple.dock` changed unless **Tuck Away macOS Dock** was clicked.
- Click each placement handle and confirm the real docks move to that edge. Confirm a display with an existing edge override keeps its own value. Confirm no other page changes anything when clicked.
- Open Settings from the last page and confirm the tour closes and Settings opens. Reopen the tour from the menu-bar item and the app menu, and confirm a second window is never created.
- Enable Launch at Login from the last page and confirm the state matches Settings → General afterwards, including a pending approval.
- Exercise Reduce Motion, Reduce Transparency, increased contrast, and larger text sizes on every page. Confirm the login card's approval and error states scroll rather than clip.
- Use VoiceOver on the placement page: confirm the handles are reported as selectable buttons with the chosen one marked, that the illustrations elsewhere are silent, and that the page indicator reads its position.
- Run with several displays, including a display whose Dock reserves a side edge, and with all docks disabled.

## Icon-aware running indicators

Added on 2026-09-03, after the first-launch tour.

### What changed

The four Metal styles were procedural drawings on a white square that never read the icon underneath, so every application showed the same figure in the same colours. They are now layer effects: each shader samples the artwork it decorates.

A shared `iconEdge` helper walks four rings of twelve spokes around each output pixel and returns a signed distance to the artwork's alpha silhouette — negative on the artwork, positive in its transparent margin — together with the alpha-weighted colour of the artwork within reach. Every style shapes its light around that boundary, so the indicator follows the real outline of the icon rather than a rounded rectangle. The artwork is returned unmodified by the light-only styles, so icons stay crisp; a narrow rim just inside the edge keeps icons that fill their whole square from showing nothing.

Two additional inputs vary the result per application:

- `DockIndicatorVariant` derives a seed from FNV-1a over the application's stable identity. `Hashable` is deliberately not used because its per-process seed would reshuffle every launch. The seed selects lobe counts, spin direction and rate, facet counts, scan frequency, and phase.
- `DockIconAccent` rasterizes each icon once to a 16×16 bitmap and averages hue on the colour circle, weighted by alpha, squared saturation, and brightness. Icons whose hues disagree, or that are close to achromatic, return no accent and each style keeps its own palette instead of glowing white. Results are cached by identity, which is what makes the lookup safe to read from a view body.

Two existing styles were rebuilt and two new ones added. Glitch moved from offset silhouettes and static bars to a shader that cuts the icon into rows, slides a random subset of them sideways, separates the colour channels, and gates the whole thing behind a burst clock so the icon reads normally between faults. Stardust moved from three fixed sparkles to slots that each run a birth-to-death cycle, redrawing position, size and colour per generation. Lava Chrome melts the icon's own corners and edges: domain-warped noise displaces the artwork along its outward normal, weighted by distance from centre so corners go first and the middle is never touched, with a downward bias that turns overhangs into drips. Singularity puts an inclined orbiting black hole around the icon, lensing the artwork toward it with a radial and a tangential term, tearing a void where the event horizon passes, and lighting a photon ring and a Doppler-beamed accretion disk in the colours of the artwork falling in.

Neon and Aura were withdrawn.

### Persistence

`animateIndicators` was added to `DockSettings` and to the inheritable display-override fields, defaulting to on. Saved documents without the key decode to on.

Withdrawn style values no longer fail the whole settings document. `RunningIndicatorStyle` decodes `neon` as Plasma and `aura` as Solar Flare; genuinely unknown values still throw through the existing settings error handling, as before. This is a deliberate narrowing of the rule recorded in the *Running indicator styles* section above.

### Motion

Animated styles run on a `TimelineView` at 30 Hz. Motion stops when the preference is off, when Reduce Motion is on, while a panel is hidden (`DockInteraction.exposesContent`, kept in step with the visibility controller), and once a dock has faded out on idle. A hidden dock therefore schedules no frames.

Elapsed time is wrapped to a 60-second period before it reaches a shader, because a 32-bit float cannot hold an absolute timestamp at animation precision. Every time-dependent term is an integer harmonic of that period, and the noise fields are sampled along wide circular orbits rather than translated, so the wrap is seamless rather than a jump once a minute. Angular multipliers are whole numbers for the same reason, so nothing seams at ±π.

`maxSampleOffset` is 0.24× the icon dimension while the shaders sample at 0.16×. Glitch stacks a row slip and a channel split on top of the silhouette reach, and Singularity's deflection reaches further than its sampling; one shared value would have widened every other style's glow band.

### Compilation

```sh
xcodebuild -project DeeDock.xcodeproj -scheme DeeDock -configuration Debug build
xcodebuild -project DeeDock.xcodeproj -scheme DeeDock -configuration Debug build-for-testing
```

Both reported **BUILD SUCCEEDED** and **TEST BUILD SUCCEEDED**. The Metal file compiles and links into `default.metallib` with no diagnostics. The only warning reported skipped App Intents metadata extraction, as before. The string catalog parses.

### Validation status

No tests were run, no app was launched, and no automated visual checks were performed, per the project's test policy. One test was added covering the withdrawn-style migration, a full settings document carrying a withdrawn value, and the rejection of an unknown value; it is compiled but not executed.

Previews cover every shader style across six differently coloured sample icons, three icon dimensions, the still variant, and an explicit reduced-transparency variant, plus six sparkle repertoires. Previews were not run. Sample tiles in the Settings demonstration gained a proportional transparent margin, because real application artwork carries one and without it the shader styles have nowhere to put their light.

The shader cost is an implementation constraint, not a measured result: the silhouette pass is 48 texture samples per output pixel, Lava Chrome adds three fbm evaluations, and Singularity adds none. No GPU or battery measurement was taken.

### Remaining hands-on acceptance

- Confirm each shader style visibly differs between adjacent running applications, and that the same application keeps its figure across a relaunch of DeeDock.
- Confirm icons stay recognizable under Lava Chrome, Singularity, and Glitch at 32, 48, and 96 points, and while magnified.
- Confirm greyscale icons (System Settings, Xcode) fall back to each style's own palette rather than glowing white, and that strongly coloured icons take their own hue.
- Confirm motion stops when a dock auto-hides and when it fades out on idle, and that it never restarts while hidden.
- Confirm Reduce Motion holds a single frame for every animated style, and that Glitch still reads as broken rather than merely offset when still.
- Confirm Reduce Transparency replaces graduated light with solid bands on all seven shader styles.
- Confirm a saved `neon` or `aura` preference, in shared defaults and in a display override, loads as Plasma and Solar Flare and does not surface a settings error.
- Confirm the Animate indicators toggle is disabled for the styles that have no motion, and that it overrides independently per display.
- Watch one animated dock for longer than a minute and confirm no jump at the cycle wrap.
- Confirm indicator artwork stays inside its own icon square with item spacing at zero.

## Folder stacks

Implemented on 2026-09-03 after the running-indicator work was committed on the existing `codex/onboarding-tour` branch. No branch switch, merge, staging, commit, or push was performed for this feature.

### Behavior and implementation

- Per-display pin storage is now an ordered `DockPin` list containing applications and folders. A missing `dock.pins.v3.<displayID>` key migrates the corresponding application-only list once, while v1 and v2 bytes remain unchanged. Unknown or corrupt v3 bytes block edits and remain available for recovery.
- Folder identity is a persistent UUID plus resolved standardized URL. Reimporting the same location moves the established pin and retains its bookmark, UUID, and presentation. New displays copy the primary display's complete typed list once; later edits and Grid/List changes are independent.
- Finder classification runs outside pointer callbacks. Insertion boundaries accept ordered all-pinnable batches of applications and ordinary non-package folders. Direct application targets continue to accept document-only batches, including folders. A folder drag chooses one presentation owner per pointer update: document feedback directly over an application, otherwise pin-insertion feedback. Insertion hit-testing stays in the pre-preview resting frame so a gap cannot resize the panel and invalidate itself; duplicate geometry callbacks are ignored. Packages, aliases, plain files, unreadable items, and mixed pinnable/non-pinnable selections reject pin insertion as a complete operation.
- One app-wide coordinator owns a transient nonactivating panel. Clicking its source folder toggles it closed without the outside-click monitor reopening it. The panel anchors inward on all four edges, clamps to the display's visible frame with a 16-point margin, and points back to the source icon with a two-point visual join. It uses a 560×420-point ideal size and 280×220-point minimum, and reanchors after display geometry changes.
- The open panel holds every dock revealed and suppresses idle fading, tooltips, hover, and magnification. A click on any dock closes the stack and consumes that click, so the application or folder underneath does not receive an action. The panel fades and slides from its source edge when opening and closing, while Reduce Motion makes both transitions immediate. Outside click, Escape, a second source click, successful open or drag, replacement, source hiding/removal, display removal, sleep, and shutdown close it. Folder resolution and scoped access are renewed for each opening; stale bookmarks are refreshed in the source display's pin.
- Immediate non-hidden children load away from the main actor and return immutable snapshots. Files, packages, and aliases are leaves; ordinary subfolders reveal in Finder. One scoped directory event source runs only while the panel is open, debounces bursts, and stale loads cannot update a replacement session.
- Grid uses adaptive columns, 48-point icons, and two-line labels. List uses 24-point icons and one-line labels. Loading, empty, unavailable, and retryable error states are present. Reduce Transparency selects an opaque native background; the stack introduces no required motion.
- Folder icons and their stack cues use the same idle artwork opacity and animation as application icons.
- One child can be opened or dragged at a time. Native drag sources export a file URL with copy and move operations while the panel retains its security-scoped folder lease through the AppKit session. DeeDock does not mutate the filesystem.
- Focus Dock transfers explicit keyboard focus into a stack. Arrow keys navigate, Return opens, Escape returns to the source pin, and Tab reaches Grid/List. Folder menus and VoiceOver actions cover opening, Finder reveal, presentation, movement, copying to another display, and unpinning. New app-owned copy is in the string catalog with translator comments.

### Compilation and authored coverage

The focused Debug app build and the test-target compilation used:

```sh
xcodebuild -project DeeDock.xcodeproj -scheme DeeDock \
  -configuration Debug -derivedDataPath /tmp/DeeDock-folder-stacks-derived \
  CODE_SIGNING_ALLOWED=NO build

xcodebuild -project DeeDock.xcodeproj -scheme DeeDock \
  -configuration Debug -derivedDataPath /tmp/DeeDock-folder-stacks-derived \
  CODE_SIGNING_ALLOWED=NO build-for-testing
```

Both succeeded. Xcode reported the existing skipped App Intents metadata warning and its existing test-target dependency-scan warning. The latter does not prevent test compilation.

Authored Swift Testing coverage includes v2-to-v3 migration without legacy-byte mutation, unknown v3 tags and byte preservation, folder identity/deduplication with established metadata, presentation round trips and failed-save rollback, mixed Finder pin ordering, folder document-versus-pin routing, package and symbolic-link rejection, scoped-access release, hidden-child filtering, localized numeric sorting, packages as leaves, and four-edge panel clamping with a negative display origin. Existing profile, pin-editing, insertion, cross-display, document-payload, and selection tests were adapted to typed pins.

Deterministic previews cover Grid and List, populated, loading, empty, unavailable, recoverable error, long-name, dark, and opaque-background states. They were compiled but not rendered.

**No tests were executed. The app was not launched. No previews were rendered, and no automated visual checks or hands-on acceptance were performed.**

### Required hands-on acceptance

- Import mixed folders and apps, restart, reorder, copy between displays, drag out to unpin, and verify Grid/List independence. Exercise a moved, renamed, deleted, unreadable, and stale-bookmark folder.
- Open regular files, packages, aliases, and subfolders. Verify successful opens close the panel; failed opens remain visible and Retry works.
- Drag children to Finder and applications with copy, move, modifier changes, rejection, and cancellation. Confirm DeeDock itself never changes the filesystem and that access ends after AppKit completes the session.
- Change directory contents while the stack is open and closed. Verify live updates, event-burst settling, no stale result after replacement, and no idle watcher when closed.
- Check all four dock edges, negative origins, visible-frame clamping, small displays, overflow, collapsed and hidden pins, auto-hide, multiple displays, display removal, Spaces, full-screen apps, and sleep/wake.
- Exercise pointer focus passthrough, Focus Dock keyboard transfer and return, Tab routing, VoiceOver labels/actions/counts, long names, dark appearance, Reduce Motion, and Reduce Transparency.

Fan and Automatic modes, recursive navigation, search, Quick Look, multi-selection, file promises, two-way folder drops, and persistent utility windows remain planned.

## Trash

Implemented on 2026-09-04 on `main`. The existing uncommitted project-file change for `FoundationModels.framework` and a concurrent `DockAppButton.swift` edit were preserved. No branch switch, staging, commit, or push was performed.

### Behavior and boundaries

- One app-wide controller supplies the same Finder-owned Trash snapshot to every display. AppKit's named empty/full Trash artwork remains the fallback if inspection is unavailable.
- Trash is a trailing utility entry after its own divider. The pinned/running divider remains independent, including with hidden and collapsed sections. Geometry counts utility entries explicitly, so horizontal and vertical docks share the same spacing model.
- **Show Trash** and **Confirm before emptying Trash** default on under Behavior. Both participate in the shared-default and nullable per-display override system, including inherited-state UI and backward-compatible decoding of settings saved before either field existed.
- Click, Focus Dock Return, the context menu, and VoiceOver open Trash in Finder. The context menu also opens DeeDock Settings. Keyboard selection repair treats Trash as its own stable identity instead of assigning it to an application section.
- An external Finder batch can target only the exact Trash tile. Feedback uses the delete cursor, a tile outline, and **Move to Trash**. DeeDock retains the batch's temporary security-scoped access through `NSWorkspace.recycle`; success refreshes shared state and a partial or failed operation reports an error on the initiating dock. Internal pin drags cannot target Trash.
- User-selected file access is read/write because recycling changes the location of explicitly dropped items. Persistent app and folder pins continue to create read-only security-scoped bookmarks. DeeDock receives no general home-folder or Accessibility permission.
- Open and Empty use Finder's Trash scripting commands through a user-approved Automation grant. The sandbox restricts scripting to Finder's `com.apple.finder.trash` access group and includes a Finder-only temporary Apple-event exception needed by the open/count compatibility path. DeeDock does not automate Finder UI or use private APIs.
- **Empty Trash…** appears in the context menu and as a VoiceOver action only when Finder reports that Trash is full. When the initiating display's confirmation setting is on, a native warning requires explicit destructive confirmation. When it is off, the command goes directly to Finder. Finder then empties the home and mounted-volume Trash locations it owns.
- Finder exposes no public Trash-change notification. After Automation access has been granted, a two-second serialized item-count read keeps the shared state synchronized with Finder and system-Dock operations. Activation and action-result reads provide faster updates around direct interaction. No background query asks for permission.

### Compilation evidence

The string catalog parsed with `jq empty`, the Xcode project parsed with `plutil -lint`, and a feature-scoped `git diff --check` reported no whitespace errors. The focused unsigned Debug app build used:

```sh
xcodebuild -quiet -project DeeDock.xcodeproj -scheme DeeDock \
  -configuration Debug -derivedDataPath /tmp/deedock-trash-derived-data \
  CODE_SIGNING_ALLOWED=NO EXCLUDED_SOURCE_FILE_NAMES=RunningIndicatorShaders.metal \
  ENABLE_DEBUG_DYLIB=NO build
```

It completed successfully after the Finder-routing correction. The Metal source was excluded because this command environment lacks the optional Metal toolchain; this proves Swift and project compilation, not shader compilation or native interaction quality.

A subsequent signed Debug build in `/tmp/deedock-trash-automation-derived` completed successfully after the Finder Automation and synchronization changes. `codesign -d --entitlements` confirmed that the built app contains App Sandbox, read/write user-selected files, app-scoped bookmarks, the normal Debug `get-task-allow`, Finder Automation, the Finder Trash scripting access group, and the Finder-only temporary Apple-event exception. The generated Info.plist contains the Automation usage description.

A user checkpoint of the first draft found that opening `~/.Trash` as an ordinary URL produced a sandbox permission alert and its unknown-state icon fell back to generic folder artwork. AppKit's named Trash artwork fixed the icon. A second checkpoint showed that direct Finder routing still failed. Runtime diagnostics then proved that macOS privacy protection denied direct `~/.Trash` access even when the signed app carried a Trash-only home-relative sandbox exception. The implementation therefore removed direct filesystem access and delegates open, count, and empty operations to Finder.

The signed sandboxed build was launched and exercised with native UI automation after granting its one-time Finder Automation request. Clicking DeeDock opened Finder's **Papierkorb** window. DeeDock's context action showed its destructive confirmation, emptied two existing items after explicit approval, and immediately changed its accessibility value to **Empty**. A separate disposable Desktop file was moved to Trash through Finder; DeeDock changed to **Contains items** within the monitoring interval. Emptying that one disposable item outside DeeDock changed DeeDock back to **Empty** on the next interval. Apple's Dock process did not expose an automation surface, so the final external mutation was initiated in Finder; both entry points use Finder's Trash operation, but the system-Dock menu itself was not clicked by the tool.

The confirmation preference was then added and checked in a signed Debug build. Defaults showed the new toggle on. A connected display showed it as **Following default**, switching it off created only that display's **Customized** override, and **Use Default** restored inheritance. With the override off, DeeDock emptied one disposable test item without presenting its alert and returned the Trash state to **Empty**. Verification restored the display to the enabled shared default.

**No test suite or preview was run. The focused signed Debug target built successfully, and the Trash open, DeeDock empty, Finder fill, external empty, and artwork/accessibility-state transitions above were exercised in the running app.**

### Required hands-on acceptance

- Verify the trailing divider and hit region on all four edges with pinned-only, running-only, collapsed, hidden, empty-app, crowded, magnified, scrolled, and auto-hidden docks.
- Exercise shared-default and per-display Trash visibility, inheritance restoration, disconnected-display persistence, and settings saved before the new field existed.
- Open Trash by click, context menu, Focus Dock, and VoiceOver. Confirm focus passthrough, selection repair, menu visibility holds, accessible empty/full/unknown values, and unavailable behavior.
- From Finder, drop one item and ordered mixed batches of files, folders, and packages. Exercise success, cancellation, partial failure, inaccessible input, consecutive drops, display removal during completion, and a drop while Trash is already changing.
- Use a consistently signed sandboxed build to verify dropped-item access and Automation revocation/regrant behavior. Confirm rejected and cancelled recycle operations do not move items and DeeDock cannot read protected home-relative paths directly.
- Empty from the system Dock itself. Verify cancellation, Finder failures, hidden Trash items, repeated fill/empty cycles, mounted-volume Trash, sleep/wake, and the monitoring cost over an extended run.
- Confirm Reduce Motion, Reduce Transparency, idle fading, tooltip behavior, dark appearance, different backing scales, negative display origins, Spaces, and full-screen apps do not regress the tile.

## Window-aware application menus

DEE-152 later removed the context menu's window rows; see [DEE-152](#dee-152-window-list-removed-from-app-menus). Discovery, selection, and the VoiceOver window actions below remain.

Implemented on 2026-09-03. App Sandbox, signing settings, and entitlements were left unchanged.

### Behavior and boundaries

- Application context menus open synchronously and retain the existing nonactivating-panel tracking hold. When Accessibility access is enabled, the window section starts with a disabled loading row and updates only while that exact menu remains tracked.
- A main-actor menu controller owns session generations, discovery and action tasks, cancellation, and per-dock error delivery. Window discovery does not enter the application catalog's launch-progress state.
- One dock icon resolves every matching regular process from its bundle identifier or standardized bundle URL. Hide, Show, Bring All to Front, and cooperative Quit attempt every match and report rejection as an action error.
- A dedicated actor serializes public Accessibility calls with a 250 ms cross-process messaging timeout. Native `AXUIElement` handles stay private to that actor; views receive immutable snapshots and opaque menu-scoped tokens.
- Discovery retains Accessibility order, includes top-level windows and dialogs, excludes floating utility windows, marks main and minimized states, preserves runtime titles, and gives blank titles a localized fallback. Selecting a row invalidates menu tracking before it restores, activates, marks main when supported, and raises the exact retained window.
- Settings is the only place that can request Accessibility consent. Startup and application menus only read current trust. No duplicate permission preference is stored.
- VoiceOver actions cover available app commands and discovered windows. Existing context-click handling, focus navigation, tooltip suppression, auto-hide holds, and pin/display commands remain in place.

Spaces and full-screen transitions are best-effort: public APIs neither expose complete Space ownership nor guarantee cross-Space activation. Windows owned by helper processes with unusual Accessibility trees may not appear beneath the regular app's icon. This application-menu slice did not itself capture thumbnails; the later Window Peek slice below adds a separate, explicit Screen Recording permission flow. DeeDock uses no private window-server API or AppleScript for either feature.

### Compilation and authored coverage

The focused unsigned Debug app build used:

```sh
xcodebuild -project DeeDock.xcodeproj -scheme DeeDock \
  -configuration Debug -destination 'platform=macOS' \
  -derivedDataPath /tmp/DeeDock-window-menu-build \
  CODE_SIGNING_ALLOWED=NO build
```

It reported **BUILD SUCCEEDED**. A separate command with the same arguments and `build-for-testing` reported **TEST BUILD SUCCEEDED**. Xcode emitted the existing skipped App Intents metadata warning and the existing test-target dependency-scan warning.

Authored Swift Testing coverage exercises closed, running, hidden, and multi-instance projections; granted, denied, unavailable, loading, empty, and failed discovery; duplicate, untitled, minimized, and main window metadata; exact token routing; stale discovery cancellation; every application command; and partial-process rejection. The services are injected, touch no real applications or Accessibility state, and use no shared mutable fixture.

The string catalog parses, the entitlement plist is valid, and the diff passes whitespace validation. No entitlement was added or removed.

**No tests were executed. The app was not launched. No permission prompt, preview, automated visual check, signed sandbox checkpoint, or hands-on runtime acceptance was performed.**

### Required hands-on acceptance

- Use one consistently signed sandboxed build. Grant and revoke Accessibility access from Settings, use Check Again after external changes, and confirm startup and app menus never prompt.
- Verify right-click and Control-click do not steal focus. Exercise ordinary, dialog, minimized, main, duplicate-title, and untitled windows, plus a window that disappears while its menu is open.
- Exercise multiple instances, a partial cooperative-quit rejection, Finder reveal, app termination during tracking, menu replacement, dock removal, sleep/wake, and shutdown. Confirm failures reach only the initiating live dock.
- Check every dock edge and multiple displays, Spaces, full-screen windows, Electron-style apps, and apps with helper-owned or unusual Accessibility trees. Record which windows public AX can discover and raise from the signed sandbox.
- Verify VoiceOver window and app actions, Focus Dock behavior, tooltip suppression, and auto-hide menu holds.

If the signed sandbox checkpoint cannot read, unminimize, and raise representative windows after a manual grant, stop with application-level actions intact. Do not remove App Sandbox, add exceptions, or change distribution without a separate decision.

## Window Peek

Implemented as an app-wide transient panel with shared defaults and independent display overrides under the new Previews settings category. Window Peek is enabled by default. Hover uses a configurable 0.2 to 1.0 second dwell, while Focus Dock opens it with Space. Ordinary icon clicks and application context menus keep their existing actions.

The panel supports Small, Medium, and Large cards; List, Grid, and Filmstrip layouts; Glass, Minimal, and Captioned styles; minimized and untitled filters; and Compact, Balanced, and Showcase presets. Presets apply the underlying fields rather than adding another persisted value. Existing settings documents receive Balanced defaults, and each field follows the existing nullable display-override model.

Accessibility remains the source for exact individual-window discovery and raising. ScreenCaptureKit supplies one-shot, memory-only thumbnail images after an explicit Screen Recording grant. Public APIs expose no direct identity bridge, so AX-backed capture matches PID, normalized title, and near-identical bounds and refuses ambiguous matches. If AX discovery fails, ScreenCaptureKit's public PID, title, and bounds metadata supplies capture-only cards; selecting those activates the app instead of claiming exact-window control. Capture errors, protected content, minimized windows, missing permission, and individual matching failures preserve metadata or app-level fallback actions.

Permission trust and usable AX window access are reported separately. The current target keeps App Sandbox enabled. Apple documents accessibility APIs used by assistive apps as incompatible with App Sandbox, so a build can retain its TCC grant while every cross-process query fails. DeeDock falls through to ScreenCaptureKit preview cards when that service is granted, otherwise reports the sandbox restriction and keeps Show App available. Removing App Sandbox or introducing a separate helper remains a product and distribution decision, not an implicit Window Peek change.

Permissions are app-wide and live at the top of both Defaults and display Previews pages. Permission actions remain enabled if persisted settings require reset. Startup and hover only read status; only the Settings Enable buttons request macOS consent. No entitlement, dependency, persistent image store, private window-server API, or automatic System Settings change was added.

Authored tests cover absent-key defaults, preset projection, display inheritance, permission request gating, the fallback matrix, dwell retention, stale-result suppression, delay normalization, conservative matching, and four-edge clamped placement. Deterministic SwiftUI samples cover the permission combinations, preset-driven sizes/layouts/styles, fallback states, long text, and Reduce Transparency without requesting permissions or inspecting real windows.

The final focused Xcode app build succeeded with no reported diagnostics. The signed Debug app launched, and its console showed one XProtect rule-read diagnostic at startup but no two-second recurrence after the Trash monitor stopped recompiling its read-only script. The currently launched Debug identity reported both privacy grants as disabled, so thumbnail rendering and window-card interaction could not be accepted in that process. No test suite, SwiftUI preview, or automated visual check was run. Compilation and the bounded console observation do not establish permission behavior, capture correctness, window selection, native input, or visual quality.

### Required hands-on acceptance

- Grant, deny, revoke, and regrant each permission independently in one consistently signed build. Confirm no prompt appears from startup, hover, context menus, or Focus Dock.
- Exercise exact selection, disappearing windows, duplicate and untitled windows, minimized and protected content, helper-owned windows, multiple Spaces, and full-screen apps. Confirm uncertain matches never display another window's image.
- Check hover dwell and rapid target changes, pointer travel into the panel, outside clicks, app clicks, menu opening, dragging, folder stacks, file picking, display removal, settings changes, lock, sleep, wake, and shutdown.
- Check every size, layout, style, preset, and filter under Defaults and per-display overrides. Include four edges, negative origins, scaling, crowded panels, remembered displays, and long localization.
- Exercise Focus Dock with Space, arrow navigation, Return, and Escape, plus VoiceOver, Reduce Motion, Reduce Transparency, and foreground-focus preservation.
- Measure idle and visible-Peek CPU, GPU, and memory use. Confirm capture stops and images are released when Peek closes.

### Live CPU, memory, and network

**Settings → Features → Window Peek → CPU, memory, and network** is an app-wide opt-in, off for
new and existing settings. Display profiles inherit it, and presets leave it unchanged. While a
Peek is open and the switch is on, figures under the title show the app's current processor use,
memory, and down/up rate: a symbol and a number each. The first pass reports memory only; CPU and
the network rate appear after about a second. A narrow panel moves the network figures to a second
line. Rates under 1 kB/s read "< 1 kB/s". CPU and memory use `ProcessUsageSampler`. Network
uses NetworkStatistics, the private interface behind Activity Monitor, resolved with `dlsym` and
gated to macOS 27 after a probe on 27.2 (`NStatManagerCreate`, TCP and UDP subscription, pid and
byte-count dictionaries, `NStatManagerDestroy`). Closing Peek cancels the pass and drops the flow
table. A missing symbol omits the network figures only.

Validation on 2026-11-04: `./scripts/build-and-test.sh` reported **TEST SUCCEEDED**, including
`WindowPeekResourceTests` for the absent-key default, preset inheritance, helper totals, spoken
names, the kilobyte floor, a backwards counter, and a description that arrives before counts.
That description is not a baseline, so the first real counters are not reported as one interval. The readout was rendered from the preview
states: memory only (803 MB), CPU and memory (9% and 4.16 GB), the German screenshot numbers at
360 pt and wrapped at 210 pt (`< 1 kB/s`, comma decimals), and a busy row (142%, 11.49 GB,
988 kB/s down, 48.3 MB/s up). The running Peek was not compared with Activity Monitor.

Pending hands-on acceptance: turn the switch on, open Peek on a busy app and a quiet one, and
compare the line with Activity Monitor for that app's own processes, including down and up.
Confirm the line is absent when the switch is off and disappears when Peek closes. Check a browser,
whose WebContent processes stay uncounted, and an app that quits while Peek is open.

## DEE-54: Split-peek

**Settings → Features → Window Peek → Split-peek** contains the app-wide opt-in. It is off
for new and existing settings. Display profiles inherit it, and presets leave it unchanged.

The supported v0 case is two captured windows belonging to the app whose icon opened Peek.
The selected window appears beside its next neighbor in discovery order, with the main window
first initially. The final window appears beside its previous neighbor. Previous/Next window
and keyboard arrows browse without activating windows. Clicking a pane or pressing Return uses
the existing selection action. Both panes keep window actions, Markup, and Fusion.
Split panes always show window titles, including with the Minimal style.

Both thumbnails must be available. A single window, missing capture, constrained display, or
file handoff uses the existing Peek view. **Show all windows** restores the configured layout
for the current presentation. Capture-only cards retain their app-level selection explanation.
The implementation reuses the existing public ScreenCaptureKit service and its one-shot,
memory-only images, along with Peek's hover, outside-click, Escape, and focus handling.
It does not arrange source windows or change the system Dock.

Validation: the Debug app target built using Xcode 27 with `CODE_SIGNING_ALLOWED=NO`.
Focused regression cases were authored for settings migration and inheritance, selection,
capture fallback, opt-out, file handoff, and placement. Tests were not run or compiled.
SwiftUI samples cover split content, a missing thumbnail, German text, and an opaque background.
Previews, native interaction, and automated visual checks were not run.

Pending hands-on acceptance: enable Split-peek and hover an app with two capturable windows;
compare the two thumbnails with their sources. Browse three or more windows, use Show all,
activate either pane, and exercise card actions. Check one window, missing or denied capture,
file handoff, pointer travel, outside clicks, Escape, and changing settings. Check all dock edges,
negative display origins, Spaces, full-screen apps, display removal, VoiceOver, Reduce Motion,
and Reduce Transparency. A passing build does not establish these behaviors.

## DEE-80: Enlarged preview

**Settings → Features → Window Peek → Enlarged preview** holds the app-wide opt-in. It is off for
new and existing settings. Presets leave it unchanged, and display profiles inherit it.

When it is on, resting the pointer on a card for 0.45 s stages a larger copy of that card's
captured image in the middle of the display. The whole display dims slightly, including the menu
bar and the dock, except for the Peek panel. A title placard sits under the image. The hero keeps
the window's aspect ratio, stays at least 48 pt from the usable display edges, uses at most 72% of
either dimension, and is never larger than the window itself. The image is centered exactly on the
full display frame and shrinks as needed to clear the Peek panel. If staying centered would cost
more than 30% of its size, it moves off center, away from the dock edge. If there is no room for an
image at least 240 pt on its longer side, nothing is staged.

The stage's hosting view has `sizingOptions` cleared and a fixed root frame. The first build let
the hosting view shrink the stage panel to its content, which hid the dim and shifted the hero.

This is an image, not Aero Peek. DeeDock never raises, restores, or focuses the real window on
hover. Leaving the card dismisses the stage after a 120 ms grace period, so the pointer can cross
the gap between cards. While a hero is staged, moving to another card replaces it after 140 ms, and
sweeping across cards stages nothing until the pointer stops. A key press, scroll, or secondary
click dismisses the stage at once. The same card stays quiet until the pointer moves to another card.

Clicking the staged card uses Peek's existing selection and close. The picture then flies from the
hero onto the window's frame from discovery. It resizes to that frame, takes window-sized corners,
and the dim fades, so the preview appears to become the window. Once the flight has ended and
selection has closed Peek, the whole stage window fades out over 0.22 s, revealing the real window.
A 1.1 s deadline ends the landing if activation is slow or fails. `WindowPeekLanding` owns the stage
panel from the click on and keeps itself alive through its animation completion and deadline. The
first version finished the landing through weak references to the enlarge controller. Closing Peek
released that controller, so the picture stayed on screen over the app. A landing does not run under Reduce Motion, for capture-only cards (app
activation may front a different window), for windows without a frame, or when less than half the
window lies on the Peek display, because the stage covers one display. Those cases dismiss as
before. A mouse-up that selects nothing clears the stage. The frame may be stale if the window was
moved after Peek opened.

The strip image flies from its card to the hero while the card slot shows an empty placeholder.
Reduce Motion, or a card whose frame is unknown, uses a short fade and scale instead. At the same
time, one on-demand ScreenCaptureKit capture is requested at the hero's size in backing pixels. It
crossfades in when it arrives. Only one hi-res capture is outstanding: scrubbing or leaving cancels
it, and late results are discarded unless they belong to the staged card. Minimized windows and
cards without a thumbnail do not enlarge.

The stage is a click-through panel one level above Peek. It never takes focus and is hidden from
VoiceOver, which keeps using the labeled cards. It is suspended during file handoff,
window actions and their menu, dock drags, and App Fusion drags or
busy pairs. Closing Peek stops its tasks, removes its event monitor, and fades the panel out.

Validation: the Debug app target and the test bundle built with Xcode 27 and
`CODE_SIGNING_ALLOWED=NO`. `WindowPeekEnlargeTests` covers settings migration and inheritance,
hero placement on all four edges, exact centering and the off-center fallback, size cap, cramped displays, negative display
origins, capture budget, flight and landing poses, Quartz-to-AppKit conversion, and scrub timing. Those tests were compiled but not run.
Previews, native interaction, and automated visual checks were not run.

Pending hands-on acceptance: with the option off, confirm Peek is unchanged. With it on, rest on
a card and check the flight, dim, and placard. Confirm the hi-res swap on a Retina display and on
a 1× display. Scrub quickly across grid, list, filmstrip, and Split-peek cards. Leave the card and
the panel, click a staged card and watch it land on its window (including a window on another
display or Space), click an unstaged card, and open the context menu. Use a window action, and
exercise file handoff. Check all dock edges, negative origins, a secondary display, Spaces,
full-screen apps, Reduce Motion, Reduce Transparency, and GPU and memory use during scrubbing.

## Shelf

Implemented on 2026-09-04 as the first dock tile that owns content rather than pointing at an application. A shared `ShelfController` holds security-scoped references to user-dropped files; nothing is copied, moved, or deleted. The document is stored under `dock.shelf.v1`, independent of display profiles, and is injected into every `DockStore` beside the existing `TrashController` so one edit re-renders every dock.

`FolderStackPanelController`'s window, dismissal monitors, and show/close animation were extracted into `DockPopoverPanelController`, with the placement math and pointer shape moved alongside it as `DockPopoverGeometry` and `DockPopoverShape`. `DockPopoverPresenter` keeps at most one popover open across features and displays. Folder stacks keep their own state, view, and key handling and were rebuilt on the shared shell; `DockPanelController.folderStackAnchor(for:)`, `holdFolderStack(_:)`, and its `folderStackHeld` flag became `popoverAnchor(for:)`, `holdPopover(_:)`, and `popoverHeld`.

The tile renders after every application and before Trash. `DockRenderSlot.isUtility` now covers both, so `DockGeometry` continues to derive a single divider before the pair with no new layout code. `DockExternalPayload.trashItems` was renamed `stageableItems` and now feeds both drop targets.

Dragging out writes plain `.fileURL` pasteboard items plus a private `…DeeDock.shelf-drag` type naming the staged ids. Other applications see ordinary file references; DeeDock uses the private type to distinguish a staged reference from a Finder batch, so a Shelf item dropped on Trash reports **Remove from Shelf** and discards only the reference, while a Finder batch still reports **Move to Trash** and still calls `NSWorkspace.recycle`. Items already staged cannot be dropped back onto the Shelf. Security scope is held for the whole session and released when AppKit reports it ended. A completed drag deliberately does not remove the item.

Authored Swift Testing coverage: persistence round trip, corrupt storage reported without overwriting the stored bytes and blocking further writes until an explicit reset, an unknown document version failing rather than reading as empty, duplicate suppression and capacity reporting, explicit removal and clearing, drag-out leaving the item staged, a missing file staying listed as unavailable, security-scope release exactly once and only when acquired, and four-edge projection asserting Shelf-then-Trash order with a single divider before the pair. Deterministic SwiftUI previews cover the empty and badged tile plus the panel's populated, empty, error, and reduced-transparency states; none touch real preferences or resolve real bookmarks.

`xcodebuild build` and `xcodebuild build-for-testing` both succeeded for the shared scheme, compiling the app and the unhosted `DeeDockTests` target. **No test cases were executed**, no preview was rendered, and the app was not launched.

The panel list animates insertions and removals with a snappy spring, falls back to a plain fade under Reduce Motion, and transitions the header symbol and count. Selection follows Finder list conventions — replace, Command-toggle, Shift-extend, ⌘A — plus a rubber band swept over empty space. `ShelfSelection` holds that arithmetic as pure functions so it is testable without a window. The sweep overlay declines every point inside a row and the trailing `NSScroller.scrollerWidth` strip, so row presses and scroller drags are unaffected. A drag starting inside the selection carries all of it; one starting outside carries a single row.

### Required hands-on acceptance

- Drop a Finder selection on the tile. Confirm the badge updates on every display's dock and the files stay where they were on disk.
- Open the panel from a second display and confirm identical contents.
- Drag one row into a Finder window and into a full-screen app. Confirm the item remains staged both times.
- Drag the tile itself into Finder and confirm every staged item arrives in one drop.
- Drag a staged item onto Trash. Confirm the label reads **Remove from Shelf**, the item leaves, and the file is still on disk.
- Drop the same batch from Finder onto Trash. Confirm it still reads **Move to Trash** and still trashes.
- Quit and relaunch. Confirm items persist and still drag out, which exercises bookmark resolution across launches.
- Move a staged file in Finder, reopen the panel, and confirm the item reads as unavailable, Remove still works, and nothing is purged automatically.
- Turn Shelf off in shared defaults and on as a per-display override. Confirm the tile appears on that display only, the divider stays correct, and no layout jump occurs.
- Exercise all four edges: the panel places inward and stays on screen, and the divider sits before the Shelf/Trash pair.
- Focus Dock: arrow to the Shelf, Return to open, Up/Down to select, Delete to remove, Escape to return focus to the dock.
- VoiceOver: tile label, count value, and actions; panel rows exposing Remove from Shelf and Show in Finder.
- Reduce Motion (panel cross-fades without sliding) and Reduce Transparency (opaque panel).
- Confirm folder stacks still open, place inward on four edges, dismiss on outside click, Escape, sleep, and display disconnect, and return focus. Opening a stack must close an open Shelf and the reverse.
- With auto-hide on, confirm a Finder drag reveals the dock and holds it while the Shelf is targeted, then hides after the drag ends.
- Fill the Shelf past 50 items and confirm the overflow is reported rather than silently dropped.
- Sweep a rubber band across empty space and confirm it selects the rows it touches in both sweep directions, that it never starts on a row, and that the vertical scroller still drags normally.
- Command-click, Shift-click, and ⌘A. Confirm a drag from inside a multiple selection carries every selected item in one drop, and a drag from an unselected row carries only that row.
- Press inside a multiple selection and release without moving: the selection must collapse to that one row.
- Delete with several rows selected removes all of them. Escape drops a multiple selection before it closes the panel.
- Add and remove items with the panel open and confirm rows animate in and out, then repeat with Reduce Motion enabled and confirm the animation degrades to a fade.

## Settings: Features

Added on 2026-09-04. `SettingsSelection` gains a `features` case beside `general` and `modes`, so Features sits above the Defaults section with a `puzzlepiece.extension.fill` tile in pink-to-magenta, a hue no other pane uses. `FeaturesSettingsPane` carries Session Capsules and Shelf cards, the Trash card moved out of Behavior, and the whole former Previews pane including its Window Access and Screen Recording permissions. `SettingsCategory.previews` is gone, and its two string-catalog entries with it.

Everything in Features is app-wide by design, which is the reason it sits where it does: panes under Defaults describe how a dock looks and where it sits, so a display can override them; a feature is on or off for DeeDock as a whole. `showSessionCapsules`, `showShelf`, `showTrash`, `confirmBeforeEmptyingTrash`, and the seven `windowPeek*` fields are absent from `DockSettingField` and `DockSettingsOverrides`. They remain on `DockSettings`, so `resolving(_:)` still carries them into every dock's effective settings — it simply copies the shared value instead of consulting an override. Stored bytes naming a retired override decode and are ignored rather than rejected. `DockSettingField.windowPeekFields` is gone, and a Window Peek preset now always writes shared settings.

`settingsPreviewDisplayRequest` became `settingsFeaturesRequest`, a Bool: Window Peek's "open settings" action has no display to select any more, so it selects Features.

## Shelf: list behavior

Added on 2026-09-04, after the first Shelf slice.

Quick Look replaces the generic type icon. `ShelfThumbnailLoader` asks `QLThumbnailGenerator` for each item's own artwork at the panel's backing scale while the item's security scope is held, caches it by item identity, and cancels every pending request when the panel closes. Items keep the workspace type icon until their thumbnail arrives, then cross-fade.

`ShelfDocument` gained `sort` and `presentation`, both defaulted when absent, so the panel reopens the way it was left. Arrangement is Date Added (newest first), Name (natural order, A to Z), or Smart. Layout is a List or a Grid of thumbnails for the two flat arrangements. Smart temporarily uses a grouped list and preserves the stored List/Grid choice for later.

Double-clicking an item opens it through `NSWorkspace.open(_:configuration:completionHandler:)`, holding its scope until the open completes and reporting a failure in the panel. The context menu adds Open, Show in Finder, Copy (file references, so pasting in Finder copies the files), Select All, Remove from Shelf, and Clear Shelf, each with an icon and each naming how many items it acts on. Keyboard gains Return to open, ⌘R to reveal, and ⌘C to copy.

Subtitles now read as the enclosing folder and a relative staging time. In grid layout the remove button is layered after the drag source so it keeps its own clicks, the same fix the list row needed.

## Semantic Stacks

Implemented on 2026-09-04 for pinned folder stacks and the shared Shelf. `FoundationModelsSemanticStackOrganizer` uses `SystemLanguageModel.default`, typed `@Generable` output, `@Guide` constraints, greedy generation, and streamed partial snapshots. The prompt supplies numbered metadata records only. It never supplies file contents, URLs, bookmark data, or a request to produce JSON.

Folder Smart is a third per-pin presentation. It groups up to 60 children ranked by modification date and adds the rest to More Items. Shelf Smart is a third persisted arrangement. It groups every available staged item and adds unresolved references to Unavailable. Groups preserve model order, items inside them use natural name order, and incomplete output is repaired so each item appears once. A live generation keeps unassigned items in Organizing; unavailable models and generation failures retain Smart, show an alphabetical fallback, and offer Retry.

The organizer caches completed results for the process lifetime using source identity plus a metadata fingerprint. Folder changes and Shelf edits create a new request, cancel current work, and reject stale snapshots. Panel close and presentation changes also cancel generation. Reduce Motion removes section movement, and VoiceOver receives one completion or failure announcement rather than every streamed update.

When the Shelf is visible and Smart remains selected, startup and persisted Shelf edits schedule a silent refresh after a 500 ms debounce. A newer edit cancels the older request. Warm-up skips unavailable models, fewer than four available items, and Low Power Mode; it never presents an error. Identical active requests share one Foundation Models generation, so opening the Shelf while warm-up is running joins the same stream and the panel retains responsibility for progress, fallback, Retry, and accessibility announcements.

## Session Capsules


DEE-13 extends this flow with manual breadcrumbs, editable saved notes, dated source previews, and separate return actions. See [breadcrumb validation and manual acceptance](BREADCRUMBS.md). Compilation is recorded there separately from native acceptance. DEE-13 remains In Progress until native review.

Implemented on 2026-09-04 as an app-wide, user-initiated checkpoint feature. Its trailing collection tile appears before Shelf and Trash, carries the saved-capsule count, opens from a pointer click or Focus Dock Return, and can be disabled under Features. Every approved checkpoint is also projected before that tile as its own temporary Dock item using the user-approved continuation title; selecting it opens that capsule directly, and deleting it removes the item. Saved Dock items and collection rows expose matching Resume and Delete context menus, with the existing confirmation before deletion. One shared `SessionCapsuleController` persists at most 30 approved capsules under `dock.session-capsules.v1`, independent of displays. Invalid versions, duplicate identities, empty required text, and oversized collections are rejected rather than read as an empty collection.

Creating a capsule discovers eligible visible windows through public ScreenCaptureKit metadata and excludes DeeDock, nonstandard layers, and tiny surfaces. The user explicitly chooses up to twelve windows. The feature then performs serial one-shot window capture, accurate on-device Vision OCR with automatic language detection, and Foundation Models 2 multimodal generation using `Attachment(CGImage)`. `FoundationModelsSessionCapsuleComposer` uses `SystemLanguageModel.default`, an `@Generable` response, `@Guide` constraints, greedy `GenerationOptions`, and a 500-token response limit. Window titles, OCR, and images are explicitly treated as untrusted data; no prompt asks the model to return JSON. If Apple Intelligence is unavailable or generation fails, metadata creates a useful editable fallback draft.

The approval screen exposes generated title, summary, unfinished tasks, selected window references, and an optional personal note. Only Save writes. `SessionCapsule` remains the sole persistent record. Ordinary capsules discard screenshots and OCR after generation or cancellation. DEE-13 adds optional, bounded historical text excerpts to explicitly saved breadcrumbs; screenshots still remain transient. Resume resolves saved bundle identifiers through Launch Services, reopens missing apps, and asks the existing public Accessibility service to raise the first exact process/title match. If exact window control is unavailable, it activates a referenced app. Window geometry is never changed.

`WindowContextCapturing` and its display-safe candidate/snapshot values are intentionally independent of capsule state and persistence. This is the prepared seam for Window Scout: it can reuse current-window discovery, image capture, OCR, cancellation, and privacy boundaries without inheriting the capsule workflow.

Authored Swift Testing coverage checks approved-data persistence without capture fields, rejection and byte preservation for future document versions, draft trimming, and default decoding of the new feature setting. The app and test-source compilation results are recorded after final verification; test cases were not executed.

Remaining hands-on acceptance:

- Grant and deny Screen Recording from the capsule flow; verify the system prompt is never shown without the explicit Allow action and that the expected restart behavior is clear.
- Select titled and untitled windows across multiple apps, protected content, multiple displays, Spaces, and full-screen apps. Confirm discovery, selection limits, progress, cancellation, and transient-memory behavior.
- Review generated and fallback drafts in different system languages. Verify structured fields are grounded in visible context, editable, keyboard accessible, and never saved before approval.
- Save, reopen, delete, and resume capsules across an app restart. Exercise Resume and Delete from both context-menu locations. Confirm exact-window raising where Accessibility is usable and app-only fallback where the sandbox or permissions prevent it; confirm no window geometry changes.
- Exercise all four dock edges, auto-hide, another open popover, display disconnect, sleep/wake, Reduce Transparency, VoiceOver, and Focus Dock focus return.

Authored Swift Testing coverage covers Smart persistence, metadata loading, output normalization, duplicate and unknown item numbers, omitted items, stable alphabetical repair, and a fake streamed organizer. Tests do not invoke Apple Intelligence. The focused unsigned DeeDock Debug build compiles against the macOS 27 Foundation Models SDK. Live generation, model-unavailable UI, keyboard movement across groups, multi-selection while groups stream, and VoiceOver announcements still need hands-on acceptance.

### Required hands-on acceptance

- Confirm screenshots, PDFs, and images show their real Quick Look thumbnails, and that an unpreviewable file falls back to its type icon without an empty gap.
- Double-click an item and confirm it opens in the right application; double-click an unavailable one and confirm the panel reports it instead.
- Exercise every context-menu command with one item selected and with several, confirming the counts read correctly and each command acts on the whole selection.
- Switch Sort and Layout, close and reopen the panel, then restart DeeDock, confirming both choices persist.
- Confirm Copy pastes real files in Finder, not text.
- Confirm the grid layout's remove button is clickable and that rubber-band selection still works between grid tiles.
- Open Settings and confirm Features sits below General, that Behavior no longer shows Shelf or Trash, that Previews is gone, and that searching for "shelf", "trash", "peek", or "permissions" finds Features.
- Confirm a display's Use Defaults and the Customized pills no longer mention any feature, and that toggling a feature changes every display's dock at once.


## Spring-loaded folders and file previews

Implemented on 2026-09-04. Pinned folders accept native spring loading for file URL drags. Folder rows use the same AppKit protocol to descend through real subfolders inside the existing popover. Back and Delete return through the browsing history. Opening a stack by drag does not grant keyboard focus; an explicit click inside a folder or Shelf panel enables its keyboard commands.

File drops copy into the targeted folder. Private pin drags remain pin edits, and unsupported file promises remain rejected. The copy worker retains source and destination access through completion and does not overwrite existing entries. It preflights the batch for collisions and recursive destinations, then copies serially. Filesystem changes can still cause a later item to fail; the reported error includes the number already copied. Dismissal does not cancel an accepted filesystem operation. The destination dock receives copy errors even after the popover closes.

Folder stacks and the Shelf embed `QLPreviewView`. Select a file and press Space, or use the Quick Look context-menu or accessibility action. Space and Escape return to the list; arrow navigation updates the preview. The preview retains its file-access lease until the native view closes. Movie previews do not autoplay. Folder stack clicks now select, and double-click or Return opens. Aliases and packages remain leaf items.

The focused unsigned Debug app build succeeded against the macOS 27 SDK. The first sandboxed attempt could not access the installed Metal toolchain; the build succeeded outside the command sandbox. No tests, previews, automated visual checks, or app launch were performed. The existing Xcode configurations have `ENABLE_APP_SANDBOX = NO`; sandboxed filesystem acceptance is not established by this build, and those settings were not changed.

Required hands-on acceptance:

- Drag files from Finder over a pinned folder, wait for spring loading, descend at least two subfolders, and copy onto a folder row and into empty background space. Confirm the originals remain and the target files are correct.
- Repeat from the Shelf, from another folder stack, across displays, and with all four dock edges and auto-hide enabled. Confirm spring loading does not activate DeeDock and that dragging out retains readable file access after the source popover closes.
- Leave a target before it springs open, cancel with Escape, and drop outside DeeDock. Confirm no late open, abandoned preview, or held dock remains. A manually opened stack stays open after a cancelled outgoing drag.
- Copy a mixed batch with an existing destination name, a recursive folder destination, an unreadable source, and a read-only destination. Confirm existing files are not replaced and partial failures identify the completed count.
- Preview images, PDFs, text, movies, an unpreviewable file, and a missing Shelf reference. Exercise Space, Escape, arrow navigation, context menus, and VoiceOver. Confirm a preview closes before its owning list and no application opens merely to preview.
- Exercise nested browsing, Back, Delete, Grid, List, and Smart while directory contents change. Confirm older directory loads and semantic results never replace the current directory.
- Close the popover during a large copy, remove its display, and exercise sleep/wake. Confirm the accepted copy completes or reports its error, and transient monitors and preview leases are released.
- Check Reduce Motion and Reduce Transparency, including drag feedback, keyboard selection, and the embedded Quick Look view.

## Action Tiles

Implemented app-wide shortcut pins, discovery when Action Tiles settings appear, a Reload control, ordering, one active run per tile, file-drop input, and keyboard activation. Pins store stable Shortcuts UUIDs under `dock.action-tiles.v1`. Corrupt or unknown documents block edits until an explicit reset. Execution state is transient and is never replayed after launch. Native source grants are retained until the helper exits. CLI output uses temporary files to avoid pipe backpressure; ordinary shortcut output is discarded, so the shortcut owns saving or displaying results.

Xcode MCP `BuildProject`, with `buildForTesting: false`, built the app successfully with no errors. Shortcut listing was inspected to confirm identifier parsing; no shortcut was executed. No tests or native UI acceptance were run.

Remaining hands-on acceptance: pin and reorder shortcuts, restart, rename or remove a shortcut externally, exercise one and multiple dropped files from Finder and the Shelf, concurrent runs of different tiles, duplicate activation of a busy tile, helper errors, interactive shortcut prompts, cancellation, shutdown, keyboard navigation, VoiceOver, four dock edges, auto-hide, and reduced accessibility effects. Cancellation stops the CLI but cannot undo shortcut side effects. Sandbox support remains limited by the project's existing configuration.

## Individual numeric setting resets, DEE-5

All 17 Settings sliders and their direct numeric fields offer factory reset when their value differs from the model default. Display factory reset preserves an explicit override; Use Shared Setting removes it. See the [numeric settings inventory](NUMERIC-SETTINGS.md) for coverage, deliberate exclusions, persistence paths, and pending hands-on acceptance. No tests or native UI checks were run for this issue.

## Sparkle updater, DEE-4

Direct builds include Sparkle 2.9.6, manual update commands in both menus, and an automatic-check preference in General. Sparkle owns consent, scheduling, and preference persistence. Scheduled discoveries remain available through the menu without activating the app. TestFlight uses a separate target and shared scheme, with updater code behind `DIRECT_DISTRIBUTION` and no Sparkle dependency. Both targets share version and identity settings in `Configuration/App.xcconfig`.

Superseded on 2026-10-04: the TestFlight target, its scheme, and the `DIRECT_DISTRIBUTION` flag were removed. DOKK needs Accessibility control of other apps, which the App Sandbox required by TestFlight does not allow, so every build is the direct build with Sparkle. The TestFlight results below are historical.

A new EdDSA key was generated in the local Keychain under account `de.benjaminkraatz.DeeDock`. Only the public key is in the project. No private-key export, release publication, or feed upload was performed. The configured GitHub Latest feed needs an `appcast.xml` asset in the first Sparkle-enabled release. Existing v0.1.1 installations require a manual upgrade to that release. See [release instructions](UPDATES.md).

Initial validation on 2026-09-05:

- `xcodebuild` Release builds of the `DeeDock` and `DeeDock-TestFlight` schemes succeeded with `CODE_SIGNING_ALLOWED=NO`, using Xcode 27. No tests, app launches, or previews were run.
- The direct bundle links and embeds `Sparkle.framework`. Its generated Info.plist contains the expected HTTPS feed, public key, and `SUAutomaticallyUpdate = false`.
- The TestFlight bundle has no Sparkle framework, helpers, executable load command, or updater Info.plist keys. Both bundles report `de.benjaminkraatz.DeeDock`, version `0.1.1`, build `7`.
- All five new English and German packaged strings match the source catalog. The shared catalog also contains these strings in TestFlight, but its updater views and controller are compiled out.
- The builds emitted the App Intents metadata notice that extraction was skipped because there is no AppIntents.framework dependency. This did not fail compilation.

Local artifacts are under `/tmp/DeeDock-DEE4-Build/Build/Products/Release/`: `DeeDock.app` and `TestFlight/DeeDock.app`. Build logs are `/tmp/dee4-direct-build.log` and `/tmp/dee4-testflight-build.log`. These unsigned products prove compilation and bundle separation, not Developer ID signing, notarization, or TestFlight upload acceptance. The existing sandbox and entitlement settings were preserved.

Remaining acceptance requires an authorized signed older-to-newer update through a staging feed: download, signature verification, installation, relaunch, saved configuration, user consent, automatic-check persistence, offline failures, invalid signatures, read-only locations, menu availability during an active check, and background focus behavior. Exercise English and German UI, keyboard operation, and VoiceOver. Verify the TestFlight archive separately before an App Store Connect upload. No end-to-end update or hosted acceptance is claimed.

### DeeDock-owned update UI

The direct app now constructs `SPUUpdater` with a complete `SPUUserDriver` implementation. The standard Sparkle controller and user driver are not instantiated. The custom SwiftUI window uses DeeDock artwork, a tinted header, native release notes, progress, and phase-specific actions. General Settings shows the installed version and build number, plus separate automatic-check and automatic-installation controls. Automatic installation defaults to on. All app-owned copy is in the English and German string catalog.

The driver covers automatic-check consent, manual checking and cancellation, scheduled and user-initiated offers, informational-only updates, already downloaded or installing updates, critical and major upgrades, release-note download failures, no-compatible-update reasons, download and extraction progress, errors, restart decisions, termination retries, and completion. A pending response is consumed before invoking Sparkle. Action generations reject stale clicks, and release-note tasks discard cancelled results.

Closing a check cancels it. Closing download or extraction progress hides the window and keeps the menu action available. Closing a ready installation uses the explicitly explained Install on Quit behavior; its Cancel action instead stops that installation. Scheduled offers never activate DeeDock. User-initiated checks and reopening the window do activate it. macOS may still present an administrator authorization dialog during installation.

Release notes render as native attributed text, including emphasis, lists, and HTTPS links. HTML does not load scripts, remote styles, media, or external entities. Parsing has a 512 KiB input limit and runs off the main actor. Unsupported content can be opened through the original HTTPS release-note link. System-profile sharing is disabled through Sparkle's API.

The custom direct and TestFlight Release app builds succeeded with signing disabled. Inspection of the direct executable's undefined symbols found `SPUUpdater` and no `SPUStandardUpdaterController` or `SPUStandardUserDriver`. TestFlight still has no Sparkle load command, bundle resources, updater Info.plist keys, or custom-driver/window symbols. All 61 packaged update strings match the English and German source catalog in both targets. Build logs for this revision are `/tmp/dee4-custom-direct.log` and `/tmp/dee4-custom-testflight.log`.

Follow-up validation on 2026-09-05: unsigned Debug builds of both schemes succeeded after adding the version display and automatic-installation preference. The direct bundle reports version `0.1.3`, build `9`, and `SUAutomaticallyUpdate = true`; the TestFlight bundle reports the same version and build with no Sparkle update keys. The built English and German resources contain the new Settings copy and version-aware up-to-date messages. `jq empty`, `plutil -lint`, and `git diff --check` also passed. No tests, previews, app launch, or staged-feed update was run.

No tests, previews, native UI checks, or signed installations were run. Added deterministic previews cover permission, a German download, release notes, ready-to-install, and failure. Remaining acceptance includes every driver phase through a staging feed, close/cancel/reopen behavior, stale and repeated actions, resumed installations, rejected signatures, unavailable release notes, incompatible macOS/hardware, delayed termination, background focus, window resizing, German text, keyboard use, VoiceOver, and reduced accessibility effects. Compilation and source inspection do not establish these runtime behaviors.
## DEE-2: primary dock and visible-window satellites

An opt-in, app-wide Features setting filters secondary docks' running-only app lists to apps
with visible layer-zero windows. Pins, folders, utility tiles, and all App Visibility choices
retain their normal behavior on every display, including the primary.
Finder is the one pin exception on filtered secondary docks: it requires a visible Finder
window on that display. Desktop windows are excluded and its saved pin is preserved. ScreenCaptureKit supplies metadata
only; largest frame overlap in Quartz coordinates selects a display. Saved pins are preserved. Missing permission or enumeration failure restores ordinary
dock contents; a disabled primary also restores ordinary contents everywhere.

One shared task refreshes at a three-second interval while multiple enabled docks and an
enabled primary make filtering useful. Workspace/display changes invalidate results. Sleep,
session suspension, disabling the feature, and shutdown cancel the task. Helper processes
inside a regular application's bundle map to that application; unrelated helper arrangements
remain unsupported. No screenshots, titles, or persistent window history are collected.

Native acceptance remains pending: window movement and spanning, app hide/minimize/restore,
Helium helper ownership, permission denial/revocation, empty satellites, primary reassignment,
mirroring, disabled primary, negative origins/scaling, Spaces, sleep/wake, and reconnects.
Finder window tiles and minimized-window home-display guarantees are outside this slice.
The focused Debug DeeDock app build succeeded on 2026-09-05 using derived data at
`/tmp/DeeDock-dee2-build`. Tests and automated visual checks were not run.

## App badges (DEE-10)

Implemented on 2026-09-07. Badge mirroring is an app-wide opt-in feature using the system Dock's `AXStatusLabel` attribute and existing Accessibility permission controls. The AX messaging APIs are public; Apple's Dock-specific badge attribute and notification behavior are not a documented cross-app badge contract. No screen capture, OCR, private framework, entitlement, or system preference change was added.

The focused Debug app build succeeded with:

```sh
xcodebuild -project DeeDock.xcodeproj -scheme DeeDock \
  -configuration Debug -destination 'platform=macOS' \
  -derivedDataPath /tmp/DeeDock-dee-10-build build
```

The build log is `/tmp/DeeDock-dee-10-build.log`. String catalog JSON, generated named interpolation symbols, compiled English/German badge strings, and the focused diff were inspected. No tests, app launch, automated visual checks, native permission changes, or performance profiling were performed.

Remaining native acceptance:

- Enable access, change/remove real app badges, revoke/regrant access, and verify stale text clears within the refresh interval.
- Check hidden system Dock, absent apps, closed pinned apps, custom badge artwork, and system Dock restart.
- Check all four edges, magnification, long labels, VoiceOver, idle fading, multiple displays, and no focus changes on hover.
- Check sleep/wake, screen sleep, session switching, all docks disabled, feature disable/re-enable, and shutdown cleanup.
- Measure idle cost and badge update latency before making performance claims. AX events coalesce at 150 ms; a five-second fallback remains active while enabled and awake. Failed scans clear the snapshot.

Issue: [DEE-10](https://linear.app/d-zwei/issue/DEE-10/mirror-application-notification-badges-through-accessibility).

Follow-up review fixes preserve the current resolved application URL for badge matching after app moves or bookmark resolution. AX messaging timeouts now apply to each queried handle, and observer registration has a one-second budget. Teardown releases the observer instead of issuing a removal call for every subscription. The focused Debug build passed again; log: `/tmp/DeeDock-dee-10-review-build.log`. Runtime acceptance remains pending.

GPT-5.6 Luna reviewed the PR with Extra High reasoning. Follow-up fixes also apply the artwork fade animation to badges, remove the silent 256-item cutoff, and track system sleep, display sleep, and inactive-session suspension independently. AX subscription registration is skipped when the element list is unchanged. The fallback scans the system Dock five seconds after the previous scan completes; profiling that cost remains a native acceptance task, not a verified performance result.

A second review pass identified cancellation overlap and all-or-nothing expiry for slow but valid scans. Replacement readers now wait for the previous task to release its observer. Complete scans use batches of 16 items with a cancellable 25 ms pause between batches, retaining per-handle timeouts without an overall data-scan cutoff. The fallback timer starts after completion, so slow scans do not queue periodic work. Observer registration retains its separate one-second budget and can fall back without discarding valid badge data.


## App Compare (DEE-16)

Implementation on `feature/dee-16` adds an app-wide Fusion tray, Window Peek card and keyboard
actions, an accessible picker, explicit capture and text review, typed on-device generation,
and editable drafts saved as text files through Shelf's existing reference contract.
See [App Compare](APP_FUSION.md) for API boundaries, retention rules, and model/state cases worth testing.

The user resumed implementation on 2026-09-07. Compilation does not establish native acceptance
and this issue must not be marked Done from the build result alone.

### Validation evidence

The focused Debug app build uses the existing `DeeDock` scheme, macOS 27 SDK and deployment
target, Swift 5 language mode, MainActor default isolation, and approachable concurrency.

```sh
xcodebuild -project DeeDock.xcodeproj -scheme DeeDock \
  -configuration Debug -destination 'platform=macOS' \
  -derivedDataPath /tmp/DeeDock-dee16-build build
```

The initial, review, and final corrected builds succeeded. A build of the new deterministic
preview data failed because its file lacked a CoreGraphics import. Adding the import resolved
that compiler error. Logs are `/tmp/DeeDock-dee16-build.log`,
`/tmp/DeeDock-dee16-review-build.log`, `/tmp/DeeDock-dee16-final-build.log` for the failed attempt,
and `/tmp/DeeDock-dee16-final-build-2.log` for the successful final build.

Catalog JSON and the diff passed structural checks. All 52 Fusion strings in the packaged
English and German resources match the catalog; named interpolation symbols were inspected.
The final build emitted only the App Intents metadata warning for a target without that framework. No tests, app launch, previews, automated visual checks,
permission changes, or real model/capture/save operations were run. Deterministic previews
cover input review and a retained draft after save failure; they were not rendered.

### Manual acceptance still required

- Compare two visible drafts; verify similarities/differences against the supplied text and check source citations.
- Create a checklist from notes and a reference; try one unreadable source with supplied notes and inspect the edit markers.
- Select two windows of one app, two apps, identical titles, overlapping windows, and windows on different displays. Reject duplicate selection and exercise remove/replace.
- Navigate through Peek while the tray stays open. Use the F shortcut, picker, Tab navigation, VoiceOver actions, and Escape. Verify focus returns to keyboard dock navigation or the previous app as appropriate, and hover never steals focus.
- Cancel discovery, capture, and generation; retry immediately; hide or discard during work; verify late results do not reappear. Check input expiry, sleep/wake, display sleep, and session lock.
- Close, rename, hide, or replace a source before capture. Deny/revoke Screen Recording access and exercise recovery in Settings.
- Disable Apple Intelligence, make the model unavailable, provoke a refusal, exceed the context budget, and exercise timeout/failure. Verify no fallback result appears and reviewed text remains available for intentional retry.
- Fail file writing, fill Shelf, use unrecoverable Shelf storage, and fail bookmark/reference saving. Verify the draft remains editable and any rollback failure provides the file location.
- Save, open the artifact, restart DDock, and reopen it from Shelf. Check the edited result, provenance, limitations, and native readability. Removing its Shelf reference must keep the file.
- Check bottom, top, left, and right dock edges, auto-hide, negative display origins, scaling, rearrangement, unplug/replug, Spaces, and full-screen apps.
- Check long English/German text, keyboard and VoiceOver operation, Reduce Motion's static equivalent, and Reduce Transparency's opaque background.

Known limits include OCR-only model input, incomplete visible context, title changes requiring
reselection, Apple API cancellation that may finish asynchronously, and Shelf's existing
UserDefaults durability contract. A crash between writing a file and adding its reference can
leave an unreferenced artifact. No runtime performance or model-quality claim is established.

Issue: [DEE-16](https://linear.app/d-zwei/issue/DEE-16), synced to [GitHub #20](https://github.com/benjamin-kraatz/DeeDock/issues/20).
## Settings restructure — sections and pages

Implemented on 2026-09-07. The Settings window follows the System Settings shape: the sidebar selects a section, the section's overview lists its pages without a duplicate header, and a page holds the controls. The detail column is a `NavigationStack`, so pushes get the window's own back button and title, and the stack empties whenever the sidebar selection changes.

Navigation model:

- `SettingsSection` replaces `SettingsSelection`: `general`, `dock`, `features`, `modes`, and `display(id)`. It owns the section's title, summary, artwork, tint, page groups, and search terms.
- `SettingsPage` replaces `SettingsCategory` and covers every leaf screen. `SettingsPage.dockGroups` is the display-scopable set, so the Dock section and a display profile offer exactly the same pages.
- Search matches a section when its own copy matches or when any page under it does, so a control two levels down still surfaces the way to reach it.

Regrouping (values, defaults, and persistence are unchanged):

- General → About, Updates (direct distribution only), Menu Bar Icon, Login & Startup.
- Dock → Appearance, App names, Background & Fading, Position, Behavior, App visibility. App visibility left the Behavior pane for a page of its own; background and idle fading left Appearance.
- Features → Shelf & Trash, Session Capsules, App badges, Window Peek, Focus Sessions, Action Tiles, Multi-monitor docks, Permissions. The Window Peek permissions card became its own page so it stays reachable when unreadable settings freeze the rest.
- A display's overview puts its name in the window title and its connection state beside the Show Dock switch.

Focus Sessions and Action Tiles are omitted from the overview when no coordinator provides them, rather than shown disabled.

New shared views: `SettingsPageScaffold` (the shared content column), `SettingsLinkRow`/`SettingsLinkCard`, `SettingsOverviewView`, `SettingsPageView`, and `SettingsContext`, which carries the stores and controllers a page needs. `GeneralSettingsPane`, `FeaturesSettingsPane`, `SettingsDetailView`, and `SettingsCategoryRow` are gone; `PreviewsSettingsPane` is now `WindowPeekSettingsPane`.

Navigation labels and Features subtitles were added with English and German values; `settingsSelectCategory` was removed.

The Debug app build succeeded with `xcodebuild -project DeeDock.xcodeproj -scheme DeeDock -configuration Debug build`. The `DeeDockTests` target does not build in this checkout for reasons unrelated to this change: it fails the same way before and after, on `ActionTilesController`, `DockBadgeController`, `DockFilePreviewItem`, and `FolderFileDrop` being out of the test target's scope.

Remaining native acceptance:

- Launch the app and walk every section and page: back button, window title, keyboard navigation, and the search field filtering sections by a page-level term.
- Confirm a display overview edits only that display, that overridden rows still show their inheritance status and per-field reset, and that Use Defaults still clears a profile.
- Check Reduce Motion and Reduce Transparency, VoiceOver over the overview rows, long translated titles, and light/dark appearance.

The final settings window uses a singleton SwiftUI `Window` scene, native `NavigationStack` back navigation, and the standard sidebar toggle to keep the toolbar height consistent. All app Settings entry points open this window. Native menus, segmented controls, and numeric text fields replace custom capsule controls. Repeating overview headers and custom row hover fills are removed. The user accepted the final appearance and toolbar height on 2026-09-07. The final Debug app build and diff checks passed; no tests or automated visual checks ran during this polish pass. The broader accessibility and display-specific checks above remain unverified.

## DEE-78: Launcher scroll restoration

> The Back to Dock flow below was retired by [DEE-121](#dee-121-dokk-hub). Scroll restoration now
> applies to the Hub's Apps tab, per display.

Ordinary app grid and list browsing retain a per-display offset in memory across dismissal.
Changed browse controls, grid column counts, or ordered app sections start at the top.
Query changes and file-action adoption clear the saved offset. Optional suggestions can
shift the restored location slightly when their section height changes.

Validation on 2026-09-13: the focused Debug build succeeded with
`xcodebuild -project DeeDock.xcodeproj -scheme DeeDock -configuration Debug -derivedDataPath /tmp/DeeDock-dee78-build build`.
The log is `/tmp/DeeDock-dee78-build.log`. Warnings came from unchanged Clipboard Museum,
Quarantine, and Dock Badges code. `git diff --check` passed.

Hands-on acceptance is pending. No tests or automated visual checks were run.
Check both layouts, category and letter grouping, Escape and outside-click dismissal,
query and filter changes, changed app results, keyboard navigation after reopening,
optional suggestions, Reduce Motion, and independent positions on two displays.

Follow-up on 2026-09-29: on installed 0.11.0, the current browse layout retained its scroll
offset across Back to Dock and reopen. A nonmatching query showed zero results, and clearing
it restored browsing at the top. The other scenarios above remain pending. See
[current evidence](ACCEPTANCE-GAPS.md#current-evidence) for the observed values and environment.

## DEE-8: App Launcher

> Retired by [DEE-121](#dee-121-dokk-hub). The panel that expanded the dock, its transition, and
> the Compact style no longer exist. The launcher content lives on in the DOKK Hub's Apps tab. The
> record below describes the retired presentation and stays for history.

Implemented from DEE-8 and its September 7 clarification. A permanent utility tile expands
its existing dock panel on the source display and reverses the transition on dismissal. The
launcher includes ordinary app search, grid and list views, running/pinned/recent filters,
name/recency/frequency sorting, category/initial grouping, persistent DDock launch history,
explicit on-device Robi suggestions, and the `do a barrel roll` Easter egg. The
[launcher reference](LAUNCHER.md) records controls, data sources, and discovery limits.

Validation on 2026-09-07:

- The focused Debug app build succeeded with Xcode 27, macOS SDK 27, Swift 5 language mode,
  MainActor default isolation, and Approachable Concurrency. Command:
  `xcodebuild -project DeeDock.xcodeproj -scheme DeeDock -configuration Debug -derivedDataPath /tmp/DeeDock-dee8-build build`.
  Log: `/tmp/DeeDock-dee8-build.log`. The final build reports only the skipped App Intents
  metadata extraction warning.
- `git diff --check`, String Catalog JSON parsing, and project-file plist validation passed.
  All 53 launcher keys are present in the packaged English and German resources. Plain values
  match the catalog, and the count entry has correct singular/plural variants and `lld` values.
- Regression test cases were added for search normalization, aliases, typo matching, ranking,
  display bounds, history persistence, corrupt-history preservation, and excluding hide actions
  from recent opens. Existing service fakes now return the primary action's outcome.
- `build-for-testing` was attempted solely to compile the app and test sources; no test was
  executed. The test target remains blocked by existing source membership omissions:
  `FolderStackState` refers to `DockFilePreviewItem` and `FolderFileDrop`, but their files are
  absent from the test target. Those references and omissions also exist in the starting
  commit `8454d4d`. The existing missing-dependency warning for `DeeDockTests` → `DeeDock`
  remains. Log: `/tmp/DeeDock-dee8-test-compile.log`.

Computer-based native checks were subsequently authorized and performed on the built app:

- Opened the launcher, typed `calculator`, selected with Down, and launched Calculator with
  Return. Confirmed Calculator's native window. Repeated keyboard input after a clean restart.
  Fixed the panel's key-window handoff and hosting view's keyboard-focus eligibility.
- Inspected grid and list layouts, category grouping, pinned and recent filters, empty results,
  and the Easter egg. Corrected cramped grid labels and invisible formatting in localized search.
- Removed helper bundles, cache bundles, and incompatible device builds from discovery. The
  observed collection changed from 233 entries to 153 user-facing apps.
- Confirmed Calculator appears in Recent after restarting DDock, alongside existing history.
- Exercised on-device Robi. Tightened overly broad suggestions with a final candidate review;
  `edit photos` returned Photos in the final build. Editing an active request cancelled it and
  returned to ordinary search. The busy control exposes a Cancel button to accessibility.

Tests were not executed. These checks do not establish complete search coverage or all native
accessibility/display combinations. Remaining hands-on acceptance includes:

- Open and close from all four dock edges, including secondary displays with negative origins.
  Check the material and frame transition against the intended macOS launcher reference.
- Exercise search-field focus, arrows, Return, Command-F, Tab, Escape, input-method composition,
  menu selection, clicking outside, failed opens, and restoration of the previous app.
- Check discovery with Spotlight disabled, apps outside standard directories, aliases, moved
  apps, duplicate bundle identifiers, uninstalls, and a large application collection. Measure
  discovery time and search latency before claiming performance.
- Verify successful opens appear in Recent across restart while hide actions and failed opens
  do not. Exercise the history-clear confirmation and corrupt-history recovery.
- Check Robi on an eligible Mac with Apple Intelligence enabled, unavailable, and not ready.
  Confirm cancellation after typing and dismissal, and assess suggestions for several tasks.
- Exercise VoiceOver, Reduce Motion, Reduce Transparency, light/dark appearance, Spaces,
  full-screen apps, display disconnection, and sleep/wake during an open or closing launcher.

Changes are uncommitted. The issue has not been closed or marked accepted.

## DEE-11, DEE-14, DEE-23, DEE-25: removed

Window Watch (DEE-11, DEE-25) and window portals (DEE-14, DEE-23) were removed in DEE-147. Nobody
used either feature, so the code, settings, strings, analytics events, and acceptance notes went
with them.

## DEE-15: window search, removed

Find a Window (DEE-15) was removed in DEE-156. Its window, shortcuts, capture and image search,
strings, analytics events, and reference document went with it. The live-window and
saved-capsule matching it shared with the Hub search remains; see
[DEE-156](#dee-156-find-a-window-removed).

## DEE-12: files through Window Peek

`feature/dee-12` adds delayed file-drag Peek, destination selection, a retained file handoff panel,
copy-only outgoing native drags, explicit clipboard references, and serial app-level open requests.
An exact Accessibility window can be activated deliberately. Capture-only cards and missing window
access retain a labeled app-level fallback. No cross-process synthetic drop or app-specific attachment
integration is claimed.

Focused Debug app builds with Xcode 27 succeeded during implementation. The initial build reported
existing unused-value warnings in LauncherPresentationController and DockBadgeController; App Intents
metadata extraction also reports that this target has no AppIntents dependency. No tests, app launch,
or automated visual checks ran. Native acceptance remains open.

See [file handoff controls, API findings, state cases, and manual checklist](WINDOW-FILE-HANDOFF.md).

DEE-12 final implementation check on 2026-09-08: the focused Debug build passed with
`xcodebuild -project DeeDock.xcodeproj -scheme DeeDock -configuration Debug -destination
'platform=macOS' -derivedDataPath /tmp/deedock-dee12-build build CODE_SIGNING_ALLOWED=NO`.
All 28 new handoff keys matched their compiled `en.lproj` and `de.lproj` resources.

## DEE-17: badge memory and Focus digest

Implemented on `feature/dee-17`. Badge details show explicit checked baselines and numeric net changes, keeping clear, text and unavailable observations separate. The existing DEE-10 reader supplies all observations. Opt-in collection followed Focus Session boundaries and retained bounded digests with source activation and deletion controls. DEE-148 removed that digest with Focus Sessions.

See [Badge memory](BADGE_MEMORY.md) for observation reliability, identity, retention, model/state cases and the manual checklist. A focused unsigned Debug app build passed after correcting an Int64-to-Int argument for a generated localized string. Tests, previews, automated visual checks and native acceptance were not executed. Keyboard/VoiceOver, badge hit regions, permission loss, all dock edges, multiple displays, Spaces, sleep/restart and actual source badge behavior remain unverified. Compilation alone does not make DEE-17 Done.

DEE-17 validation after integrating `origin/main`: the focused unsigned Debug app build passed, including the scan-boundary fix. Command: `xcodebuild -project DeeDock.xcodeproj -scheme DeeDock -configuration Debug -destination 'platform=macOS' -derivedDataPath /tmp/DeeDock-dee17-build CODE_SIGNING_ALLOWED=NO build`. Log: `/tmp/DeeDock-dee17-build.log`. All 43 badge-memory keys matched the compiled English and German `Localizable.strings` resources. No tests or native checks were run.

GPT 5.6 Luna at Extra High reviewed DEE-17 and found five defects. Corrections prevent first samples after relaunch from recreating deleted app history, retain per-session exclusions for deleted digest rows, seed first Focus observations without counting a change, cover the full possible badge width with the details hit target, retain the Focus deadline through startup completion, and enforce the 4 MB limit before writing. The review did not run tests or native checks. A focused unsigned Debug app build passed after the corrections.

### DEE-12 review and main integration

GPT 5.6 Luna at Extra High reviewed the file-routing implementation. Follow-up changes cancel an
unfinished dwell on every icon exit and retain the operation advertised during each target visit.
If a window-selection destination becomes unavailable before release, the drop reports an error
instead of opening files at app level. The Peek affordance now checks running state explicitly.
The review also inspected exact AX token transfer, source grants, ordering, native destination
registration, and outgoing copy-only drags. This was static review, not native acceptance.

Merged `origin/main` into `feature/dee-12` in the same worktree and resolved the String Catalog and
acceptance-note conflicts. Every catalog entry from both branches was preserved. The merged Debug
build passed at `/tmp/dee12-merge-build.log`. The build after review fixes passed at
`/tmp/dee12-review-build.log`, with only the App Intents metadata-extraction notice in that final
incremental build. Tests and automated visual checks were not run.

## App launch animations

Appearance includes Classic Bounce, Spring, Pulse, Wobble, Flip, and Indicator only.
The gallery previews the production motion without launching an app. Classic Bounce is the
default for new and existing settings; each display can override it or use the shared setting.
English and German copy is included in the String Catalog.

The shared application catalog emits a visual signal when DDock opens an app that is not
running. Activating or hiding a running app and opening documents keep their existing busy
feedback. Fast launches retain one animation cycle; slower launches repeat until completion,
then finish the current cycle. Failed launches clear their signal. Motion stops after 30 seconds
even if Workspace has not completed; the loading indicator remains until the request ends.
Hidden or faded docks and Reduce Motion suppress artwork motion. Removing a tile cancels its
visual task. Each edge directs the bounce into the display; layout and click targets stay fixed.

A focused unsigned Debug build of the DeeDock scheme passed. No tests or native visual checks
were run. Hands-on acceptance remains open for all five presets on all four edges, crowded and
magnified docks, rapid and slow launches, failures, simultaneous launches on multiple displays,
shared-setting persistence and reset, Reduce Motion changes, display removal, Spaces, full-screen
apps, and sleep/wake. Classic Bounce is a custom Dock-style animation; exact system Dock timing
parity has not been established.

### Live follow-up

Computer Use exercised the six gallery choices and captured distinct Spring, Pulse, Wobble,
Flip, and Classic Bounce poses. Calculator opened through pinned icons on a side dock and a
horizontal dock. The captured real-launch frames did not establish that Classic Bounce played;
that path remains an acceptance failure pending investigation, even though the gallery moved.

The check found closed apps incorrectly announced as unavailable. Their accessibility value now
uses the existing localized Not Running status. The Indicator only gallery choice also lacked
its loading indicator; the gallery now uses `DockIconPresentation` to preview the same artwork
and progress feedback as the dock. These corrections compile but still need a live recheck.

The final unsigned Debug app build passed. Focused ApplicationCatalogTests and DockSettingsTests
were attempted, including new launch-signal and settings-persistence regressions. No tests ran:
the test target fails to compile its existing DockInteraction dependencies because
ActionTilesController and DockBadgeController are missing. The new launch preset model is now
included in the test target's explicit sources.

The Mac locked during the check and Computer Use could not unlock it. Native rechecks, restoring
temporary test preferences and pins, Reduce Motion, per-display inheritance, slow launches,
failures, Spaces, full-screen apps, and sleep/wake remain open. No native acceptance is claimed
for those cases.

## DEE-22: individual Window Peek actions

Window Peek exposes per-window minimize/restore, cooperative close, move to display, rectangular
placement, and presentation-scoped geometry Undo. See [window actions](WINDOW-ACTIONS.md) for
controls, target validation, geometry policy, public API limits, and pending acceptance cases.
Focused unsigned Debug app compilation passed. Tests and automated visual checks were not run.
Native window actions, unsaved prompts, keyboard/VoiceOver, and multi-display behavior remain
unverified. DEE-22 must not be marked Done on compilation alone.

The staged DEE-22 tree also compiled independently of concurrent Peek sizing edits. Exported with
`git checkout-index` to `/tmp/dee22-delivery-source`, it passed the same focused unsigned Debug
build using `/tmp/DeeDock-dee22-delivery-build`. Log: `/tmp/DeeDock-dee22-delivery-build.log`.
The build reported existing Launcher and Dock Badges unused-value warnings and the App Intents
metadata-extraction notice. All 17 action keys matched compiled English and German strings.
Following menu feedback, unavailable actions are hidden and the explanatory footer is removed.

GPT 5.6 Luna reviewed DEE-22 at Extra High. Its timeout finding was fixed by preparing every
exact AX object before native access, including close buttons. The fullscreen concern is handled
as an explicit capability limitation: only app-advertised `AXFullScreen` metadata is read through
public AX queries, and missing state remains unavailable. The final staged-tree build passed
after these changes. No additional native acceptance is claimed.

## DEE-20: unified Launcher

Implemented on `feature/dee-20` in the existing worktree. The Launcher combines app metadata,
window titles, Capsules/Breadcrumbs including saved OCR, staged Shelf names, and pinned
Shortcuts. DEE-150 removed Dock Modes from search. See [Launcher controls](LAUNCHER.md#mixed-search) for ranking, evidence
labels, source limits, and action behavior. No persisted format or permission changes were added.

Focused unsigned Debug app compilation passed with Xcode 27.0, build 27A5252f, Swift 5 and the
project's MainActor default isolation, targeting macOS 27. Command:

```sh
xcodebuild -project DeeDock.xcodeproj -scheme DeeDock -configuration Debug \
  -derivedDataPath /tmp/DeeDock-DEE20-build CODE_SIGNING_ALLOWED=NO build
```

Local compilation log: `/tmp/DeeDock-DEE20-build.log`. This proves compilation only.
All 30 new String Catalog keys match the packaged English and German resources.
Deterministic mixed-row previews are provided but were not run.
Tests and automated visual checks were not run. Native keyboard/VoiceOver, IME composition,
four-edge layouts, narrow displays, focus restoration, Spaces/full-screen, permission changes,
sleep/wake, display reconnection, source deletion, file access, and Shortcut execution still
need hands-on acceptance. Do not mark DEE-20 Done on compilation alone.

### Search measurement

`python3 scripts/benchmark-launcher-search.py` compiles the production ranker with `swiftc -O`
and runs synthetic in-memory metadata on an Apple M4 with macOS 27.0. Dataset: 10,000 apps,
200 windows, 30 capsules, 50 Shelf references, and 30 pinned Shortcuts. Before DEE-150 the set also held 100 modes. Capsule
summaries contain 6,000 characters; matching consumes the existing bounded field prefixes.
Each query has one warm-up and 20 measured iterations. No files, live windows, permissions,
or models are accessed. Local output: `/tmp/DeeDock-DEE20-benchmark.log`.

| Query | Results | Median | p95 | Maximum |
| --- | ---: | ---: | ---: | ---: |
| `invoice` | 10,410 | 13.80 ms | 14.12 ms | 14.32 ms |
| `Invoice Tool 9999` | 37 | 48.27 ms | 49.51 ms | 49.66 ms |
| `invocie` | 10,000 | 46.60 ms | 47.79 ms | 47.93 ms |
| `büro` | 10,000 | 30.83 ms | 31.47 ms | 32.41 ms |
| `no-such-result` | 0 | 40.30 ms | 41.57 ms | 42.03 ms |

These numbers measure ranking, excluding the 120 ms debounce, discovery, main-actor snapshot
copying, localization resources, and native layout. They do not establish end-to-end typing
latency or discovery completeness. Shelf and capsule counts match their current store limits.

### Cases worth automated coverage when authorized

- Equal names across all six types remain distinct, with exact app matches first.
- Accents, aliases, width folding, invisible formatting, and transposed letters retain app matching.
- Older ranking tasks cannot publish after query/filter changes, closure, or reopening.
- Provider completion preserves selected identity; deletion leaves no replacement Return target.
- Missing Shelf references, consumed/closed AX windows, and concurrent Shortcut
  runs fail through their original owners without activating another object.
- Saved OCR is historical evidence; metadata typing never calls capture or model services.
- Pagination keeps an existing selection visible, and empty-query app browsing retains grid/list.

### Delivery and review

[PR #42](https://github.com/benjamin-kraatz/DeeDock/pull/42) targets `main` from `feature/dee-20`.
GPT 5.6 Sol reviewed the PR at Low reasoning. It found that metadata refresh could clear the
busy state during a pending Shelf open. Refresh now refuses to run during an owned action, and
both refresh controls are disabled until the action completes. The reviewer confirmed no
remaining findings after inspecting the correction. Follow-up changes also keep the selected
row visible after asynchronous reordering and provide static preview states. Native acceptance
remains pending as described above.


### Search options follow-up

App filters, sorting, grouping, and grid/list layout now remain active with a search term,
including the Apps result type. Running, pinned, and recent filters restrict All types to that
app subset. Explicit non-app types ignore hidden app filters. App sections use the same cells
as browsing, followed by compact rows for other types. Keyboard order matches the displayed
groups and crosses partial grid rows without skipping the next section.

Sol Low reviewed this follow-up and identified a shared-cell action bypass. Search app cells
and their Open/Show in Finder menu actions now route through the typed search dispatcher,
preserving pending-action and stale-result guards. Ordinary app browsing keeps its existing
route. Focused unsigned Debug compilation passed; tests and native visual checks were not run.

The production-ranker benchmark was repeated with the same synthetic dataset and default
options. Query medians were 27.58 ms for `invoice`, 58.35 ms for `Invoice Tool 9999`, 57.80 ms
for `invocie`, 37.74 ms for `büro`, and 45.53 ms for `no-such-result`. Maximum measured time
was 112.76 ms. These measurements exclude debounce and native rendering; the original table
above records the earlier implementation. Output: `/tmp/DeeDock-DEE20-benchmark-followup.log`.
Filter intersections, history tie-breaks, grouping under pagination, grid/list keyboard movement,
and source changes during an app action remain cases for automated coverage when authorized.

Empty mixed-search results now occupy the full results area, with centered content and a
kind-neutral empty title and result count in English and German. Native visual verification
of this correction remains pending. Further subagent review was stopped at the user's request.

## DEE-27: explicit window focus

Historical record. Window Search (Find a Window) was removed in DEE-156; its mentions below describe the build at the time.

Settings commands now share one presentation path, including menu-bar and app commands, dock
context menus, Window Peek, Window Search, and onboarding. The scene registers its
actual native window. Existing windows are reused and deminiaturized. Presentation leaves menu
tracking before ordering the target and requesting app activation; an activation notification
reasserts key focus on that target. Requests end on confirmed focus, close, app deactivation,
selection of another app-owned window, supersession, or a two-second deadline. There is no
continuous polling or unbounded activation retry.

Welcome, Window Search, Badge Memory, explicit update presentation, Launcher, and Focus Dock
use the same presenter. Launcher close completions and search/memory focus restoration check
that no newer request has taken ownership. Passive hover, magnification, nonactivating preview
panels, and passive update presentation retain their existing paths.

The `WindowPresentation` debug log category records the source file, version, request identity,
foreground PID, app activity, window number, visibility, minimized/key/main state, and request,
activation, key-window, completion, and timeout events. Native reproduction is still needed to
identify the reported intermittent failure's exact entry point and notification ordering.

A focused unsigned Debug build of the DeeDock scheme passed. Tests, app launch, and automated
visual checks were not run. Native acceptance remains pending for Settings closed, open behind
another app, and minimized; menu-bar and dock context-menu entry points; welcome/search/update
windows; repeated opens without duplicates; opening during Launcher dismissal; keyboard input;
passive hover; multiple displays; other Spaces; full-screen foreground apps; and sleep/wake.

The macOS 27 SDK's `NSApplication.activate` contract states that activation can arrive later or
be denied. This implementation uses public activation and window ordering APIs, keeps existing
Space collection policies and window levels, and cannot guarantee a Space switch or placement
over another application's full-screen window. A timeout records an unresolved request rather
than forcing repeated activation. Compilation does not establish native focus acceptance.


### DDock's own icon while app windows are open

DDock stays an accessory app, absent from the macOS system Dock. Its own application catalog
adds the bundled app icon while Settings, Welcome, Window Search, Badge Memory, or an update
window is open. Window membership changes refresh all display docks without waiting for a
Workspace launch event. The running entry disappears after the last tracked window closes or
is explicitly dismissed. Minimized windows, app hiding, and windows behind other apps count;
dock panels, Launcher, and floating previews do not.

Clicking DDock's tile restores an existing owned window, even when DDock is already foreground;
it never hides the replacement dock as part of the ordinary app-icon toggle. DDock's own tile
bypasses secondary-display external-window filtering so its windows stay reachable without
capture permissions. Running-section hide/collapse settings and explicit user pins retain their
normal behavior. The temporary system Dock activation-policy implementation was removed.

Native validation remains pending for multiple windows, last-window close/reopen, minimized
window restoration, Cmd-H, passive updates and progress dismissal, secondary-display filtering,
section visibility, Spaces, and full-screen transitions. The focused unsigned Debug app build
passed. The new window tracker was added to the existing test target source list; tests, app
launch, and automated visual checks were not run for this correction.

## DEE-28: paste from Clipboard into Shelf

The Shelf icon's native context menu adds **Paste from Clipboard** after Open Shelf.
It accepts Finder file URLs, literal absolute paths, `~/` paths, newline-separated
path lists, and single-frame PNG or TIFF images. File URLs take precedence over
alternate representations on the same clipboard item. Separate items remain separate
imports. Web URLs, remote `file://` hosts, relative paths, and prose are unsupported.
Shell characters in a path remain literal. Blank lines are ignored.

The command takes a fresh snapshot during the native `paste:` action. It does not
replace clipboard contents. Shelf keeps its existing 50-item capacity and duplicate
suppression. Imports run one at a time across displays. Valid entries can succeed
when other entries fail, and failures appear in the open Shelf panel or the source
dock's existing error presentation.

`ShelfClipboardArtifacts` validates images off the main actor and writes exclusive,
user-readable PNG files in `Application Support/<bundle identifier>/Clipboard`.
Images retain pixel dimensions, transparency, and orientation. Saved images survive
restart, removal from Shelf, and Clear Shelf. A staging failure or cancellation
removes only the new image. A cleanup failure reports its retained path. The
app-wide import task finishes rollback when stopped; closing the menu or removing
its originating display does not abandon a save.

Limits are 100 clipboard entries, 1 MiB per text representation, 64 MiB of retained
image payloads per snapshot, and 40 million pixels per image. Each encoded PNG also
has a 64 MiB limit. Animated and multi-page images are rejected. Pasteboard providers
materialize data before AppKit returns it, so these checks cannot prevent the initial
provider allocation or guarantee that a third-party provider responds promptly.

File URL and image menu checks inspect advertised types only. Plain-text path
classification reads text when the menu opens and can trigger the macOS clipboard
permission prompt. The installed SDK exposes no metadata-only local-path detector.
Text paths are hidden while programmatic access is always denied; the VoiceOver
Paste action still attempts an explicit paste. File existence is checked at import
time, so a syntactically valid missing path offers the command and then reports a
failure. VoiceOver exposes a named Paste action without reading the clipboard during
SwiftUI rendering.

Validation: `xcodebuild -project DeeDock.xcodeproj -scheme DeeDock -configuration
Debug -destination 'platform=macOS' -derivedDataPath /tmp/deedock-dee28-build
CODE_SIGNING_ALLOWED=NO build` passed. Tests were authored for path parsing,
representation precedence, fresh reads, batch limits, mixed file results, image
persistence, and rollback. The new test file passed isolated `swiftc -typecheck`
against the built Debug app module, using Swift Testing's compiler plugin.

Building the existing `DeeDockTests` target remains blocked by missing source
membership for unrelated types such as `WindowActionCapabilities`,
`FocusSessionController`, and `BossFightConfiguration`. Those types are referenced
by existing test-model sources. No tests, previews, or automated visual checks were
run. The app was not launched for native acceptance.

Pending hands-on acceptance:

- Copy Finder files and folders, Finder paths with spaces and Unicode, and images
  from Screenshot and Preview. Confirm dimensions, transparency, previews, and drag-out.
- Change the clipboard between opening the menu and choosing Paste. Exercise empty,
  malformed, denied, oversized, missing-file, full-Shelf, and corrupt-storage cases.
- Check English and German text, VoiceOver, Control-click, all dock edges, auto-hide,
  multiple displays, and removal of the initiating display during an image import.
- Confirm actual macOS permission behavior for custom `paste:` dispatch and text
  classification. No machine privacy preferences were changed during development.

## Downloads and utility reordering

Downloads uses the existing folder stack with a stable built-in identity and a per-display grid/list preference. Downloads, Capsules, and Shelf share a per-display saved order. Pin persistence and Trash ordering remain separate. Ordinary Shelf drags reorder the tile; Option-drag retains bulk file export. Utility movement uses the shared native drag coordinator, floating icon, animated insertion gap, Escape cancellation, and edge scrolling. Insertion hit testing uses resting geometry so preview movement cannot move its own target.

Compilation is checked with the DeeDock Debug scheme. Tests and automated visual checks were not run. Native acceptance remains pending: opening and refreshing Downloads, file-access denial, grid/list persistence, drag and Escape on all four edges, crowded/scrolling docks, independent display ordering after relaunch, VoiceOver movement, Shelf Option-drag, Reduce Motion, auto-hide, Spaces, and display removal during a drag.

Folder sort options use fixed directions: modification date descending, natural name order ascending, and size descending. Files use metadata size. Folders use a finished contents total and never the directory-entry size. Missing date or size, and folders still being measured, sort last, with stable name/path ties. Selection survives reordering and reloads apply the current choice. Debug compilation checked; native menu, persistence, Smart groups, and keyboard navigation acceptance remain unrun. No tests or automated visual checks were run.

Folder item details use already-loaded type, size, and timestamps, plus measured folder counts, contents size, and optional media headers. List/Smart show a secondary line; Grid follows the sort selection; hover text exposes full paths, exact dates, item counts, folder totals, and media details. Incomplete walks say so. Absent metadata is omitted. Metadata-rich preview data is provided. Native layout, truncation, hover tooltips, localization, and VoiceOver acceptance remain unrun; no tests or automated visual checks were run.

## Folder stack media details (DEE-30)

List and Smart secondary lines, hover text, and VoiceOver values include image pixel size, PDF page count, and audio or video duration when those headers are available. Grid stays on the current sort detail. After the directory listing, `FolderStackMediaReader` uses ImageIO, PDFKit, and AVFoundation off the main actor. Results cache against path, modification date, and size. The folder access lease stays alive for the batch and cancels on navigation or dismissal. iCloud content that is not downloaded is skipped. Missing or unreadable metadata is omitted and never blocks browsing.

Compilation and tests were not run in this environment. Authored tests cover formatting, type detection, ImageIO/PDF/WAV readers, corrupt files, cache invalidation, and cloud-placeholder skipping. Native layout, hover, VoiceOver, iCloud placeholders, encrypted PDFs, and pointer-path timing remain unrun.

## Folder contents count and size (DEE-31)

Folder stack items now show a visible immediate-child count and a recursive contents size. The walk runs off the main actor, two folders at a time, and cancels when the current directory changes or the panel closes. Hidden files are omitted. Packages count as one item and contribute their contained file bytes. Aliases and symbolic links are leaves and are not followed. iCloud placeholders are measured from resource values only; the walk does not start downloads. Inaccessible descendants mark the total incomplete. A directory entry's own `fileSize` is never shown as a folder total.

Finished totals, including incomplete ones, participate in Size sort. Calculating folders stay last so selection and order stay put while numbers arrive. Results cache for the process lifetime against the folder's modification date.

Authored Swift Testing coverage includes empty and nested folders, hidden-file omission, package sizing, symlink non-follow, Size-sort pending versus finished totals, cache invalidation on a changed modification date, and details that refuse directory-entry size. Tests and the app were not run in this environment.

Pending hands-on acceptance:

- Open Downloads and other folder stacks with small, large, and empty folders. Confirm List, Smart, and Grid show count and size, and hover shows the fuller lines.
- Sort by Size while totals are still arriving. Confirm pending folders stay last, finished folders move once, and the selected item stays selected.
- Browse into a subfolder and back, dismiss the stack mid-walk, and change directory contents while a walk is running. Confirm cancellation and cache reuse.
- Check a package, an alias, a symbolic link, a hidden file, an unreadable descendant, and an iCloud placeholder. Confirm no implicit download and no cycle through links.
- Check English and German copy, VoiceOver values, Reduce Motion, and Reduce Transparency.

## DEE-24: Launcher file actions

Users start with files, then choose an action. **Use in Launcher** from a Shelf selection,
a drop onto the Launcher tile or open panel, and **Choose Files** all enter the same mode.
The batch keeps selection order, shows unavailable inputs, and holds the existing
`DocumentResourceAccess` grant — including Shelf owners and DEE-12 drag leases. Transient
leases are not persisted.

Declared app support comes from `NSWorkspace.urlsForApplications(toOpen:)`. Mixed batches
list unsupported names instead of dropping them. App-level open copy says the files are not
attached to a window or project. Shortcuts use the honest “Pass selected files” wording;
the existing one-run-per-Shortcut rule is unchanged. Discovery uses `ensureLoaded()` when
file-action UI appears, matching Settings. Folder copy never overwrites; conflicts
get a numbered name and a partial result. Saved destinations are versioned local bookmarks
(`launcher.file-destinations.v1`) with rename, remove, and repair. Remove deletes the
bookmark only.

Hover and keyboard highlight do not run an action. One activation shows pending, completed,
failed, or partial status. Clearing the batch returns to ordinary search. File contents are
not read to rank actions. Shortcut output is not captured to Shelf.

### Cases worth automated coverage when authorized

- Shelf selection order, Finder drops, and the native picker produce the same owned batch.
- Heterogeneous app support stays visible; incompatible files are not omitted at execution.
- Name collisions and a later copy failure leave destination and source files in place.
- Stale destination bookmarks, missing files, and a removed Shortcut fail without retry.
- Escape, close, and a second Return during an in-flight action do not start another run.
- Drag-lease and nested Shelf/folder grants survive the panel transition and cancel cleanly.
- Choose Files and Choose Folder keep the launcher presented until the panel confirms or cancels.

### Delivery

Implementation is on `cursor/dee-24-launcher-file-actions-ba1e`. Tests and the app were not
run in this environment. Native acceptance still needs Shelf, Finder, and picker batches on
a real Mac, including mixed types, Shortcut success/failure, folder conflicts, four-edge
layouts, VoiceOver, Reduce Motion, Spaces, and sleep/wake. Do not mark DEE-24 Done on
compilation alone.

## DEE-73 Atmosphere

DEE-157 removed Atmosphere and deletes its stored preferences at launch. See
[DEE-157 Atmosphere removed](#dee-157-atmosphere-removed). The notes below are kept as history.

Atmosphere replaces the internal DEE-71 skin. Mode-owned fields, setters, controls, menu
commands, and both old renderers are removed. Existing mode documents ignore the retired
fields; no preferences migrate. The new app-wide settings document defaults to disabled.
English and German Settings include all four presets, density, light intensity, idle-only
dimming, layout, and exclusive color sources. Intensity is a 0…1 slider. The midpoint keeps
the original 0.07 Minimal and 0.18 other-preset wash. The low end stays a faint rim, and
the high end stays short of a full-screen overlay. Documents saved before intensity decode
the midpoint default without dropping other Atmosphere fields. Atmosphere does not share
intensity or activation state with soap bubbles.

Each drawable non-mirrored display owns a full-frame click-through ambient panel. Only two
84-point corner panels accept input for 69 and Party. These panels cannot become key or
main windows. Click toggles the decoration's light; a long press changes candle colors or
party shape. Generated décor uses the same light toggle and a tilt on long press. Minimal
and Focus have no corner panels or particles. Reduce Motion removes the animation timeline;
Reduce Transparency uses a static rim. The ordinary particle timeline has a 20 fps ceiling.

Panorama requires a contiguous horizontal row with equal vertical extents in AppKit points.
The canvas spans the row, and corner panels and vertical edge light appear only at its true
extremes. L-shaped, vertical, overlapping, gapped, and unequal-height arrangements fall
back to per-display edges. Mirrored destinations do not duplicate decoration.

Wallpaper colors come from a bounded thumbnail of the URL returned by NSWorkspace, sampled
at most once every eight seconds. The three modes select a dominant color plus an average,
a single average, or left/right corner-region averages. These sample the source image,
not a screenshot of the composited desktop. Dynamic wallpaper rendering and display-specific
crop effects are not captured. Missing or unreadable images use the manual palette.
Panorama shares the outer displays' palette endpoints to avoid seams, or one mean color
for average-only sampling. Focused-app colors
sample the active app icon on activation, plus once when selecting that source. Color
changes blend over three seconds; Reduce Motion applies them immediately.

Mood runs Foundation Models only after Apply, keeps its radio selected, caches the text
and palette, and supports Edit as Manual. Changing source or dismissing Settings cancels
pending generation. Failed generation preserves the previous palette. The optional Image
Playground control uses only the system sheet and copies its output to a PNG thumbnail of
at most 256 pixels before saving it locally. Both AI controls are hidden when unavailable.
No headless ImageCreator path exists.

Idle-only dimming uses 30 seconds since any input. A two-second timer checks idle time and
on-screen window bounds only while Atmosphere is enabled and the session is awake. A normal
window covering the entire display hides its panels and pauses particles. This conservative
permission-free approximation also hides the effect for borderless display-filling windows.
A full-screen transition can take up to one timer interval to register. Native Space
behavior and window-metadata availability still need acceptance. The panels also request
AppKit fullScreenNone behavior. Disabling, sleeping, suspending the session, or stopping the
controller cancels sampling, invalidates the timer, and releases panels and hosting views.

Validation: `xcodebuild -project DeeDock.xcodeproj -scheme DeeDock -configuration Debug
-destination 'platform=macOS' -derivedDataPath /tmp/deedock-dee73-build
CODE_SIGNING_ALLOWED=NO build` passed. Tests, previews, automated visual checks, and native
acceptance were not run.

Pending native acceptance:

- DE/EN Settings, default-off persistence, all presets, density and intensity endpoints,
  and exclusive color sources across relaunches.
- Multi-display negative origins, Retina scaling, mirroring, hot-plug, panorama extremes,
  and fallback layouts. Check shared bezels and the full-display gradient.
- Idle dimming, fullscreen on one display, Space changes, sleep/wake, lock/unlock, and
  unavailable window metadata. Confirm unaffected displays continue independently.
- Click versus long press, app focus, pointer passage outside corner panels, VoiceOver
  actions, and simultaneous soap bubbles. Check CPU/GPU cost and readability.
- Wallpaper replacement and unreadable URLs, app activation, palette interpolation,
  Mood availability and cancellation, and Image Playground completion/cancellation.
- Reduce Motion and Reduce Transparency during live use. Confirm disabling leaves no
  window, input interception, timer, or particle timeline behind.

## DEE-41 Clipboard Museum

DEE-153 removed Clipboard Museum and deletes its stored data at launch. See
[DEE-153 Clipboard Museum removed](#dee-153-clipboard-museum-removed). The notes below are kept as history.

Settings → Features → Clipboard Museum turns collecting on. It is off by default, and the
menu-bar item and app menu gain **Clipboard Museum…**. The window groups exhibits by day in a
sidebar of placards (catalog number, time, provenance). A search field and a Gallery filter
(All, Text, Links, Images, Files, Vault) narrow the list. The detail hangs one piece in a frame
on a lit wall, with a wall label listing Acquired, Provenance, Dimensions, Condition, and a
detected secret's kind. From the detail, a person can copy an exhibit back to the clipboard,
redact it, or remove it. Delete removes the selected exhibit. Clear Collection asks first.

Collecting uses public `NSPasteboard` API only. AppKit has no pasteboard change notification,
so a 0.75 s timer (50% tolerance) compares `changeCount` while collecting is on. It stops when
collecting is off, when storage needs a reset, and on quit. Clipboard contents present when
collecting starts are not collected. One representation is read per change: file URLs, then a
PNG/TIFF image, then text or a single http(s) link. Provenance is the frontmost app at the
time of the change. macOS does not report the actual source. Copies back from the museum
are acknowledged and not collected again. A repeated consecutive copy is skipped by an
in-memory hash that is never written.

Privacy:

- Items marked with the nspasteboard.org Concealed, Transient, or AutoGenerated types (and
  1Password's marker) are never read.
- Local detection flags PEM private keys, vendor token prefixes (AWS, GitHub, Slack, Stripe,
  `sk-`, Google, GitLab), JWTs, Luhn-valid card numbers, `password=`-style assignments, and
  unbroken mixed-class generated-looking strings. With **Redact secrets automatically** on
  (default), flagged text is stored only as a veil. The only hint kept is a vendor prefix or a
  card's last four digits. With it off, exhibits are marked "Looks sensitive". Turning it on
  later veils them.
- Redaction seals the content (text, image, recognized text) with AES-GCM into `Vault/*.sealed`
  and clears every plain field, including curator wording. See the second pass below.
- Storage is `Application Support/<bundle id>/ClipboardMuseum` (`collection.json` plus
  `Images/*.png`). The folder is 0700, files are 0600, and the folder is excluded from backups.
  There is no sync path.
- An unreadable collection freezes edits and collecting until Reset Collection.

Limits: 200 exhibits (oldest retire with their images), 20,000 characters per text, 50 files
per copy, 32 MiB image input, 40 million pixels, stored images downsampled to 2,048 px PNG,
16 MiB collection file. Images are encoded off the main actor in copy order.

API limitations: the first content read after collecting starts can show macOS's clipboard
privacy prompt. When access is set to always deny, nothing is read and Settings says so.
Detection is heuristic. It can miss secrets and can flag random-looking non-secrets.

Validation: `xcodebuild -project DeeDock.xcodeproj -scheme DeeDock -configuration Debug
-destination 'platform=macOS' -derivedDataPath /tmp/deedock-dee41-build CODE_SIGNING_ALLOWED=NO
build` succeeded. `DeeDockTests/ClipboardMuseumTests.swift` covers detection, hints, the
off-by-default rule, redaction on disk, late redaction, remove/clear numbering, duplicates,
retention, truncation, corrupt storage, concealed items, and link parsing. Tests, previews,
and automated visual checks were not run. The app was not launched.

Pending native acceptance:

- Turn collecting on and copy from Safari, Notes, Finder, Preview, Screenshot, and a password
  manager. Confirm the macOS prompt, the always-deny notice, concealed items being skipped,
  provenance, and image fidelity.
- Copy exhibits back and paste into other apps: text, links, several files, images.
- Redact, remove, clear, relaunch, and corrupt `collection.json` by hand. Confirm image files
  are deleted and the folder permissions and backup exclusion hold.
- Check English and German copy, VoiceOver, keyboard selection and Delete, Dark Mode, Reduce
  Transparency, window focus return on close, Spaces, and sleep/wake with collecting on.

### Second pass: rename, reveal, Vision, curator, export, slideshow

- **Rename.** You can rename an exhibit by double-clicking the placard title, clicking the pencil
  that appears on hover, pressing Return on the selected row, or choosing Rename from the context
  menu. Return or clicking away saves, and Escape cancels. An empty field returns the exhibit to
  its automatic name, which the field shows as its placeholder. Title precedence is custom name,
  then veil hint, then curator title, then content. Custom names are searchable.
- **Reveal and Not a Secret.** Sealed exhibits offer Reveal. It uses LocalAuthentication
  `.deviceOwnerAuthentication` (Touch ID, Apple Watch, or the login password). Revealed content
  lives only in the detail view's state. Selecting another exhibit, Hide, or closing the window
  drops it. Revealed content can be copied (marked `org.nspasteboard.ConcealedType`) and saved.
  **Not a Secret** authenticates, restores the content permanently, and stores a SHA-256 of that
  text so it is not flagged again (max 500 digests, only for text the person declared harmless).
  **Shred** deletes the sealed file. Redaction then becomes permanent.
- **Vault key.** One 256-bit key is stored as a non-synchronizable generic password in the login
  keychain. DDock is unsandboxed and has no keychain-access-group entitlement, so the key uses the
  file-based keychain. That keychain cannot require Touch ID per item. The Touch ID gate is
  enforced in the app, and the key protects vault files at rest. If sealing or the vault write
  fails, the exhibit stays as it was and Settings shows the storage failure, so the plain file
  is not deleted. Unsigned development builds may see Keychain access prompts after rebuilding.
- **Vision.** After an image is stored, `ClassifyImageRequest` (labels with confidence at least
  0.3, top six) and `RecognizeTextRequest` (accurate, language correction, automatic language)
  run off the main actor. Labels and text show on the placard, are included in search, and are
  checked for secrets. A secret read from an image seals the image and its text. Labels are
  Vision's English taxonomy identifiers.
- **Curator (Foundation Models).** When `SystemLanguageModel.default` is available with guided
  generation, each new non-sensitive exhibit gets a two-to-six-word title and a one-sentence
  note. Inputs are text, link, file names, or image labels plus OCR text. It uses a fresh session,
  greedy sampling, 120 tokens, no tools, and treats content as untrusted. It runs one request at
  a time after capture and is cancelled on stop. Flagged or redacted exhibits are never sent,
  and the store refuses curator wording for them. The Settings toggle and all curator UI are
  absent when the model is unavailable. Titles and notes are searchable, so screenshots can be
  found by what they show.
- **Save to Files.** Text and links save as .txt or .md, images as .png, and files as copies into
  a chosen folder (numbered on name collision) or a .md list. Markdown has a title heading, a
  catalog line, the curator note, and the content. Nothing is written without a native panel.
- **Slideshow.** The toolbar button (Control-Command-F) plays visible, non-redacted exhibits
  starting at the selection. It opens a window that enters native full screen and closes when
  full screen ends. Slides cross-dissolve with a directional drift and settle-in scale using a
  1.2 s smooth animation, and each piece drifts forward slowly while it hangs (7 s). Reduce
  Motion keeps only a 0.6 s dissolve. Arrow keys step, Space pauses, and Escape leaves. Controls
  fade after 2.5 s without pointer movement.
- **Settings.** With collecting off, the redaction and curator switches are disabled. Open and
  Clear stay available for stored exhibits.

Second-pass validation: the same Debug `xcodebuild` command succeeded. The tests file was
extended (reveal, Not a Secret, shred, secrets in images, Vision search, rename, curator guard,
Markdown). Tests, previews, and the app were not run.

Pending native acceptance adds: Touch ID and password prompts and cancel; a Keychain prompt on
first seal; Vision on screenshots, photos, and receipts in English and German; curator output on
a Mac with Apple Intelligence enabled and absence without it; save panels; slideshow on multiple
displays, in Spaces, with Reduce Motion, and when exiting with the green button; and rename by
every entry point with VoiceOver.

## Hosted test target

`DeeDockTests` stopped compiling on 2026-09-03 (`d947cc6`). It compiled a hand-kept list of app
sources, unhosted. `OnboardingTests` and later suites imported the `DeeDock` module, which that
target could not resolve, and listed sources later used types from unlisted files.

The target is now hosted in the app. It depends on the app target, sets `TEST_HOST` and
`BUNDLE_LOADER`, signs with the app's Apple Development identity (the hardened runtime refuses an
ad hoc bundle from a different team), and every suite uses `@testable import DeeDock`. The copied
source list, the **Test Model Sources** and **Recovered References** groups, and the test-only
strings and Core ML resources are gone; the Core ML tests read the seed from the app bundle.
`HostEnvironment.isTestHost` starts an empty Settings-only scene instead of the menu-bar app. The host shares DDock's
preferences domain, so tests must keep injecting their own suites and directories.

Tests that had never run needed fixes: two `#expect` forms that did not compile
(`WindowWatchPresetTests`, `DockLocalHistoryTests`), a preset fixture that ignored its app name,
and a regression from `0399425`: `DockExternalPayload.read` accepted an empty batch. It throws
again, as the original importer did.

Run on 2026-09-11 with the user's approval, on macOS 27.0 (26A428), Xcode 27: 377 tests in 53
suites, 376 passing. The DDock preferences domain was exported before and after each run and was
byte-identical. The pin-replay timing test failed once out of four runs.

Open: "Image, PDF, and audio headers load" fails because `AVURLAsset` cannot load the duration of
WAV or AIFF files on this macOS build, including `/System/Library/Sounds/Ping.aiff` outside DDock
(error −11800, underlying −17770). M4A works. Folder stacks therefore show no duration for those
files on this build.

## DEE-55: Compost Shelf

Compost is available inside the shared Shelf panel. Automatic aging starts off, with 7-, 14-,
and 30-day rules. A day is 24 elapsed hours from addition or restoration, including app downtime.
Choosing a rule archives eligible entries immediately. Startup, wake, clock changes, app activation,
panel opening, and a single next-deadline timer reconcile age. The timer uses the default run-loop
mode so native menus and drags can finish first. Shutdown removes the timer and observers.

Active entries and Compost references are saved together under the existing `dock.shelf.v1` key.
Document version 2 adds the archive and rule. Version 1 loads with aging off, preserving its items
and presentation. Unsupported or malformed data refuses writes. Older DDock versions reject the
new document version instead of silently saving away the archive.

Compost retains each item's identity, bookmark, path, and name. Restore starts a fresh age and
works for unavailable file references too. Re-adding the same file restores its archived identity.
Archived entries are excluded from active Shelf actions, bulk drags, and Launcher search.

The Shelf still holds 50 active entries. Compost holds 500 references, then pauses aging and leaves
remaining items on the Shelf. Neither limit evicts existing data. Clear Shelf preserves Compost.
The archive's separate Forget reference command requires confirmation and never deletes the file.
A full Shelf refuses restoration while retaining the archived entry.

The Compost view uses SwiftUI shapes, a native background, and an SF Symbol leaf. Restore gives the
leaf one bounce and announces the result to VoiceOver. Reduce Motion removes the bounce and row
transition. The parent Shelf chrome respects Reduce Transparency. No Metal or shaders were added.
The archive uses native buttons and a picker. Escape returns to the Shelf, and hidden Shelf
selection shortcuts cannot act on active entries while Compost is displayed.

Validation on 2026-09-12: the DeeDock Debug app build passed with `CODE_SIGNING_ALLOWED=NO`.
The new regression test file passed standalone Swift type-checking against the built app module.
Regression tests were authored for age boundaries, opt-in, migration, corrupt storage, restart,
restoration, both capacity limits, duplicate identities, re-adding files, and explicit removal.
Tests, previews, automated visual checks, and native interaction acceptance were not run.

Remaining hands-on acceptance:

- Enable and change each rule with old and recent references. Restart and sleep across a deadline.
- Restore available, moved, and missing references. Verify normal open and drag behavior
  after restoration, a fresh age, and the same archive on every display.
- Fill both collections and confirm that no entries disappear. Cancel and confirm Forget reference,
  then check that the original file and clipboard-created artifacts remain intact.
- Browse with keyboard and VoiceOver, including confirmation dialogs and long German names.
  Check all four dock edges, crowded displays, auto-hide, Spaces, and display removal.
- Inspect the leaf animation and row transition with normal and reduced accessibility effects.

## DEE-62: OCR history for peeks

Added opt-in Vision OCR of accepted Window Peek thumbnails, a bounded local text index, and
search under **Settings → Features → Window Peek**. Results include app, title, timestamp,
and recognized text. Individual deletion, confirmed clear, pause, and unreadable-store recovery
are available. English and German copy explains sensitive text, retention, and capture limits.
See [Peek history](PEEK-HISTORY.md).

Validation on 2026-09-12: the DeeDock Debug target built with Xcode 27 and code signing disabled.
No tests, app launch, automated visual checks, or native acceptance were run for this issue.

Pending native acceptance:

- With collection off, open several peeks and confirm no history file is created.
- Enable collection, grant or deny Screen Recording explicitly, and inspect recognizable text
  from several apps, font sizes, and languages. Check empty and protected captures.
- Search for text, app names, and window titles. Confirm ordering, empty results, keyboard
  operation, text selection, VoiceOver, longer German copy, and both appearances.
- Pause or clear during capture, OCR, and disk saving. Confirm old work cannot restore deleted
  text. Delete one result while another batch finishes and confirm unrelated results survive.
- Relaunch to inspect persistence, seven-day pruning, capacity eviction, and corrupt-file recovery.
- Switch displays, Spaces, and full-screen apps, then sleep and wake. Confirm Peek still
  preserves focus and history accepts only thumbnails from the current presentation.

Compilation does not establish OCR accuracy, visual quality, deletion behavior at runtime,
or permission handling on a user's Mac.

## DEE-77: Launcher favorites

Favorites is an app filter in both browsing and unified app search. The shared app menu
adds and removes favorites. The app-wide identity set persists in `launcher.favorites.v1`,
independently of display pins and launch history. The existing location filter still applies.

Validation on 2026-09-13:

- Debug app build succeeded with `xcodebuild -project DeeDock.xcodeproj -scheme DeeDock -configuration Debug -destination 'platform=macOS' -derivedDataPath /tmp/dee-77-build CODE_SIGNING_ALLOWED=NO build`.
- Diff whitespace check passed. No tests or automated visual checks were run.
- Native acceptance remains pending: add and remove favorites in grid and list menus,
  select Favorites with and without a query, check DE and EN labels, and relaunch to confirm
  persistence. Also check that another display shares favorites while retaining its own pins.

## Atmosphere ambient light

DEE-157 removed this with the rest of Atmosphere. See
[DEE-157 Atmosphere removed](#dee-157-atmosphere-removed). The notes below are kept as history.

Settings → Features → Atmosphere now includes an opt-in halo around the focused window.
It has five color modes: average window color, dominant window color, random, daylight,
and DZWEI. DZWEI cycles through `#198FC5`, `#E29830`, and `#D35691`.
Glow pulsing defaults to off. Gradient rotation defaults to on and takes 24 seconds per turn.
Existing Atmosphere preferences decode with window lighting disabled. The existing intensity
slider also adjusts the halo. Desktop lighting and decorations retain their existing controls.

Window Access tracks the focused window through public Accessibility notifications.
The existing two-second Atmosphere gate reconciles permission changes and missed notifications.
Public AX geometry and optional titles are matched against on-screen Quartz window metadata.
An ambiguous match hides the halo instead of choosing an arbitrary window. AppKit conversion
uses the primary display's top edge and preserves negative display origins.
The nonactivating panel ignores pointer events and orders below the focused window.
A hollow mask excludes the window's content rectangle.

Average and dominant modes need Screen Recording. They capture only the matched window,
with a maximum dimension of 64 pixels, at most once every two seconds. Sampling uses the
existing sRGB thumbnail sampler. Dominance means the most populated quantized color bin.
Only one capture can be in flight. Focus, mode, lifecycle, and permission changes invalidate
pending results. Images remain in memory and are not saved or transmitted.
Missing capture permission or failed capture uses DZWEI. Other color modes do not capture.
Permission prompts require the explicit Settings buttons.

Near-black sampled colors blend continuously toward DZWEI below a maximum RGB component
of 0.16. Near-white colors blend toward muted grey as the lowest component rises from 0.72
to 1. Random chooses a new hue on focus change and every 30 seconds. Daylight follows the
local clock, peaking at 13:00 and reaching its darkest value at 01:00. It does not use location
or claim to track sunrise. Reduce Motion stops rotation, pulsing, and color transitions.
Reduce Transparency replaces the blurred halo with a static narrow rim.

Disabling Atmosphere or ambient light, sleep, session resignation, and controller shutdown
cancel sampling and release the panel and AX observer. Idle-only behavior also applies to the
halo. Display-filling focused windows hide it, including conservatively detected borderless
fullscreen windows. The rendering timeline stops while the halo is hidden.

Validation: the DeeDock Debug target compiled for My Mac with code signing disabled.
Tests, automated visual checks, previews, and native interaction acceptance were not run.
Native acceptance remains open for halo strength and stacking, same-app focus changes,
move/resize, minimized and destroyed windows, permission denial and revocation, all color modes,
black/white transitions, DE/EN layouts, persistence, Reduce Motion/Transparency, multiple
displays, Spaces, fullscreen, sleep/wake, and idle-only behavior. No reference image was
attached to the request; DZWEI uses the supplied hex colors.

## App Fusion coordinated window pairs

App Fusion adds explicit two-app launch and exact window selection, shared glass controls,
proportion and size adjustment, and a combined dock item. Pairs are session-only and use
Window Access. App Compare remains unchanged. See [App Fusion](APP-MELT.md) for the workflow,
platform boundaries, recovery actions, and native acceptance checklist.

Compilation is checked with the DeeDock Debug macOS target. Tests and automated visual
checks were not requested and were not run. Live Xcode/My Mac checks with App Store and
Stocks verified creation of the shared header and combined dock item after honoring app
minimum sizes. Shared minimize retained the combined icon with minimized status. A later
restore timeout fix compiled and passed the shared minimize → combined-icon restore
check after unlocking: the pair returned to its connected state without an error. Native
source-app minimize/restore, dragging, glass alignment, focus, accessibility,
multi-display, Spaces, fullscreen, and sleep/wake acceptance remain open.

### App Fusion Finder-style toolbar follow-up

Added a rounded outer frame and Finder-style toolbar with folder tools, AI Compare, side swap,
five tile presets and a custom split, fit/restore, display selection, one-step layout undo,
and Unpair. The separate folder-navigation toolbar shortcut remains deferred.

Static review covers retained window identity on swaps, invalidation of Finder previews,
layout/file-work exclusion, fresh Compare metadata, cancellation, comparison-tray teardown,
and coalesced drag updates. String Catalog JSON and whitespace checks are recorded with
this change. No build, app launch, tests, or automated visual checks were run at the user's
request. Compilation, actual Finder-like appearance, frame seams/corners, accessibility,
minimum sizes, rapid actions, multi-display behavior, and runtime performance remain unverified.

## Window Peek markup

Adds a markup editor for a Peek card's window: **Mark up window…** in the card menu, the revealed
pencil button, VoiceOver actions, and M in keyboard Peek. Opening it closes Peek and opens one
floating, non-activating, key-capable panel with a transparent title bar. The editor starts with
the card's thumbnail (or the enlarged preview's capture) and requests one full-resolution
ScreenCaptureKit capture; marks live in that fixed pixel space, so they stay put when the sharp
picture arrives. Tools: select, pen, highlighter, arrow, rectangle, text, numbered badge, redact
(pixelate or solid), and crop, with eight colours, three weights, snapshot undo/redo, and an
optional coloured mat. Exports: Copy (PNG + TIFF), Save… through the save panel in the configured
format, Share, Send to Shelf (writes into the markup folder, then stages the file), and a drag
handle offering PNG data and a file. Text: VisionKit Live Text and Visual Look Up overlay, Copy
Text, and Search Web with a configurable engine; recognition runs locally and pixels are never
uploaded. Export renders the same SwiftUI picture the editor shows through `ImageRenderer` at
scale 1. Settings gain the format, engine, and folder under Window Peek; they are app-wide and
absent keys decode to defaults.

The enlarged preview can now be held: leaving a card no longer dismisses the stage outright.
`WindowPeekEnlargeHold` classifies the pointer as on the hero, in the corridor between Peek and
the hero, or elsewhere; the hero shows a small toolbar (Mark up, Copy, Save) in its own
mouse-accepting panel, the corridor waits 650 ms, and elsewhere dismisses as before. While held or
waiting, the coordinator treats the pointer as being on the Peek panel. Peek's outside-click
monitor exempts the toolbar panel, and the enlarge controller ignores its clicks.

Compilation is checked with the DeeDock Debug macOS target in an isolated derived-data folder.
Tests were written for settings migration, the document's undo model, geometry and hit testing,
layout, file naming, and the hold rule, and compiled but not run, as the project asks. Nothing was
launched. Pending hands-on acceptance: the flight from a staged hero into the editor, drawing feel,
the Live Text overlay and Visual Look Up on a capture, Finder drops from the drag handle, the
share picker anchor, the save sheet on the non-activating panel, Send to Shelf, the hero toolbar's
clicks against Peek's monitors, multi-display placement, Spaces and full-screen behaviour, and
Reduce Motion and Reduce Transparency.

## Enlarged preview: Save to Shelf

The hero toolbar's Save no longer opens a save panel, which appeared behind the stage. With the
Shelf tile on, it writes the hero-sized picture into the markup folder and stages it on the Shelf.
Otherwise it writes into Downloads. The picture then flies along an arc (`WindowPeekStowPath`) into
the Shelf tile or the built-in Downloads stack, and the tile bounces. Without a tile on the Peek's
dock, or with Reduce Motion, the button confirms with a check instead. VoiceOver announces the
destination. If the Shelf is full or staging fails, the dock shows the error and the written file
is removed.

Compilation is checked with the DeeDock Debug macOS target and `build-for-testing` in an isolated
derived-data folder. Tests for the arc geometry and the destination choice were written and compiled
but not run. Nothing was launched. Pending hands-on acceptance: the flight on every dock edge and on
a secondary display, the tile bounce, Peek staying open until landing with auto-hide on, the first
write to Downloads (macOS may ask for folder access), Shelf-full handling, and Reduce Motion.

Follow-up on 2026-09-29, user-reported: the enlarged preview stayed open throughout Save to
Shelf's flight, the image landed in Shelf, and Peek closed automatically roughly 1–1.5 seconds
later. This closes the normal Shelf-delivery and retention-through-landing checks for the
exercised configuration. The delay was estimated, and the dock edge, display, and auto-hide
setting were not recorded. The user separately confirmed that Peek dismisses when the pointer
moves away, closing that check for the exercised configuration. Other configurations and the
remaining failure and accessibility scenarios above are still open.

## Opening a folder or volume stack (DEE-103)

Bookmark resolution, the directory check, and the directory monitor (`open` with `O_EVTONLY`) run on `VolumeReads` before the stack panel is ordered front. A close while that read is in flight stops the monitor and does not show the panel. Quick Look and Open check that the item exists on the same queue. A listing reload does not cancel Quick Look. A drop on the tile is accepted in the click turn and copied after the folder resolves, including when the stack closes during that wait. Child icon batching is unchanged.

Not compiled in this environment (no Xcode). The new stop-before-publish test was not run.

## Tuck away the macOS Dock

Designed on 2026-10-06 and implemented the same day on `feat/bye-system-dock`. The [guide](GUIDE.md#tuck-away-the-macos-dock) describes the behavior people see.

### Agreed behavior

- A single app-wide switch, **Tuck Away macOS Dock** / **Restore macOS Dock**. It appears at the top of **Settings → Behavior**, for shared defaults and every display with no per-display override, and on the tour's macOS Dock page. **Restore Defaults** leaves it alone.
- Tucking away writes four `com.apple.dock` keys and restarts the Dock: `autohide` = true, `autohide-delay` = 10.0 seconds, `tilesize` = 16, and `orientation` = `left`, or `right` when DOKK's resolved edge on the main display is left. The user chose 10 seconds over the commonly cited 1000 so the Dock stays reachable by hovering, even after DOKK is deleted.
- Restoring writes back each key's previous value with its original type, deletes keys that were absent before, and restarts the Dock. A key whose current value no longer matches what DOKK wrote was changed by the person and is left as it is.
- A normal quit restores the Dock, including quit-to-update and logout. The switch stays on, and the next launch tucks the Dock away again.
- A change of DOKK's main-display edge that flips the target orientation (onto or off the left edge) rewrites `orientation` after an 0.8-second pause and restarts the Dock once. No other edit restarts it, and a position the person chose themselves is left alone.

### Sources

`DeeDock/SystemDock` holds the feature:

- `Models/SystemDockTuck.swift`: keys, orientation rule, the plan's target values, semantic value comparison, the snapshot, and the persisted record.
- `Services/SystemDockPreferences.swift`: the `SystemDockPreferencesServicing` protocol and the live CFPreferences implementation. `Services/InMemorySystemDockPreferences.swift` is a DEBUG-only double for previews and tests.
- `Persistence/SystemDockTuckRepository.swift`: the record under `systemDockTuck.v1`, separate from dock settings.
- `State/SystemDockTuckController.swift`: launch reconciliation, tuck, restore, quit restore, edge following, and failure reporting.
- `Views/SystemDockTuckCard.swift` and `Views/SystemDockTuckDiagram.swift`: the Settings card and its animated screen diagram.

`DockCoordinator` owns the controller, feeds it the main display's resolved edge from `refreshPanels`, starts it after the first display reconcile, and stops it. `DeeDockDelegate.applicationWillTerminate` calls `restoreForTermination()` first, before other teardown. `DockPageContent` places the card outside the group that unreadable settings disable. `OnboardingSystemDockGuide` gained the tuck/restore button and an inline failure line. Analytics: each action sends `system_dock_tuck`, a click also sends `setting_changed` for the `features` key `system_dock_tuck`, and every event carries `system_dock_tuck` and `system_dock_tucked_side`. The full list is in [analytics](ANALYTICS.md#app-permissions-and-displays). `SystemDockTuckAnalyticsTests` covers those events through an injected `track` closure. Fourteen strings were added in English and German; Behavior's search keywords now include macOS Dock, tuck, and restore.

### Design notes

- DOKK is not sandboxed (`ENABLE_APP_SANDBOX = NO` in every configuration), so `CFPreferencesCopyAppValue` / `CFPreferencesSetAppValue` with `CFPreferencesAppSynchronize` on `com.apple.dock` work without an entitlement. This goes through `cfprefsd` like `defaults write`; DOKK does not shell out to `defaults`. Every apply and restore synchronizes first, so it compares against fresh values.
- The Dock reads these keys only at startup, so each change ends by sending SIGTERM to the `com.apple.dock` process, which is what `killall Dock` does. launchd relaunches it. A change that alters nothing does not restart the Dock, so a relaunch after a crash is silent.
- The snapshot is saved before the first write and cleared only after a restore persisted. Each previous value is archived as property-list data, so `autohide = 1` comes back as the integer 1, not as a boolean. The snapshot survives a crash. A launch with the switch on keeps the original snapshot, and a launch with the switch off finishes the restore.
- After writing, the controller reads the values back. If `cfprefsd` rejected the write or the values did not stick, it restores what it can and reports the failure. Any snapshot that remains keeps **Restore macOS Dock** available. Keys forced by a configuration profile (`CFPreferencesAppValueIsForced`) are refused before anything is written.
- While DOKK's values are in place, the controller disables sudden termination, so logout asks DOKK to quit and restore instead of killing it. `NSWorkspace.willPowerOffNotification` suppresses the Dock restart while the session ends; the values are still written for the next login.
- An unreadable record is not overwritten until the next action. If the Dock still carries DOKK's values in that case, the controller treats the macOS defaults as the previous values and the launch restores them, which errs toward a visible Dock.
- `DockBadgeController` looks up the Dock's process identifier on every scan, so badge mirroring recovers after the restart without new code. A brief blink of unknown badge state is expected.
- `AGENTS.md` forbids changing system Dock preferences to make development easier and requires any coexistence flow to be explicit and reversible. This switch writes only after a deliberate click and restores on quit and on demand.

### API limitations

`autohide-delay`, `tilesize`, and `orientation` are undocumented `com.apple.dock` keys. The user confirmed by hand on this macOS 27 Mac that they behave as intended. Terminating the Dock closes Mission Control, Launchpad, and open Dock menus. ⌥⌘D and keyboard focus on the Dock (⌃F3) can still show the macOS Dock while it is tucked away; that is intended, not a defect. A crash, force quit, or deleting DOKK skips the quit-time restore; the guide lists the Terminal commands.

### Manual probe before implementation

The user tested the effect with these commands and reported that it worked perfectly:

```sh
defaults write com.apple.dock autohide -bool true
defaults write com.apple.dock autohide-delay -float 10
defaults write com.apple.dock tilesize -int 16
defaults write com.apple.dock orientation -string left
killall Dock
```

They restored their own previous values (automatic hiding on, size 45) by writing those back and deleting `autohide-delay` and `orientation`. That is the same rule the controller applies.

### Validation status

`xcodebuild -project DeeDock.xcodeproj -scheme DeeDock -configuration Debug -destination 'platform=macOS' -derivedDataPath /tmp/dokk-tuck-build CODE_SIGNING_ALLOWED=NO build-for-testing` returned **TEST BUILD SUCCEEDED**, compiling the app and the test target. No new warnings came from the changed files. The string catalog round-trips byte-identically through the script that added the keys.

`DeeDockTests/SystemDockTuckTests.swift` adds thirteen tests against the in-memory double:
- tucking from macOS defaults
- exact-type restore and deletion of absent keys
- keeping a change the person made
- quit and relaunch
- crash recovery without a restart
- finishing an interrupted restore
- the left-edge rule
- edge following and respecting a person's own position
- managed settings
- a rejected write
- an unreadable record
- semantic comparison

The tests were not run locally, following `AGENTS.md`. The pull request's CI job ran the full suite: 621 tests in 88 suites. Its only failure was the edge-following test, which had slept 1.2 seconds and expected the 0.8-second pause to have finished. On a busy runner the queued main-actor work had not run yet. Both edge-following tests now await the controller's pending task instead of the clock, and the second also requires that the task was scheduled. The re-run result is recorded on the pull request. The app was not launched and the real `com.apple.dock` domain was not written during implementation. Previews were not rendered.

### Tuck-away hands-on acceptance

- With the macOS Dock at the bottom and visible, tuck it away from Settings and from the tour. Confirm the restart, the left edge, 16-point icons, and a reveal after about 10 seconds of hovering.
- Put DOKK's main-display dock on the left edge and confirm the macOS Dock moves right. Move DOKK back to the bottom and confirm the Dock returns left with one restart. Change other settings and confirm the Dock doesn't restart.
- Restore from Settings and confirm the previous values return, including keys that were absent (`defaults read com.apple.dock <key>` reports the key missing). Repeat with automatic hiding already on and a custom size beforehand.
- While the Dock is tucked away, change its size in System Settings, then restore. Confirm the new size is kept.
- Quit DOKK normally and confirm the Dock comes back. Relaunch and confirm it is tucked away again. Repeat with an update relaunch and a logout/login.
- Force-quit DOKK while the Dock is tucked away. Relaunch with the switch on, then with it off, and confirm the Dock ends in the matching state.
- Check badge mirroring after each restart, multiple displays, full-screen Spaces, VoiceOver labels and hints for the button and status, Reduce Motion in the diagram, and German text length.

## Harbor (DEE-119)

People see this feature as **Radar**. Harbor is the internal name used in code, string keys, analytics events, and these engineering notes; it never appears in UI copy.

Harbor is the app-grouped window overview. The style was chosen in the interactive mockup at `docs/mockups/harbor.html`: front app large, fly-out opening, leading Close button, glow highlight, dock labels on, 34-point backdrop blur, 0.38 scrim, and `.spring(response: 0.37, dampingFraction: 0.89)`.

### Implemented

- One borderless panel per drawable display at the Window Peek stage level, joining every Space, including full-screen ones. Harbor covers windows and never hides or minimizes apps.
- Discovery through Accessibility (exact identity, minimized windows, hidden apps), the on-screen window list (current Space and front-to-back order, no permission needed), and ScreenCaptureKit (thumbnails and titles). `HarborDiscoveryProjection` holds the Space and permission rules.
- Thumbnails captured four at a time, front windows first. The panels appear as soon as discovery finishes; the backdrop fades in over 240 ms while thumbnails land over their windows. Windows fly once thumbnails arrive or 300 ms pass, whichever is first, but never before the backdrop covers the desktop. Later thumbnails fade in. Group cards, captions, and chips follow the flight with 70, 160, and 200 ms delays. On close the windows fly at once, the chrome fades in 150 ms, the backdrop clears from 100 to 340 ms, and the panels go at 390 ms (`HarborStyle`).
- The strip transforms from the dock: `DockPanelController.harborSeed(in:)` snapshots the painted glass and every tile's icon frame (`HarborDockSeed`), the strip draws that picture first, and a spring morphs it into the running-apps layout (`HarborStripLayout`): pins without windows, folders, and the Trash shrink away in place, survivors slide together, labels and counts appear, and the Harbor tile stays as a Close control. A hidden dock gives no seed, so the strip slides in from the edge. Reduce Motion crossfades instead.
- Group glow drawn behind the card and cut out inside it (`destinationOut`), so the halo stays outside the translucent glass.
- Captions carry a second line from `AXDocument` when thumbnails are at least 104 points tall: a document's folder, a Finder window's path with `~`, or a page's host and path (`HarborCaptionText`).
- A layout that overflows at the minimum thumbnail size scrolls; arrow-key selection scrolls into view.
- Blurred wallpaper backdrop from `NSWorkspace.desktopImageURL(for:)`, decoded at a quarter of the display's pixel width and cached per file and size.
- Layout as a pure function (`HarborLayout`): one shared thumbnail height found by binary search, with the front app's group in a row of its own.
- Strip of running apps at the dock edge in dock order, with window counts, an app filter, and the Harbor tile when the dock shows one.
- Search, arrow keys, Return, layered Escape, Close with save-dialog fallback, chips for minimized and hidden windows, an Accessibility notice, and dismissal on app switch, Space change, sleep, display change, and teardown.
- Global shortcut Option-Shift-Command-Space with conflict reporting, an optional dock tile (off by default), a menu command, a Settings page, and count-only analytics (`harbor_opened`, `harbor_closed`).

### Validation status

`xcodebuild -project DeeDock.xcodeproj -scheme DeeDock -configuration Debug -destination 'platform=macOS' -derivedDataPath <scratch> CODE_SIGNING_ALLOWED=NO build-for-testing` returned **TEST BUILD SUCCEEDED**, with no warnings from the Harbor files.

`DeeDockTests/HarborLayoutTests.swift` and `DeeDockTests/HarborDiscoveryTests.swift` cover layout bounds and overlaps, aspect ratios, the front-app row, overflow, chip-only groups, the current-Space rule, tucked windows, ambiguous matches, missing permissions, display assignment with negative origins, group order, search, and arrow navigation. They were compiled but not run, following `AGENTS.md`.

The app was not launched. None of the following has been exercised by hand:

- The feel of the two-beat opening: whether early thumbnails visibly brighten as they land over a dimming window, whether 240 ms of lead reads as deliberate or slow, and whether the panels are gone before any thumbnail is still moving on close.
- The dock transformation on a magnified dock, a dock without its material, a left or right dock, an App Visibility section that hides running apps, and a dock that auto-hides while Harbor is open.
- Whether `AXDocument` is reported by Safari, Finder, Preview, and TextEdit on macOS 27, and how long the extra attribute read adds to discovery with many windows.
- Scrolling with 50 or more windows, including the scroll indicator over the backdrop and a click on empty stage space.

- Opening latency and CPU, GPU, and memory use with 10, 30, and 50 windows.
- Thumbnail capture for occluded, protected, and hidden-app windows on macOS 27.
- Whether the panel covers the menu bar and the macOS Dock, and takes typing, on a normal Space and over a full-screen app.
- What `desktopImageURL` returns for dynamic and Aerial wallpapers.
- Multiple displays, mixed backing scales, and a dock on the left or right edge.
- Close with an unsaved document, Stage Manager, VoiceOver, Reduce Motion, and Reduce Transparency.

## Hub Files sidebar folders (DEE-128)

People add folders to the Files tab's Favorites by dragging them between rows or with **Add to Sidebar** (⌃⌘T). Built-in places can be reordered and removed too. The look and the choices come from the interactive mockup `docs/mockups/hub-files-sidebar-favorites.html`: preview-row slots, the end slot during folder drags, movable and removable places, one Favorites list, and drag-out removal with a poof and Undo.

### Implemented

- `HubFilesSidebarStore` holds the list under `hub.files.sidebar.v1`. Added folders are stored as bookmarks plus their last path. Resolution runs on `VolumeReads` with `.withoutMounting`: at launch, when the Files tab appears (throttled to every 2 s), after an add, rename, move, or Trash in the Hub, and on mount, unmount, and volume rename. Folders on unplugged `/Volumes` drives read "not connected"; deleted or trashed ones read missing.
- Every sidebar drop surface (rows, slots, the header, and the gaps) forwards to `HubFilesSidebarModel`. It hit-tests the whole list with `HubFilesSidebarDropLayout` against a base layout measured once per drag, so a slot opening under the pointer can't change the target. The top and bottom quarters of a row insert, and the middle drops into the folder. A drop settles the system drag image into the slot.
- Reordering and drag-out removal run in the row's own event-tracking loop. The lifted row, the action label, the poof, and the menu-add flight draw in click-through overlay windows above the Hub, so they follow the pointer past its edge. AppKit's poof (`NSShowAnimationEffect`) has been deprecated since macOS 14, so the puffs are drawn; the cursor is `NSCursor.disappearingItem`.
- Undo toast with ⌘Z for five seconds, a popover for missing and disconnected folders, **Restore Default Places** in the Favorites header menu and in Settings → DOKK Hub, VoiceOver Remove/Move Up/Move Down with a position announcement, and Reduce Motion and Reduce Transparency fallbacks.
- Count-only analytics: `hub_files_sidebar_edited` (`action`, `method`, `item_count`).

### Validation status

`xcodebuild -project DeeDock.xcodeproj -scheme DeeDock -configuration Debug -destination 'platform=macOS' -derivedDataPath <scratch> CODE_SIGNING_ALLOWED=NO build-for-testing` returned **TEST BUILD SUCCEEDED**, with no warnings from the new files.

`DeeDockTests/HubFilesSidebarTests.swift` covers drop targets (edges, middles, files-only drags, the end zone, slot mapping, reorder halves), insert dedupe, places coming back as places, move semantics, Undo, Restore Default Places, persistence with an unknown place, and a bookmark following a rename on disk. The tests were compiled but not run, following `AGENTS.md`.

The app was not launched. None of the following has been exercised by hand:

- Dragging folders from the list, icons, columns, search results, and Finder: slot stability while moving slowly across row edges, the end slot appearing and disappearing, and the drag image settling into the slot.
- Spring-loading on Favorites rows while a drop would land inside them.
- Reordering and drag-out removal: the lifted row past the Hub's edge, the poof cursor, the poof at release, Escape, and the settle animation on a scrolled sidebar.
- The menu-add flight from list rows, tiles, and columns, and the arrival glow.
- A folder renamed or moved in Finder while the Hub is closed, a folder on an unplugged drive, a trashed folder, and network shares that are offline.
- The missing-folder popover in an anchored Hub (it must not close the Hub), VoiceOver, Reduce Motion, and Reduce Transparency.

## DOKK Islands (DEE-85)

Implemented on `feature/dee-85-islands` after the interactive mockup `docs/mockups/dokk-islands.html` (wallpapers, Ice block / Frost / Flat, tint modes, edit mode with drag-to-split, light/dark, side dock, Reduce Motion and Transparency). The locked values are corner radius 22, gap 12, rim 4.5, tint strength 0.7×, glow 1.35×; icon size, spacing, and magnification come from the existing Appearance settings. The mockup's 32pt blur has no counterpart: native Liquid Glass sets its own blur, recorded as a limitation.

- `DockIslandPlan` stores, per display under `dock.islands.v1.<displayID>`, consecutive pin counts per island plus names and tints; pin order stays in the pin list. `following(previous:next:relocated:)` runs after every saved pin edit so an unmoved pin keeps its island and a moved or new pin joins its new neighbour's. Plans are per display.
- `DockIslandAssignment.spans` groups render slots into tile, pinned (split by the plan), running, and utilities islands. The DOKK tile placed among pins splits the pinned run around it; gaps and collapsed section controls join the open island.
- `DockGeometry.IslandLayout` replaces dividers with per-island padding and gaps and exposes `islandFrames(sizes:)`; the union stays the surface for hit testing, visibility, and the approach ghost. The glass thickness grows to the island padding across the dock.
- `DockIslandBackgroundView` layers native glass with a light tint, a vertical wash, the light leak and lamp on the screen-edge side, a diagonal sheen, and the frosted rim. Reduce Transparency and the Flat style draw a solid tinted slab. Running indicators (dot, bar, square) take the island colour; the DOKK tile's halo hides at rest inside an island.
- Settings → Features → DOKK Islands: enable, style, colour source, tint strength, glow, gap, padding, rim, then one card per connected display with rename, colour, split-before-pin, merge, and reset. The pinned app context menu has an **Islands** submenu. A Discovery callout announces the feature 90 seconds after launch while it is off.
- Analytics: `islands_edited` (`action`, `island_count`); the look settings are reflected like other dock settings.

### Validation status

`xcodebuild … build-for-testing` on the branch: see the PR description for the exact result. `DeeDockTests/DockIslandTests.swift` covers plan reconciliation, split, merge, pin following, naming, Codable, the repository, settings decoding, slot grouping (tile among pins, gaps, collapsed controls), island geometry under magnification, and the icon sampler. Tests were not run.

The app was not launched. Not exercised by hand: the ice material on a real wallpaper in both appearances and on a side or top dock, the lamp with Reduce Transparency, auto-hide and the ten animation styles with several islands, the approach ghost (which still draws the union as one slab), drag insertion gaps at island boundaries, VoiceOver labels on island glass, the Discovery callout timing, and the settings list with two displays.

## DOKK Plugins (DEE-140)

Built on `codex/dee-140-dokk-plugins` after the locked mockup `docs/mockups/dokk-plugins.html`. The ExtensionKit spike (`codex/extensionkit-plugin-spike`, never merged) supplied the evidence. The contract and the plugin author's view are in [PLUGINS.md](PLUGINS.md).

### Implemented

- **Extension point.** One extension point, `de.benjaminkraatz.DeeDock.dev.plugin`, for DOKK and DOKK Dev. It is declared by the static `Configuration/DOKKPluginExtensionPoint.appexpt`, copied into `Contents/Extensions`. See PLUGINS.md for the LaunchServices probes behind that identifier.
- **Contract.** `DOKKPluginContract/` (version 1) holds tile state, host events, plugin requests, and the XPC protocols. Decoding tolerates missing and unknown fields.
- **Controller.** `DockPluginController` covers:
  - discovery: `AppExtensionPoint.Monitor`, recreated when DOKK becomes active and when the Plugins page opens;
  - pins: app-wide, with auto-pin on first approval;
  - one `DockPluginConnection` per pinned plugin;
  - a 15 s reply deadline;
  - the stopped state and restart;
  - the approval window.
- **Dock section.** Plugin tiles render as a `DockRenderSlot.plugin` section between the applications and the utilities, with a divider on each side (`DockGeometry.layout(pluginCount:)`). With Islands on they form a `plugins` island tinted orchid (hue 312, saturation 0.55).
- **Panel.** `DockPluginPanelCoordinator` hosts `EXHostViewController` in the shared dock popover. It is non-activating and becomes key on click, and Escape closes it. The scene is drawn by the plugin's process, which can take a click on it in a window of its own. The first Trendi run showed this: every click in the deck closed the panel, while clicks in DOKK's header did not. The popover's `remoteContent` option treats any click inside the panel's body as inside, whichever window or app received it. Size is the plugin's content plus a 40 pt header and a 10 pt pointer, clamped to 280 × 220 through 560 × 420. Live resizes animate.
- **Tile and panel menus.** The same `NSMenu` serves the tile and the panel's More button.
- **Stopped state.**
  - Tile: grey, with a restart chip, and the badge hidden.
  - Panel: "stopped · Restart" in place.
- **Settings.** A Plugins section with the puzzle-piece symbol, and a waiting count on the sidebar row. Dock Extras moved to `plus.app.fill`.
- **Housekeeping.** Unpinning, disabling, or uninstalling a plugin ends its session with `willDisconnect` first. Closing the panel ends its scene. The sample plugin exits three seconds after DOKK's last connection closes.
- **Sample plugin.** The `DOKK Sample Plugin` scheme. It isn't embedded in DOKK, and DOKK doesn't depend on it.
- **Analytics.** `plugin_*` and `plugins_*` events with counts, durations, surfaces, and flags but no plugin identity, listed in ANALYTICS.md.

### Validation status

Every build went to a scratch `-derivedDataPath`:

- `xcodebuild -scheme DeeDock -configuration Debug build`: **BUILD SUCCEEDED**, no warnings in the plugin files.
- `xcodebuild -scheme "DOKK Sample Plugin" -configuration Debug build`: **BUILD SUCCEEDED**.
- `xcodebuild -scheme DeeDock -configuration Debug build-for-testing`: **TEST BUILD SUCCEEDED**.

Checked on build products without launching anything:
- `lsregister -dump` lists `de.benjaminkraatz.DeeDock.dev.plugin` with DOKK Dev as its parent;
- `pluginkit -m -v -p de.benjaminkraatz.DeeDock.dev.plugin` lists the sample extension;
- `codesign --verify --deep --strict` passes on DOKK Dev with the `.appexpt` inside.

`DeeDockTests/DockPluginTests.swift` covers:
- pins: auto-pin once, unpinned stays unpinned, and persistence;
- panel sizing and clamping;
- contract decoding and round trips;
- badge display rules;
- the plugin section's dividers and island.

`DeeDockTests/DockPluginControllerTests.swift` drives the controller through fake sessions:
- auto-pin and start;
- `panelOpened` delivered once the plugin first answers, and after a restart with the panel open;
- a scene failure while starting stops the plugin;
- unpinning and removal end the session.

The tests were compiled but not run, following `AGENTS.md`. Release was not built, so a Release build product with DOKK's bundle ID never entered LaunchServices.

The app was not launched. Not exercised:
- approval in the system window;
- the tile, badge pushes, and the panel in a real dock;
- typing in a plugin's text field inside the non-activating panel;
- crash and restart;
- a menu item marked `opensPanel` (the sample's **Bump Badge in Panel**) opening the panel before the plugin hears the choice;
- live resizing;
- unpinning ending the plugin process;
- auto-pin on approval;
- rescans after installing a plugin while DOKK runs;
- Islands with a plugin island;
- side and top docks;
- VoiceOver, Reduce Motion, and Reduce Transparency;
- two displays.

Also open:
- whether DOKK and DOKK Dev, both installed and both declaring the shared point, each see and approve the same plugin;
- loading a plugin from another team;
- whether a Mac App Store app may ship a DOKK plugin, which Trendi's TestFlight build will answer.

## Robi on your windows (DEE-142)

Built on `benn/window-agent-companion` after the mockup `docs/mockups/robi.html`. The feasibility spike (`codex/window-companion-spike`, never merged) supplied the measurements. How it is built and why is in [ROBI.md](ROBI.md).

### Implemented

- **Tracking.** `RobiWindowTracker` follows the frontmost app's focused standard window through `NSWorkspace` and an AX observer. Title-bar drags are predicted from global mouse monitors and checked against real bounds after four events. Other moves come from SkyLight events 806 and 807, gated to macOS 27, with AX notifications as the fallback. Secure text fields, system UI, DOKK, and excluded apps get no Robi.
- **Panel.** `RobiPanel` is borderless and non-activating, joins all Spaces and full-screen apps, and Mission Control hides it. The tab sits above the window, or inside its top edge when nothing fits above. It retracts into the old window and emerges from the new one when focus moves, and its colour is sampled under the tab.
- **Context.** The AX selection comes first, with text markers for web content and Electron/Chromium accessibility switched on for the request. The selection sheet takes region drags. Whole windows use their AX text or a picture with recognized text. OCR is prewarmed when Robi starts.
- **Answers.** `RobiAgent` runs the on-device model or Claude Haiku, Sonnet or Opus 5.5 (`ClaudeForFoundationModels` 0.2.3, the person's API key in the Keychain, Medium or High effort; Sonnet by default) through one `LanguageModelSession`. The menu-command tool only proposes; commands run on a click. (DEE-146 later widened this to up to three steps; see below.)
- **Actions.** Copy, Replace Selection through AX, Paste into the app with the clipboard restored, and Run for a proposed command.
- **Settings.** A Robi page under Windows & Focus with the switch, the ⌥⇧⌘R shortcut (Carbon hot key ID 17), the answer model, the API key, effort, hidden apps, and the permissions card.
- **Discovery and analytics.** A `robi` Discovery callout. Count-only `robi_opened`, `robi_answered`, and `robi_action` events, plus `setting_changed` with `area = robi`. Model calls go to PostHog LLM analytics through `AIObservability` (added in the pointing follow-up below).

### Pointing at the window and LLM analytics (follow-up)

Built on `codex/robi-pointing`.

- **Landmarks.** `RobiWindowText` now records each text element, heading, field, and labelled control with its frame in window-local top-left points (`RobiLandmark`). Region and fallback pictures turn Vision's line boxes into landmarks the same way. The model reads them as `[#12 button @ 812,44] Send` lines and links what it mentions as `[the Send button](#12)`.
- **References.** `RobiReferencedAnswer` takes the links out of the streamed answer, holds back a link that has not fully arrived, and drops numbers the context doesn't have. The card shows the words with a dotted underline; Copy, Replace, and Paste get plain words.
- **Spotlight.** Clicking a reference opens `RobiSpotlight`, a click-through panel over the window under Robi's panel: a soft dim with a ring and one pulse, fading after 5 s. It follows the window, hides when the interaction ends, and announces itself to VoiceOver. Reduce Motion drops the settle, pulse, and slide; Reduce Transparency drops the glow and strengthens the dim.
- **Attach Picture.** A switch at the end of the prompt bar for whole-window context, stored as `RobiSettings.attachWindowPicture`. On, the window's picture goes with every question beside its text; off, it is taken only as the existing fallback for thin text. Flipping it after the window was read adds or drops the picture without reading again.
- **LLM analytics.** `robi_answer` (both models, with token usage and errors) and `robi_suggest_questions` spans, one trace per interaction. Privacy copy in Robi's settings, the answer card footers, and the Privacy card's exception note now says this.

Validation: `build` and `build-for-testing` of the `DeeDock` scheme into a scratch `-derivedDataPath` with `CODE_SIGNING_ALLOWED=NO` both succeeded, with no warnings in `DeeDock/Robi/`. `DeeDockTests/RobiPointingTests.swift` (reference parsing while streaming, window-local and Vision coordinates, the landmark listing, the new setting) was compiled but not run. DOKK was not launched: clicking references, the spotlight on real windows and displays with different scales, the picture switch, and events arriving in PostHog are untested by hand.

### Acting in the app (DEE-146)

Built on `codex/dee-146-robi-actions`. How it works is in [ROBI.md](ROBI.md#proposing-steps).

- **Steps.** The model may propose up to three steps, run in order by one click on **Run** or by Return: menu commands, presses on buttons, links and options, toggles, and typing into fields. Nothing runs until the person clicks **Run** or presses Return.
- **Menu.** Read once per interaction, up to 400 items within 1.5 s, with a fair share for each top-level menu. The instructions show an overview, and `list_menu_commands` pages through the rest. The on-device model gets the same tools with smaller pages.
- **Elements.** The window's actionable `AXUIElement`s are kept with the context by landmark number. Each step checks its target's role again before acting, and a control its label too. A field is checked by role alone, since its label is usually its text, which may have changed.
- **Card.** One step is its own button; two or three are listed with their progress above **Run N Steps**. The answer gives up height to the list, since the card's height is fixed.
- **Analytics.** `robi_steps_run` with counts per kind and how many ran.

Validation: `build` and `build-for-testing` of the `DeeDock` scheme into a scratch `-derivedDataPath` with `CODE_SIGNING_ALLOWED=NO` both succeeded, with no warnings in `DeeDock/Robi/`. `DeeDockTests/RobiActionTests.swift` (menu overview and pages, the three-step limit, refusing unknown paths and wrong element kinds) was compiled but not run. DOKK was not launched: proposing and running steps in real apps, with either model, is untested by hand.

### Validation status

Every build went to a scratch `-derivedDataPath` with `CODE_SIGNING_ALLOWED=NO`:

- `xcodebuild -scheme DeeDock -configuration Debug build`: **BUILD SUCCEEDED**, no warnings in `DeeDock/Robi/`.
- `xcodebuild -scheme DeeDock -configuration Debug build-for-testing`: **TEST BUILD SUCCEEDED**.

`DeeDockTests/RobiGeometryTests.swift` covers placement above and inside, display clamping, coordinate conversion, drag prediction (title band, menu-bar limit, stall detection), lenient settings decoding, and keeping the API key out of UserDefaults. The tests were compiled but not run, following `AGENTS.md`.

The spike's probes on macOS 27.0 exercised the mechanisms Robi is built on, against throwaway windows only:
- tracking latency for each geometry source;
- SkyLight events from a normal process;
- cross-process AX replace;
- typing into a non-activating key panel while another app stays frontmost;
- the on-device model with an image;
- OCR cold start.

DOKK itself was not launched. Not exercised:
- Robi in a running DOKK: hover, clicks, drags, resizes, the selection sheet, and the morph into the prompt bar and card;
- the selection-first flow in Electron and Chromium apps, Replace Selection, Paste into a terminal, and Run;
- Claude with a real key at both efforts, and the key prompt in the card;
- Spaces, full screen, Mission Control, Stage Manager, sleep and wake, and displays with different scales;
- VoiceOver, Reduce Motion, and Reduce Transparency.

## Hub Apps uninstall (DEE-141)

Built on `codex/dee-141-hub-uninstall` after the confirmed mockup `docs/mockups/hub-uninstall.html` (attached sheet). Behavior is in [LAUNCHER.md](LAUNCHER.md#uninstall).

### Implemented

- **Menu.** `LauncherApplicationMenu` ends with **Uninstall…** when `LauncherState.uninstall` is set (only the Hub sets it) and `AppUninstallPathPolicy.allowsApp` accepts the bundle.
- **Inspection and scanning.** `AppUninstallInspector` reads:
  - Info.plist and the code signature (team, app groups);
  - embedded bundles and helper identifiers;
  - the `_MASReceipt` and Spotlight's receipt type (`ProductionSandbox` means TestFlight).
- **Matching.** `AppLeftoverRules` (pure) decides what is selected, only offered, or skipped. `AppLeftoverScanner` lists the folders, marks items macOS privacy protection hides, and measures space on disk.
- **Safety.** `AppUninstallPathPolicy` allows only:
  - an unprotected app bundle outside `/System`;
  - a direct child of a known per-app data folder;
  - a home dot-folder other than `.ssh`, `.Trash`, and similar.

  The session checks it again right before moving anything.
- **Removal.** `AppUninstallSession` runs it:
  - It quits the app, then moves root-owned items through `/usr/bin/osascript` and a Finder `delete`, all in one request. The paths travel as arguments, so a held Apple Event reply never blocks the main thread.
  - It moves the rest with `NSWorkspace.recycle`. If App Management refuses the app bundle, it falls back to Finder.
  - Nothing is attempted on protected items, and data is never removed when the app couldn't be.
- **Holding the Hub open.** `HubAppsUninstaller` takes a Hub hold while removal runs. Afterwards it unpins the app on every display, drops it from Favorites, and refreshes the library.
- **Full Disk Access.** The card opens the Privacy pane, then offers **Relaunch DOKK**. `AppUninstallRelaunch` saves the pending app for 15 minutes, and `DockCoordinator.restorePendingUninstall()` reopens the sheet.
- **Analytics.** One `hub_app_uninstall` event per sheet, plus the `uninstall_relaunch` Hub trigger. Counts and categories only.

### Validation status

All builds went to a scratch `-derivedDataPath`:

- `xcodebuild -scheme DeeDock -configuration Debug build`: **BUILD SUCCEEDED**, no warnings in the new files.
- `xcodebuild -scheme DeeDock -configuration Debug build-for-testing`: **TEST BUILD SUCCEEDED**. `AppLeftoverRulesTests` and `AppUninstallPathPolicyTests` were compiled but not run, following `AGENTS.md`.
- A read-only harness built from the scanner sources listed what the sheet would offer for Warp, Slack, Chrome, NordVPN, OrbStack, Beat (App Store), Visual Studio Code, Macs Fan Control, and Xcode, on macOS 27. It moved nothing. Findings:
  - Safari and DOKK are refused.
  - Sibling products (`com.google.chrome.for.testing`) and DOKK's `.dev` variants land in Possibly related.
  - Sparse VM disks needed allocated sizes. OrbStack's group container measured 927 GB logical against 377 MB on disk.

The 24 Oct spike, with a test app rather than DOKK, established:
- Finder's password prompt for root-owned apps (right `com.apple.desktopservices.scripted`, asked per request);
- the silent container denial without Full Disk Access;
- that a running process gets Full Disk Access only after a relaunch.

The app was not launched. Not exercised:
- any uninstall performed by DOKK itself;
- whether one Finder request with several root-owned items asks for the password once;
- whether DOKK's Developer ID signature, or Full Disk Access, avoids the App Management notification;
- the relaunch and sheet restore;
- unpinning across several displays;
- a standard (non-admin) user;
- VoiceOver and keyboard use of the sheet.

## Apps' own Dock menu items

### Implemented

- A running app's context menu shows the rows it adds to its macOS Dock menu, above Open, while the macOS Dock is tucked away.
- `SystemDockMenuReader` opens the Dock tile's menu with `AXShowMenu`, reads it, and dismisses it, with a 300 ms limit. Pressing a row reopens the menu, checks the title at every level, and presses it through the Dock.
- `SystemDockMenuFilter` keeps the app's rows by menu shape, because Accessibility exposes nothing that separates them from recents, windows, and the Dock's own commands.

### API limitations

macOS has no public way to ask another app for its Dock menu. `applicationDockMenu` runs only inside the owning app, and the Dock fetches the result over a private channel (`CopyAppMenu`). The read depends on undocumented Dock behaviour and on the menu layout observed on macOS 27, so check both on each new macOS version.

### Validation status

Measured on a Mac with three displays with 60 fps ScreenCaptureKit capture, using a debug probe that read and dismissed the menu:

| Scenario | Result |
| --- | --- |
| Dock tucked away, menu held open up to 500 ms | Nothing in captures; the user saw nothing during a 1.5 s hold on the Dock's display |
| Dock visible, menu held open 400 ms | Menu captured, which shows capture can see it |
| Dock visible, immediate read and dismiss | Every read flashed for about 30–60 ms: 5 of 8 painted the menu, 3 only the tile highlight |
| Read time | 44–90 ms typical, 236 ms for the first read through DOKK |
| DOKK on the same display as the tucked Dock | The user confirmed no second menu and a normal DOKK menu |

The filter's rules come from Finder, Helium, ChatGPT, Xcode, Ghostty, WhatsApp, and T3 Code. The app and test target compile. Tests were not run, and the built menu has not been exercised by hand.

### Hands-on acceptance

- Tucked Dock: Xcode shows **Open Developer Tool**, and a row inside it opens the tool.
- A plain row, such as **New Window** in a browser, runs and brings the app forward as it does from the macOS Dock.
- Recents, windows, Options, and the Dock's commands stay out, including for Finder with windows open.
- An app that adds nothing opens its menu with no empty section.
- Restored Dock: no rows, no read, and no delay.

Fullscreen apps and plain auto-hide without DOKK's tuck are not covered. VoiceOver reaches the rows through the context menu; the tile's accessibility actions do not include them.

## Vapor (DEE-160)

Built on `codex/vapor-orb` after the confirmed mockup `docs/mockups/vapor-orb.html`. Behavior and engineering notes are in [VAPOR.md](VAPOR.md).

### Implemented

- **Toggle.** A **Vapor** checkmark item in the Tools section of the menu-bar menu. There is no shortcut. The on/off state, the folder list and the orb's position on each display persist.
- **Orb.** A non-activating floating panel, drawn as lit glass:
  - The light comes from a virtual lamp above each display's top centre.
  - Folder icons fill it in a seeded 2D physics pile that sleeps once settled.
  - It sloshes when dragged, squashes when a folder lands, and shakes when it refuses one.
- **Drop policy.** `VaporDropPolicy` refuses files, symbolic links, packages, home, the standard home folders, system locations, volume roots and Vapor's own staging folders.
- **Classification.** `VaporClassifier` matches names plus sibling markers. `dist`, `build` and `out` are tagged but never suggested.
- **Deletion.**
  - `VaporDeletionEngine` writes the ledger entry before it renames anything.
  - Renames use `renamex_np(RENAME_EXCL)` into a staging folder on the same volume, or in place as a fallback.
  - Undo renames back and never overwrites.
  - `VaporRemover` runs `removefile` on at most four top-level children at a time.
  - Launch recovery only finishes removals; it never restores.
- **Finder suggestions.**
  - `VaporFinderObserver` watches Finder's activation, plus focus and title changes over Accessibility when trusted.
  - `VaporFinderReader` reads `Finder window 1`'s target after checking Automation permission without prompting.
  - `VaporSuggestionScanner` lists the folder's direct children.
- **Panel and callouts.**
  - The panel grows out of the orb, with a Found-in section, size shimmer and count-up, Hold to Delete (0.9 s), and rows that fly into the orb on delete.
  - The Undo capsule shows a 5 s countdown ring, then "Put back" or "Freed".
- **Analytics.** `vapor_toggled`, `vapor_folders_added`, `vapor_deleted` and `vapor_undo`. Counts and buckets only.
- **Automation prompt text.** `NSAppleEventsUsageDescription` now mentions Vapor.

### Validation status

- `xcodebuild … -only-testing:DeeDockTests … test` into a scratch `-derivedDataPath` (unsigned, as CI runs it): **1370 tests in 174 suites passed**, with no warnings in Vapor files.
- The Vapor suites cover:
  - the classifier and its sibling markers;
  - the drop policy;
  - staging, undo, removal, ledger recovery and the in-place fallback, all on temporary folders;
  - panel, callout and suggestion geometry across displays with negative origins;
  - the lamp;
  - the controller state machine;
  - hold progress;
  - Finder result parsing;
  - physics (settles, no deep overlaps, sleeps, evaporate finishes).
- The opt-in `VaporSnapshotTests` (`TEST_RUNNER_VAPOR_SNAPSHOT_DIR`) rendered the orb, pile, evaporate, panel, callouts and suggestions in light and dark. The renders were compared with the mockup. Offscreen rendering cannot draw Liquid Glass, and it captures motion at rest.

The app was not launched, because a production DOKK was running on the same Mac. Nothing below has been exercised on screen.

The first hands-on run found that the orb took no clicks or drags: Liquid Glass is composited outside the window's backing, so the clear window passed every click on the sphere to the window behind it. `VaporOrbPointerGate` now sets `ignoresMouseEvents` from the pointer position, `false` over the sphere and `true` elsewhere. The fix was built but has not yet been exercised on screen.

### Hands-on acceptance

- Turn Vapor on and off from the menu bar. The orb appears with its gather animation, then disappears, and comes back with the same folders and position.
- Drag folders from Finder onto the orb and onto the open panel. Check that a file, Home, Downloads and an app are refused, with a shake.
- Click and drag the orb without DOKK becoming the active app. Check that Finder stays frontmost and the pile sloshes.
- Click a suggestion bubble next to the orb. This checks that clicks pass through the orb window's transparent margin, which the bubbles depend on.
- Turn on Finder access from the panel, then move between folders in Finder. Check that suggestions follow, both with and without Accessibility.
- Hold to Delete on a real `node_modules`. Check that the folder vanishes from Finder at once, that Undo restores it within 5 s, and that the "Freed" capsule appears after.
- Quit DOKK during the undo window and relaunch. The staged folder should be removed and not restored.
- Move the orb across displays, including one with a negative origin, through sleep and wake, and over a full-screen app.
- Check VoiceOver on the orb, rows and delete action. Check Reduce Motion and Reduce Transparency.

## DEE-163 Flix Files

Flix Files was removed later; see [Flix Files removed](#flix-files-removed). Flix Pick, below, stays. The checklists in this section are kept as history.

Built on `codex/dee-163-flix-files` after the confirmed mockups `docs/mockups/flix-files-v2.html` and `docs/mockups/flix-files-ai.html`, in four phases: A (foundation and the full UI), B1 (window reading, conversions, sensitive guard, web links), B2 (intelligence), and C (analytics and the integration between B1 and B2). B1 and B2 were built on their own branches and merged here. Architecture, privacy, analytics, and limits are in [FLIX.md](FLIX.md). None of the four phases has been exercised on screen; every checklist below is open.

### Phase A: foundation and UI

#### Implemented

- History with merge, dedupe, tombstones, a 5,000-item cap that spares flagged items, a separate noise cap, and debounced JSON files in `DDock/Flix/` (`Flix-dev/` for development builds).
- Sources: Spotlight recents including folders, FSEvents on allowed watched folders (downloads with their page, screenshots, new and saved files), app activations. Rule-based noise.
- Dock tile with live thumbnail, unseen badge, ✦ pill slot, plain drag of the newest item, Option-drag to reorder, file drops kept. Optional menu bar item.
- Panel anchored above the tile or at the pointer (⌃⌥⌘F, configurable), sidebar, grouped list, rows, cards, sheets, dialogs, footer toast with Undo, context menu, keyboard, multi-select, drag out with stepping aside, drops on Favorites and the panel.
- Every ✦ surface wired to `FlixIntelligence` slots, hidden while no provider is installed.
- Settings → Flix Files with the shortcut recorder, watched folders and explicit access, web links and intelligence switches (which phases B1 and B2 act on), history clearing, and a privacy note. Discovery tip.

#### Validation status

- `xcodebuild … build` and `… build-for-testing` with an isolated derived-data folder: both succeeded with no warnings in Flix files.
- `DeeDockTests/Flix/` compiles: settings defaults and decoding, history merge, removal, cap, partial downloads, unseen count, persistence and recovery, storage folders, download-page stripping, noise rules, Smart Filter rules, sidebar filters, time sections, the shortcut recorder rules and conflicts, the list builder's noise, search, and versions, panel placement on displays with negative origins, and the read policy. **The tests have not been run.**
- The app was not launched. Nothing below has been exercised on screen.

#### Hands-on acceptance

- [ ] On a fresh install, the Flix Files tile appears after the Notification Feed and Harbor tiles, shows the newest item, and survives a relaunch with its position.
- [ ] Take a screenshot with a watched Desktop allowed: the tile pops, the badge counts 1, and opening the panel clears it.
- [ ] Download a file in Safari and Chrome into an allowed Downloads: one row "Downloaded from <host>", no partial-download row left behind.
- [ ] Open a file and a folder in Finder: both appear as Opened without any folder prompt.
- [ ] With Downloads not yet allowed, no Files and Folders prompt appears at launch or in the background. The panel's card and Settings' **Allow…** each show the prompt once; allowing starts watching at once.
- [ ] Click the tile: the panel springs out of it above a bottom dock, beside a left or right dock, and below a top dock, fully on screen at the display's edges.
- [ ] Press ⌃⌥⌘F with Safari in front: the panel opens at the pointer, the newest row is selected, Return opens it, Escape closes the panel and Safari is in front again.
- [ ] Hover over the tile and over rows: nothing opens and focus never moves.
- [ ] Clicking the tile while the panel is open closes it without reopening. Clicking another dock tile closes it and does nothing else. Clicking another app closes it.
- [ ] Opening Flix Files closes an open Shelf, folder stack, notification feed, plugin panel, and anchored Hub; opening any of those closes Flix Files.
- [ ] Drag a row into a browser upload field: the panel fades aside as the pointer leaves it, the drop works, and the panel closes. With the pin on, it comes back. Escape during the drag brings it back.
- [ ] Drag three selected rows (⌘-click, ⇧-click) into Mail: all three attach.
- [ ] Drag the tile into a chat window: the newest item arrives. Option-drag the tile: it moves among the utilities.
- [ ] Drop rows on a folder favorite: they move, the toast's Undo moves them back. Drop on an app favorite: they open in it.
- [ ] Drop a Finder file on the tile and on the panel, and a URL from Safari on the panel: each is kept as an item.
- [ ] Keys: ↑↓ and ⇧↑↓, ↩, ⌘↩, Space (Quick Look, arrows follow, Escape closes only Quick Look), ⌘C, ⌥⌘C, ⌘K, ⌘D, ⌘F, typing to search (first character kept), ⌫ with Undo, ⌘⌫ to the Trash.
- [ ] Context menu items work on one and several rows; Rename… renames with Undo.
- [ ] Smart Filter built by hand shows matching items and picks up a new download by itself; deleting it from its context menu works.
- [ ] Noise (an autosave, an `.o` file, a `.crdownload`) is hidden, counted in the footer, and **Show** reveals it dimmed.
- [ ] Settings: each switch takes effect immediately; turning Flix Files off removes the tile, menu bar item, and shortcut. Record ⌃⌘J: the old shortcut stops and the new one opens the panel. Recording ⌥⇧⌘Space or ⌘Q is refused; a key without a modifier asks for one; a combination another app holds shows the orange row.
- [ ] Menu bar item on: it shows the unseen count and opens the panel under it.
- [ ] Reduce Motion: crossfades instead of springs and pops. Reduce Transparency: solid panel and tile. Light and dark appearance. VoiceOver reads rows, the tile's value, and toasts.
- [ ] Two displays with different edges and a display with a negative origin; Spaces and a full-screen app; unplugging the display the panel is anchored to; sleep and wake with the panel open.
- [ ] Discovery: the Flix Files tip appears after the earlier tips and **Open Flix Files** opens the panel; opening it any other way suppresses the tip.

### Phase B1: window reading, conversions, sensitive guard, web links

Built on `codex/dee-163-b1` and merged. How each part works, the per-browser table, and the limits are in [FLIX.md](FLIX.md#window-reading-and-fits-this-window).

#### Validation status

- `xcodebuild … build` and `… build-for-testing` with an isolated derived-data folder: `** BUILD SUCCEEDED **` and `** TEST BUILD SUCCEEDED **`, no warnings in Flix files (all Flix sources recompiled).
- New tests compile, **not run**: token stripping, excluded sites, web documents, private-window markers, omnibox values, link relations (`FlixLinkRulesTests`); fallback parsing, size limits, the text threshold, scoring, synonyms, ranking, upload-page filtering (`FlixWindowFitsTests`); conversion decisions, copy names, drag labels, ID, IBAN, card, and key rules, outside targets (`FlixConversionAndSensitiveTests`).
- The app was not launched. No browser, Accessibility tree, capture, model call, conversion, or drag below has been exercised.

#### Hands-on acceptance

- [ ] Safari on an upload page that says "Attach the signed contract and this month's invoice. PDF only · max 5 MB": opening the panel shows **✦ Fits portal.example.com** with both items and "read via Accessibility"; reopening on the same page does not read again.
- [ ] A Chromium browser and an Electron app: the read turns on the web tree for the read only (`AXEnhancedUserInterface` is off again afterwards, window animations unaffected).
- [ ] A window without accessibility text (a canvas or a remote desktop) with Screen Recording granted: the chain reads **~~Accessibility~~ → Vision**; without Screen Recording it stops quietly and no prompt appears.
- [ ] A window of icons only on a Mac with Apple Intelligence: the chain ends at **Apple Intelligence**. With Apple Intelligence off, the rules still find the items on the upload page.
- [ ] Mail draft "attaching the moodboard and the packaging quote": the card names **Mail · <subject>** and suggests those files.
- [ ] Tile pill: switch between the upload tab and another tab, then to another app: the pill appears and disappears within a second, without any capture (no Screen Recording indicator) and without focus moving.
- [ ] Turning off **Suggest files for the window in front** hides the card; turning off **Show "fits here" on the tile** hides the pill and stops the observer.
- [ ] Drag a HEIC photo from the Fits card into the PDF-only portal: the drag picture says **✦ Upload as PDF · …**, the portal receives `<name>.pdf`, and the original is unchanged. A 12 MB JPEG for a 5 MB limit arrives smaller. A `.pages` file goes out unchanged.
- [ ] Drag an RTF, a Markdown file, and a `.docx` into the portal: each arrives as a readable PDF. An HTML file goes out unchanged.
- [ ] Converted copies sit in `…/T/DOKK Flix Conversions/` and are gone after quitting DOKK.
- [ ] A passport scan, an IBAN screenshot, and a `.pem` file in an allowed folder are blurred in the panel and, when newest, on the tile, within a minute of arriving. A protected folder that was not allowed is never read and never prompts.
- [ ] Drag the passport scan into a browser: the question appears with **Send Anyway**, **Not Sensitive**, and **Cancel**. Into Finder or Preview: no question. **Not Sensitive** removes the blur and the question for good, also after a relaunch.
- [ ] Turning the sensitive guard off removes every blur.
- [ ] Track web links on: a download from Chrome, finishing while its page is in front, adds a link row "Source of “<file>”"; dropping a Flix file into a Chrome page adds "↑ You sent 1 file here".
- [ ] A Google Doc in Chrome kept in front for 30 seconds is kept and listed under **Web documents**; switching tabs before 30 seconds keeps nothing.
- [ ] **Pages you read** on: a page read for two minutes is kept; a page left in front while away from the Mac is not.
- [ ] An Incognito window in Chrome, an InPrivate window in Edge, a Private window in Brave and Firefox, and Arc's incognito: nothing is kept automatically. Repeat with the browser's UI in German. Safari: nothing is kept automatically from any window.
- [ ] Banking and health sites (a bank's login, a patient portal) and a site on the user's list are never kept automatically.
- [ ] A page whose address carries `?token=…`, `?code=…&state=…`, or a signed S3 link is stored without its query.
- [ ] With a browser in front, **Save this page** keeps the page and turns into **Saved**; it also works in Safari and in a private window, because it is deliberate.
- [ ] Link rows show a monogram; with **Load site icons** on, the site's icon after a moment and no request while it is off. A click opens the page in the browser it came from; dragging a link into Finder makes a `.webloc`, into a browser opens the page.
- [ ] VoiceOver reads the Fits rows with their conversion, the sensitive reason, link relation lines, and the Save this page card. Reduce Motion: the card and chips appear without animation beyond a fade.

### Phase B2: intelligence

Built on `codex/dee-163-b2` and merged: search in plain words, Threads, captions, rename suggestions, key facts, folder suggestions, versions, Tidy, Smart Filters from a sentence with the filter tip, Where were you?, More like this, drag memory, and Ask Robi, with Lookout accessors and AI observability's per-call content opt-out. Details in [FLIX.md](FLIX.md#phase-b2-intelligence).

#### Validation status

- `xcodebuild … build` and `… build-for-testing` with an isolated derived-data folder: both succeeded with no warnings in Flix, Lookout, Robi, or AI observability files.
- New tests in `DeeDockTests/Flix/` compile: rule-based query parsing in English and German, search matching with totals, captions, and Lookout paths, cryptic names, rename sanitizing and collisions, version families and ranks, Thread clustering without Lookout, Thread identity overlap, drag memory counts and the filter tip, fact extraction from text and metadata, model facts checked against the text, and the content opt-out. **The tests have not been run.**
- The app was not launched. No Apple Intelligence or Claude call, no Lookout query, and no file reading has been exercised.

#### Hands-on acceptance

- [ ] With Apple Intelligence on, take a screenshot of an error: within a minute its row shows a caption instead of "New screenshot" and a **✦ Rename** pill; renaming keeps `.png`.
- [ ] Download an invoice PDF into an allowed Downloads: chips show its due date and total; with a Finance folder in the history, **✦ Move to Finance** appears. A file in a folder DOKK may not read gets no caption and causes no prompt.
- [ ] Without Apple Intelligence: no captions or renames, facts still appear for readable PDFs, search still makes tokens from the rules.
- [ ] Search "invoices over €1,000", "contract sent last week", "Fotos von gestern", "Rechnungen über 1.000 €": tokens match the sentence, ✕ on a token widens the list, typing again cancels the earlier search. With Lookout on, a file found by its content shows **✦ by meaning**.
- [ ] Work on three files in one project folder within an afternoon: a Thread appears in the sidebar, first with the folder's name, then with Apple Intelligence's name and summary on its card. A new file in that folder joins the same Thread without changing its selection.
- [ ] Have "Contract draft v2", "Contract draft v3", and "Signed contract" in the history: one row with a **3 versions** pill; dragging v2 out asks about the newer version.
- [ ] Tidy: suggestions list renames and moves; unchecking one leaves it alone; **Apply** renames and moves, Undo restores names and places.
- [ ] New Smart Filter from "everything for <a folder you use>": the proposal shows "Location contains … or about … by meaning" and a count that matches the list after adding it. "tax stuff" gets a 🧾 filter.
- [ ] On the first open of a day after working the day before: **Where were you?** names yesterday's threads; **Reopen** opens their files; the card does not come back that day, also after a relaunch.
- [ ] **More like this** on a PDF with Lookout on lists related files from the history; with Lookout off, files from the same folder.
- [ ] Drag PDFs into the same browser three times: rows of PDFs say "↺ you've sent PDFs here before" when that browser is in front, and a toast says what Flix Files noticed. **Forget** in Settings clears it.
- [ ] Open files in one folder three mornings: one filter tip appears in the sidebar, once.
- [ ] Ask Robi with Claude and a key: suggested questions fit the selection, the answer streams, and closing the sheet stops it. With Claude and no key: the sheet says to add one. With the on-device model: the privacy line says nothing leaves the Mac. PostHog's `$ai_generation` for `flix_ask_robi` and every `flix_*` span has no `$ai_input` or `$ai_output_choices`.
- [ ] Turning off captions, Threads, folder suggestions, or drag memory hides that surface at once and stops its background work. No reading or model call happens while a drag is in progress.

### Phase C: analytics and integration

Analytics after the approved spec: `flix_session_ended` once per open, `flix_drop`, `flix_search_ended`, `flix_fits_computed`, `flix_tidy`, `flix_suggestion_acted`, `flix_smart_filter_created` and `_removed`, `flix_thread_used`, `flix_morning_card`, `flix_more_like_this`, `flix_robi_asked`, `flix_sensitive_marked_safe`, `flix_versions_expanded`, `flix_link_saved`, `flix_folder_access`, `flix_shortcut_registration`, `flix_tip_shown` and `flix_tip_acted`, `setting_changed` with `area = flix`, 21 `usage_summary` counters, and ten `flix_*` person properties (PostHog only). Integration: Fits this window matches by meaning through Lookout and breaks ties with drag memory, the Robi row in Settings follows Robi's chosen model, the engine rows follow Lookout, Apple Intelligence, and Robi as they change, and a sensitive item's drag image is blurred. Details in [FLIX.md](FLIX.md#analytics) and [ANALYTICS.md](ANALYTICS.md#flix-files).

#### Validation status

- `xcodebuild … build` and `… build-for-testing` with an isolated derived-data folder (`DD-C`): `** BUILD SUCCEEDED **` and `** TEST BUILD SUCCEEDED **`, no warnings in Flix or Analytics files.
- New tests in `DeeDockTests/Flix/FlixAnalyticsTests.swift` compile, **not run**: event names and properties, kinds listed once, no file name in a payload, app categories, page kinds, folders, credential counting, shortcut tokens and their grammar, settings reduced to counts and tokens, item kinds and events, the first action and outcome rules, Fits acceptance, ISO weekdays, one session per open with a search visit inside it, meaning scores in Fits, and drag memory's tie-break.
- The app was not launched. No event has been sent, and nothing has been checked in PostHog.

#### Hands-on acceptance

- [ ] With the debug menu's sending on, open the panel with ⌃⌥⌘F, drag a row into a browser, and check PostHog's DOKK project: one `flix_session_ended` (`trigger = shortcut`, `outcome = dragged_out`, a rank and section for the first action, `keyboard_only = false`) and one `flix_drop` with the browser's category and no name, path, host, or title anywhere.
- [ ] Open and close the panel ten times by the tile, the shortcut, the menu bar item, and Discovery: exactly ten `flix_session_ended` with the matching `trigger` and `placement`, and the close reasons `escape`, `clicked_away`, and `shortcut_toggle` where nothing was done.
- [ ] Search "contract sent last week", remove a token, and open a result: `flix_search_ended` with `query_word_count = 4`, the token types, `tokens_removed`, the parser, and `outcome = opened`; the sentence appears nowhere.
- [ ] Drag a sensitive file into a browser and **Cancel**, then answer **Send Anyway** and drag again: one `flix_drop` with `warning_resolution = cancel` and no target, then one with `send_anyway` and a target.
- [ ] Record a new shortcut: `setting_changed` (`area = flix`) for `shortcut_customized` and `shortcut_combo`, and `flix_shortcut_registration` with the new combo token. Add a watched folder: `watched_folder_count` changes, no path.
- [ ] After a day, `usage_summary` carries the `flix_*` counters, including `flix_open_latency_ms_sum`, `_count`, `_max` and the window-read triple; the person profile has the ten `flix_*` properties.
- [ ] `$ai_generation` events from Flix Files (`flix_caption_*`, `flix_search_understand`, `flix_thread_name`, `flix_smart_filter`, `flix_morning`, `flix_ask_robi`) carry no `$ai_input` or `$ai_output_choices`; the window interpreter and the sensitive scanner send none.
- [ ] With Lookout reading a folder of contracts, a window asking for "the signed agreement" suggests a scanned contract whose name shares no word with it; with Lookout off, only name matches appear.
- [ ] Settings → Flix Files → What powers it: with Robi on the on-device model and no key, the Robi row says **On this Mac**; switching Robi to Claude without a key changes it to **Not set up** at once, and saving a key to **Claude**. Turning Lookout off or on updates its row without reopening Settings.
- [ ] Drag a blurred (sensitive) row and the tile when its newest item is sensitive: the drag picture is blurred with a lock.

### Review fixes (R1)

Fixes for the cross-model review of PR #432, on the same branch. Details in [FLIX.md](FLIX.md).

#### Implemented

- Numbers from window text, OCR, files, and model output are checked for finiteness and bounds before every integer conversion (`FlixNumbers`).
- AI observability sends only a closed error code (`AIObservability.ErrorCode`) for calls with `includesContent: false`, whatever the caller passes; Ask Robi and every `FlixLanguageModel` call pass codes.
- A browser window counts as normal only when the toolbar holding its address (and, for Firefox, its title) was read completely within the budget; anything less is unknown.
- Download pages follow the web-link settings (`FlixSourcePolicy`): full page only while tracking is on, host only while it is off, nothing for excluded sites; stored histories are migrated at launch. A download becomes a link row only when a normal window of the browser in front shows a page on its site.
- Stored addresses lose their whole query (except a document key for OneDrive, SharePoint, and Confluence); credential routes, share links, and secret-looking path segments are not stored at all, except the document paths of known web-document services.
- Turning Flix Files off cancels and blocks every background pass, worker, observer, and conversion; nothing starts at launch while it is off.
- The read policy follows symbolic links without touching what they point to first; the folder watcher skips links and reads attributes with `XATTR_NOFOLLOW`.
- DOKK's own drop targets (Shelf, Trash, folder, drive, and app tiles) get originals instead of converted upload copies; copies are substituted only while the window the panel read is still in front.
- Moves report each file; the ones that moved get Undo, the rest are named in the toast. Undo of moves, renames, and Tidy verifies the file's identity and leaves changed or replaced files alone.
- Clear History keeps a cutoff date that no source event can cross.
- The front-window observer's Accessibility calls run on a dedicated thread with timeouts, after the switch settles; the web-tree switch for window reading runs detached.
- HTML and web archives are no longer converted; document imports are typed and bounded, also for the sensitive scanner and captions.

#### Validation status

- `xcodebuild … build` and `… build-for-testing` with an isolated derived-data folder (`DD-R1`): `** BUILD SUCCEEDED **` and `** TEST BUILD SUCCEEDED **`, no warnings in touched files.
- New and updated tests compile, **not run**: `FlixUntrustedInputTests` (numbers, observability codes, the master switch), `FlixFileSafetyTests` (symbolic links, partial moves, identity-checked Undo, HTML conversions), `FlixLinkRulesTests` (address policy, download-page policy, private-window evidence and the toolbar walk), `FlixHistoryTests` (clear cutoff, migration).
- The app was not launched.

#### Hands-on acceptance

- [ ] In Chrome, open an Incognito window and a normal one with many tabs: the Incognito window is never tracked; the normal one is tracked once its toolbar is read. With a slow, busy Chrome, nothing is tracked rather than a guess.
- [ ] With **Track web links** off, download a file: its row says "Downloaded from <host>" and `history.json` holds no page address for it. Download from a bank's site: no host either.
- [ ] With web links on, download from a page in a private window while a normal window is in front on another site: no "Source of" link row appears.
- [ ] Save a password-reset or invitation page with **Save this page**: nothing is kept.
- [ ] Turn Flix Files off while captions are being written: no file is read afterwards (Activity Monitor's disk reads for DOKK settle), and nothing starts after a relaunch.
- [ ] In an allowed folder, make a symbolic link to `~/Documents` (not allowed): no Files and Folders prompt appears, and the link's files show type icons only.
- [ ] Drag a converted Fits row onto the dock's Shelf, Trash, and a folder tile: each gets the original, not the PDF copy; the copy still goes to the portal when dropped there.
- [ ] Move three files to a folder favorite where one name is locked: two move, the toast names the third, and Undo returns the two. Replace a moved file in Finder, then press Undo: it stays, and the toast says so.
- [ ] Clear History, quit, and relaunch: the files you opened before the clear do not reappear.
- [ ] Switch quickly between a hung app and others: the dock stays responsive.

### Review fixes (R2)

Fixes for the second cross-model review of PR #432, on the same branch. Details in [FLIX.md](FLIX.md).

#### Implemented

- Trash, Move, Rename, Tidy, **✦ Move to …**, and drops on folder favorites check that the file at a row's path is still the one the row recorded (`FlixItem.fileIdentity`: volume and inode, plus size and modification time for files). A replaced, re-saved, or missing file is left alone, its row refreshed, and a toast says so; a row without an identity yet is checked and refused once. Identities come with the folder watcher's events and from a background pass for everything else.
- Moves, renames, Tidy, Undo, and the Trash's identity check run on a serial background worker (`FlixFileWorker`) in order; results are applied to the history on the main actor. A slow move shows "Moving …".
- Upload conversions never leave content out: multi-page TIFF and HEIC files become one PDF page per frame (up to 30); animations, multi-frame pictures for JPEG or PNG, and text documents with attachments, pictures, embedded objects, headers, or footers are declined and go out unchanged. Legacy `.doc` files are no longer converted.
- A download's full page reaches its file row only after the link tracker verified it: a normal window of an automatic-tracking browser showed that very page (not just the same site) when the download arrived. Pages stored without that verification are scrubbed to their host at launch.
- The browser walk keeps each Accessibility read's status: a failed role, label, or child-list read in the toolbar, a web area inside it, an expired walk, or an unreadable window title makes the window's privacy unknown. Toolbar labels are no longer dropped by the label cap.
- Invitation, meeting, short-link, and share-secret addresses are never stored (`FlixShareLinkDenylist`, best-effort): Discord, Telegram, WhatsApp, Signal, Zoom, Meet, Teams, Slack, Calendly, URL shorteners, WeTransfer, DocSend, OneDrive and Drive shares, iCloud shares, Box, Dropbox, MEGA, Notion sites, SharePoint sharing links.
- A drag of a flagged file always asks first, whichever app is in front (also Finder), with the 30-second grace after an answer and **Not Sensitive**. The Settings help says so.
- Protected folders are compared case- and normalization-insensitively. Background reads re-check the policy when they open a file (`FlixSafeFile`: resolved again, opened with `O_NOFOLLOW_ANY`, checked by real path, FIFOs refused) and decode the checked descriptor; thumbnails, icons, stamps, and listings use the path resolved right before the call; the folder watcher re-checks every event path.
- Hub Files (panes, sidebar, picture search), Hub Apps, and Vapor map converted upload copies back to the originals before anything is moved, copied, adopted, or deleted.
- Spotlight's gathers and updates and the folder watcher's batches merge in one pass (`record(batch:)`), with the same result as merging each event. The sensitive guard reports cached verdicts without touching the disk.
- While Flix Files is off the tile reads nothing and requests no thumbnail; turning it off cancels the thumbnail request, and turning it on refreshes the tile.

#### Validation status

- `xcodebuild … build` and `… build-for-testing` with an isolated derived-data folder (`DD-R2`): `** BUILD SUCCEEDED **` and `** TEST BUILD SUCCEEDED **`, no warnings in touched files.
- New and updated tests compile, **not run**: `FlixFileCommandSafetyTests` (identity-checked move, rename, Trash, Tidy, the identity pass, history identity rules, the worker), `FlixHistoryBatchTests` (batch merge equals sequential merging; capacity; verified download pages and the migration), `FlixConversionFidelityTests` (planner decisions; a three-page TIFF, a GIF, an RTFD with an attachment, an RTF with a picture), `FlixShareLinkDenylistTests`, `FlixSafeReadTests` (case aliases, link swaps after queueing, FIFOs), `FlixGatingTests` (the sensitive question with Finder in front, the tile while off), and additions to `FlixLinkRulesTests` (toolbar read failures, expiry, many tabs, title read failure) and `FlixFileSafetyTests`.
- The drop-site mapping for Hub Files, Hub Apps, and Vapor needs a live drag and has no unit test.
- The app was not launched.

#### Hands-on acceptance

- [ ] Download `Invoice.pdf`, then download another file with the same name so it replaces the first (or replace it in Finder). Move to Trash on the old row: nothing is trashed, the toast says it changed, and a second Move to Trash trashes the new file.
- [ ] Edit a listed document in TextEdit and save, then rename it from Flix Files: the first attempt is refused with the "changed" toast, the second renames it.
- [ ] Move a large folder to a favorite on an external or network disk: the dock and panel stay responsive, "Moving …" shows, and Undo afterwards puts it back.
- [ ] Drag a three-page TIFF onto a PDF-only upload form: the PDF copy has three pages. Drag a Word file with a picture or a header onto it: no "Upload as PDF" label, and the original goes out.
- [ ] With web links on, download a file from a normal Chrome window, then switch to another tab of the same site before the download finishes: the row says "Downloaded from <host>", no "Source of" link row appears, and `history.json` holds no page address.
- [ ] Save a Zoom, Meet, Discord, or bit.ly page with **Save this page**: nothing is kept.
- [ ] Mark a file as sensitive (a `.pem` key), open Flix Files with Finder in front, and drag it to the Desktop: the question appears.
- [ ] Drag a converted Fits row into Hub Files, onto the Hub Apps tab, and onto Vapor: each gets the original.
- [ ] Turn Flix Files off: the tile disappears and no Quick Look thumbnail is requested (no `quicklookd` activity for the newest file); turn it on: the tile shows the newest item again.

### Review fixes (R3)

Fixes for the third cross-model review of PR #432, on the same branch. Details in [FLIX.md](FLIX.md).

#### Implemented

- A Flix drag keeps the file identity each row listed when the drag began. The dock's Trash compares them with the files at their paths in the payload's background read and refuses the drop when one changed, with the Trash's failure message naming the file; it checks once more off the main actor right before recycling. Folder and drive tiles check before a Shift move (copies are not checked), and drops on folder favorites move with the drag's identities. Each refusal refreshes the rows, so dragging again acts on the file as it is now.
- Background readers no longer map files. `FlixSafeFile` copies bytes with `pread` in 4 MB chunks, with a cap per use (pictures and PDFs for captions 64 MB, the sensitive scanner 60 MB, conversion pictures 100 MB, documents 25 MB), and reports a failed or short read as an error instead of crashing with `SIGBUS`. RTFD packages are read without mapping.
- Drop answers are scoped to the question kind (sensitive or older version), the item, and the file identity its row listed (`FlixDropApprovals`). **Use Newer** grants nothing and the new set is asked again at once, so a flagged newer version asks its sensitive question; a flagged older version asks both questions in turn.
- Word (`.docx`, `.doc`), OpenDocument, and RTFD files are no longer converted for uploads. Plain text and Markdown (laid out as written) and flat RTF still are; the RTF check now reads whole control words and also declines footnotes, shapes and text boxes, positioned frames, comments, and tracked changes, without mistaking Word's `\headery` for a header.
- Nothing in Flix Files touches the disk on the main actor any more except spelling checks: the sensitive guard queues from memory and resolves on its worker; thumbnails and file icons resolve in the background; the watcher resolves its folders on its own queue; Tidy, captions, Ask Robi, and conversions resolve off the main actor; dropped files are read on the file worker; folder names come from the path, with localized home folder names looked up in the background.
- MediaFire's file, folder, view, download, and key routes and its subdomains are never stored, and the other file shares gained their standard routes: Dropbox `/l`, `/request`, and direct links; Box `/v`, `/shared`, `/f`; pCloud public links; Drive downloads; published Google Docs; OneDrive redirects, embeds, downloads, and `?redeem=`; iCloud Mail Drop and shared albums; `mega.co.nz`.
- A download's page is verified against the full addresses as read, queries included, kept in memory only; the stored addresses stay cleaned.

#### Validation status

- `xcodebuild … build` and `… build-for-testing` with an isolated derived-data folder (`DD-R3`), every touched file recompiled: `** BUILD SUCCEEDED **` and `** TEST BUILD SUCCEEDED **`, no warnings in touched files.
- New and updated tests compile, **not run**: `FlixDropSafetyTests` (scoped approvals, Use Newer re-asking the sensitive question, both questions in turn, stale dragged files), `FlixSafeReadTests` (truncated after open, empty, folder, chunked reads, folder names from the path, the guard skipping protected spellings), `FlixConversionFidelityTests` and `FlixConversionAndSensitiveTests` (Word, OpenDocument, and RTFD never converted; RTF control words; an RTF footnote declined; Markdown as written), `FlixShareLinkDenylistTests` (file-share routes through the sanitizer), and `FlixLinkRulesTests` (download pages verified by their full address).
- The Trash and folder-tile refusals need a live drag and have no unit test beyond `FlixDraggedFiles`.
- The app was not launched.

#### Hands-on acceptance

- [ ] List `Invoice.pdf` in Flix Files, replace it in Finder with another file of the same name, then drag the old row onto the dock's Trash: the drag slides back, the dock says “Invoice.pdf” changed, and nothing is in the Trash. Drag it again: the new file is trashed.
- [ ] Do the same with Shift held onto a folder tile in the dock: nothing moves and the folder stack shows the message. Without Shift, the copy goes ahead.
- [ ] Mark the newer of two versions as sensitive (a `.pem` pair, or a passport scan v1/v2), drag the older one, and choose **Use Newer**: the sensitive question appears next.
- [ ] Drag a `.docx` onto a PDF-only upload form: no "Upload as PDF" label, and the Word file goes out. Drag an RTF with a footnote: likewise. Drag a Markdown file: the PDF shows the Markdown as written, links included.
- [ ] Open Flix Files while a network share with listed files is disconnecting: the dock and panel stay responsive, rows show type icons, and DOKK does not crash while captions or the sensitive guard read files from it.
- [ ] Save `https://www.mediafire.com/file/<key>/x.pdf/file` with **Save this page**: nothing is kept.

### Flix Pick (DEE-164)

Built on `codex/dee-163-flix-files` after the approved mockup `docs/mockups/flix-pick.html` (style Tuck, name Flix Pick, both ⌥-click and double-click open). A rail beside other apps' Open and Save pickers lists the files or folders the app most likely wants; click selects in the picker, ⌥-click and double-click also press its default button, and rows drag in. Architecture, routes, ranking, learning, and limits are in [FLIX.md](FLIX.md#flix-pick).

Save picker support was removed later in DEE-169; see [DEE-169 Flix Pick changes](#dee-169-flix-pick-changes).

#### Implemented

- Detection of `open-panel` and `save-panel` windows and sheets in the frontmost app with one `AXObserver` on `FlixAXThread`, no polling; DOKK's own pickers and apps under **Not in** are never observed. Nothing is read from any other window beyond its identifier and its children's roles.
- The routes: already there, listed row (`AXSelectedRows`), Go to Folder (⇧⌘G to the HID event tap, checked in the same block for the app's keyboard focus, the picker's focus, modifiers, and Secure Event Input; `PathTextField`, then the field's `AXConfirm`, the sheet's default button, or, last, Return with the same checks plus the focused field still holding the path; Escape never), and confirm (`OKButton`, in one block with the exact selection or listed folder, focus, and attachment checked right before the press).
- Ranking from the history, the app's declared document types, Threads, drag memory, and earlier picks; Save pickers list folders.
- Learning from the picker's close: Flix Pick's own confirm, a press on `OKButton`, or a double-click in the list counts; Cancel never does; keyboard closes are unknown. Stored in `memory.json` with drag memory, capped, cleared by **Forget**.
- The panel: non-activating, never key, Tuck rail that opens on hover, flips to the picker's left at the screen edge, follows the picker, the ⋯ menu (**Not in**, **Flix Pick Settings…**), Reduce Motion and Reduce Transparency paths, VoiceOver actions on every row.
- Settings → Flix Files → **Flix Pick**: the switch (on), the Accessibility note, and the hidden apps with **Show Again**.
- Analytics: `flix_pick_shown`, `flix_pick_used`, `flix_pick_picker_closed`, `flix_pick_disabled_for_app`, `flix_pick_expanded`, `flix_pick_settings_opened`, `flix_pick_no_candidates`, `flix_drag_memory_forgotten` (**Forget**), and `shows_flix_pick` and `flix_pick_excluded_app_count` in `setting_changed`; categories and counts only ([ANALYTICS.md](ANALYTICS.md#flix-files)).

#### Validation status

- `xcodebuild … build` and `… build-for-testing` (scheme DeeDock, Debug) with an isolated derived-data folder: `** BUILD SUCCEEDED **` and `** TEST BUILD SUCCEEDED **`, no warnings in Flix Pick or the files it touched.
- Two tests in `DeeDockTests/Flix/FlixPickTests.swift` compile, **not run**: the rail flipping to the picker's left at the screen edge, and earlier picks outranking a file opened a minute ago.
- Hands-on acceptance below passed on macOS 27 (Benn, 2026-11-21), except the line of setups no probe covered.
- Fixed during hands-on: reopening a picker with the pointer resting where the rail appears crashed DOKK (AppKit's "Update Constraints in Window" loop). Hover is now reported after the layout pass, the window moves only when its frame changes and never forces a display, and the hosting view sits in a plain container.

#### Hands-on acceptance

- [x] Pages, File › Open: the rail appears to the right of the picker within a moment, its top 8 points below the picker's top, with Pages documents only. Hover opens it with names, coloured reasons, places, and times; leaving closes it.
- [x] Click a row whose file is in the folder the picker shows: it is selected without anything flashing. Click one elsewhere: Go to Folder flashes and the file is selected. Pages stays in front, and typing goes to the picker.
- [x] ⌥-click and double-click a row: the file opens. Hold ⌥ for a while before letting go: nothing is typed until it is released.
- [x] Pages, File › Save (a sheet): folders are listed; click one and the picker goes there with the typed name kept; ⌥-click saves there.
- [x] Drag a row into the picker: it goes to the file.
- [x] Move the picker by its toolbar: the rail follows. Move it to the right screen edge and reopen it: the rail is on its left and opens away from it.
- [x] Open a file through Flix Pick twice, then reopen the picker: the row says **Picked here 2×** in green and moves up. Pick a file in the picker itself with the Open button: it is counted too. Cancel: nothing is counted. **Forget** in Settings clears the counts.
- [x] ⋯ › **Not in Pages**: the rail disappears and stays away in Pages; Settings lists Pages with **Show Again**, which brings it back.
- [x] Turn off Accessibility for DOKK: no rail anywhere, and the Settings card shows the note. Turn off Flix Pick or Flix Files: no rail.
- [x] A password field focused in another app's sheet (Secure Event Input): a click on a row says to drag instead.
- [x] Go to Folder: click a row in another folder and switch apps right after the click; nothing is typed into the new app. Check which of `AXConfirm`, the sheet's default button, and the guarded Return the macOS 27 Go to Folder sheet ends up using (in that order); with Return, edit the field or click elsewhere in the instant before it would be posted, and the sheet stays open with the path typed instead.
- [x] Open picker with ⌘-click selecting two files, ⌥-click one of them on the rail: only that file opens. Save picker on an empty folder, ⌥-click a folder row with the same name elsewhere: the picker goes there and Save is not pressed.
- [x] Save picker with the name field emptied, ⌥-click a folder, then Cancel: nothing is learned for that folder.
- [x] Switch away from the app with the picker open: the rail hides, and comes back when you return. Change the display arrangement: it hides.
- [x] Reduce Motion: the rail fades in and opens without a slide or spring. Reduce Transparency: a solid panel. VoiceOver: each row reads its name, reason, and place, and offers Select in Picker and Open (or Go There and Save Here).
- [x] DOKK's own Open panels (Settings → Add Folder…): no rail.
- [ ] Not yet covered by any probe: Chrome and Electron pickers, the column and icon views (a click should still go to the file; ⌥-click should not press Open), a picker on a second display or one with a negative origin, and a picker over a full-screen app.
- [x] With the debug menu's sending on: `flix_pick_shown`, `flix_pick_used` with `route` and `trigger`, and `flix_pick_picker_closed` with `outcome`, and no app name, path, or file name anywhere.

#### Polish pass

A visual and interaction pass over the panel and the Settings card, against the mockup's Tuck style. Detection, routes, ranking, learning, analytics, and what the settings mean are unchanged.

- Surface: the Flix glass with the mockup's 14-point corner and a shorter shadow. The header keeps the rows' columns, so the logo (now the mockup's glyph) is centred over the icons and the title starts where the names do.
- Motion (`FlixPickMotion`): the panel fades in over 0.22 s while it slides 12 points from the picker's side and grows from 98 %, and leaves with a 0.18 s fade. The rail springs open, and the text fades in 80 ms later; on closing the text fades first. With Reduce Motion the panel only fades and the rail changes width at once.
- Rows: the highlight follows the rail's width (a square around the icon when closed), hover and press fade in 0.12 s, a click flashes the row for 160 ms, and a dragged row dims. Reason colours are the mockup's, with darker orange, green, and purple in light appearance.
- Footer: three hints with the action words a level stronger ("Click **selects**", "⌥-click **opens**", "or drag it in"), also beside a Save picker. A long translation moves them closer, then drops the last one. New strings: `flixPickHintClickSelects`, `flixPickHintClickGoesThere`, `flixPickHintOptionOpens`, `flixPickHintOptionSaves`, `flixPickHintDrag`; they replace `flixPickHintOpen` and `flixPickHintSave`.
- Settings: the switch is titled **Show Flix Pick** (`flixSettingsPickShow`) under the **Flix Pick** heading, the Accessibility note is the shared status row, and hidden apps sit on the page's row grid.
- Previews: closed, open (dark and light), Save in German, nothing fits, a row at work with the footer note, Reduce Transparency, and left of the picker. Their read policy now refuses the sample paths, so folders show folder icons.

Validation: `xcodebuild -scheme DeeDock -configuration Debug -derivedDataPath <isolated folder> build` ended with `** BUILD SUCCEEDED **`, with no warnings in the files touched. No tests were run and the app was not launched. The views were drawn off screen from the debug build with the preview data (both appearances, English and German, solid surface) to check layout, alignment, colours, and truncation. That does not show Liquid Glass, any animation, or hover.

- [x] Closed rail: the logo and the icons share one centre line; nothing of the text shows through.
- [x] Hover: the rail springs open with a slight settle, the text follows a moment later, and the hovered row's highlight grows with the rail. Leave: the text goes first, then the rail closes; nothing jumps when the window narrows.
- [x] A picker opening: the rail slides in from the picker's side (from the right when it sits on the picker's left) and fades; a picker closing: it fades away.
- [x] Click a row: it dips and tints for a moment, and stays tinted while Go to Folder runs. Drag a row: it dims until the drag ends.
- [x] Light and dark appearance over a bright and a dark window: names, reasons, and the footer stay readable on the glass.
- [x] Reduce Motion: no slide, spring, or dip; the width changes at once and the text fades. Reduce Transparency: a solid body with the same corner and hairline.
- [x] German: the footer shows all three hints beside an Open picker without clipping.
- [x] Settings → Flix Files → **Flix Pick**: the card lines up with its neighbours, in both appearances.
