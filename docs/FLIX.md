# Flix Pick

Flix Pick (DEE-164) is a slim rail beside another app's Open picker that lists the files that app most likely wants, and only when it has a confident reason to. Save pickers are left alone since DEE-169. The approved design is [`mockups/flix-pick.html`](mockups/flix-pick.html), style **Tuck**. How it behaves for a person is in the [guide](GUIDE.md#flix-pick).

Flix Pick began as part of **Flix Files** (DEE-163), an activity stream of recent files with its own dock tile, panel, menu bar item, and ⌃⌥⌘F shortcut. Flix Files was removed: analytics showed nobody browsed it. Flix Pick stays, and so does the background pipeline it ranks from: the recent-files history, its sources, Threads, the file analysis, the sensitive file guard, and what was picked before. Everything that only served the panel is gone: the tile, panel, menu bar item, shortcut, search, Smart Filters, Favorites, Tidy, the morning card, More like this, Ask Robi, Fits this window, upload conversion, web links, version families, and folder suggestions. The release notes and the mockups under `docs/mockups/` still describe Flix Files as it shipped.

## How it is built

Everything lives in `DeeDock/Flix/`, one responsibility per file.

| Folder | What it holds |
| --- | --- |
| `Coordination/` | `FlixCoordinator` (owned by `DockCoordinator`): lifecycle, the sources, the sensitive guard, and Flix Pick |
| `Pick/` | Flix Pick: `FlixPickCoordinator`, `Accessibility/` (picker detection on `FlixAXThread`, the picker's controls, the routes into it, keystrokes, the ⌃1–⌃5 tap), `Ranking/` (document types, candidates, scoring), `Learning/` (picks, how a picker closed, and where the chosen file stood), `Panel/` (placement, window, state), `Views/` |
| `History/` | `FlixHistoryDocument` (the merge rules), `FlixHistory` (the observable store), `FlixJSONFile` (debounced atomic writes off the main actor), `FlixStorageLocation` |
| `Sources/` | `FlixSpotlightSource`, `FlixFolderWatcher` (FSEvents), `FlixNoiseRules`, `FlixReadPolicy`, `FlixSafeFile` (policy-checked, link-free opens for background reads) |
| `Models/` | `FlixItem` and `FlixActivityEvent`, `FlixActivity`, `FlixItemKind`, `FlixLink` (decoding old rows only), `FlixAppCategory` (analytics), `FlixFolderNames`, `FlixPaths` |
| `Intelligence/` | `FlixIntelligence` (threads, the guard's verdicts, picks), the provider protocols and values, `FlixEngineMonitor`; `Threads/`, `Annotations/` (the file analysis and its cache), `Sensitive/` (rules, scanner, guard), `DragMemory/` (picks and old drop counts), `Shared/` (Lookout vectors, Apple Intelligence calls, bounded file reading, task routing) |
| `Drag/` | `FlixDragSession`: a plain file drag, used when a row is dragged into a picker |
| `Analytics/` | `FlixAnalyticsMapping`: folders, settings, and the person properties reduced to tokens and counts |
| `Views/Shared/` | What Flix Pick's views share: `FlixPanelGlass`, `FlixStyle`, `FlixMotion`, `FlixHover`, `FlixThumbnailView`, `FlixIconProvider`, `FlixRelativeTime` |
| `Settings/` | `FlixSettings`, its repository and store, and the Settings page's cards |

## The history it ranks from

`FlixHistory` is DOKK's own record of recent files; Spotlight and the folder watcher only feed it. Every source produces `FlixActivityEvent`s, which `FlixHistoryDocument.record(_:)` merges:

- One item per standardized path. A newer event changes the item's activity and moves it to the top; an older one only fills in missing details. Identity and first-seen date survive, so the sensitive guard's verdicts stay attached.
- When two sources report the same moment, a download beats "new", which beats "saved".
- **Clear History…** keeps one date, `clearedAt`, saved with the history: no source event dated at or before it is recorded. Spotlight replays the last 30 days at every launch, so without it cleared items would come back.
- At most 5,000 items, oldest first. Noise is capped separately at 200, so a build folder cannot push real activity out.
- A finished download replaces its partial entry (`Report.pdf.crdownload` → `Report.pdf`).
- `record(batch:)` merges a whole batch (Spotlight's gather and updates, the watcher's coalesced batches) by key and then sorts and enforces the caps once, with the same results as merging the events one by one (`FlixHistoryBatchTests`).

Histories written by Flix Files keep working. Their flagged items still never age out and their removal tombstones still keep a removed file away until it has newer activity; nothing flags or removes items any more. App and web page rows still decode and Flix Pick skips them. The file identities Flix Files recorded per row are ignored when decoding, and download pages and hosts it stored stay on their rows unread. Apps are no longer recorded, and no source reads a download's page any more.

The history is `history.json` in `~/Library/Application Support/DDock/Flix/` (`Flix-dev/` for a development build, the split Lookout makes). Writes coalesce for 0.8 seconds and run on a utility queue; quit flushes them. An unreadable file is moved aside as `history.unreadable-<time>.json` and the history starts fresh.

### Sources

- **Opened** (`FlixSpotlightSource`): a live `NSMetadataQuery` on `kMDItemLastUsedDate` over the last 30 days, folders included and app bundles left out. The first gather seeds the newest 300; updates report only what changed. Everything comes from Spotlight's attributes (path, name, type, size, `kMDItemIsScreenCapture`), so it never reads a file.
- **New, saved, downloaded** (`FlixFolderWatcher`): one FSEvents stream with file-level events over the watched folders DOKK may read. Events coalesce per path for 1.2 seconds. A file born in the last five minutes is a download when it carries `kMDItemWhereFroms` or sits in Downloads, otherwise new; an older file that changed is saved. Hidden files, package internals, partial downloads, noise, and symbolic links are skipped; every event path is checked against the read policy again before it is read, resource values describe the item itself, and extended attributes are read with `XATTR_NOFOLLOW`, so nothing the watcher reads follows a link.

`FlixCoordinator.receive` drops folder events while **Folders** is off and every app event, then merges the rest.

### Folder access

`FlixReadPolicy` decides what may be touched on disk. Desktop, Documents, Downloads, iCloud Drive, cloud storage folders, and other volumes are protected (`LookoutFolderChoice.needsPrompt`): reading one makes macOS show its Files and Folders prompt. A protected path is readable only inside a watched folder you allowed with **Allow…** in Settings, or inside a folder Lookout's setup already read with your permission, since macOS grants per app. Thumbnails, file icons, the watcher, the analysis, the sensitive guard, and Flix Pick's existence checks consult the policy; otherwise rows draw the type's icon. No background work can cause a prompt.

On the main actor only a path's spelling is checked (`FlixReadPolicy.spellingIsReadable`), which never touches the disk: the full check walks every component with `lstat`, and one `lstat` on a share that went away can wait for seconds. `canRead` follows symbolic links the way `realpath` does, but checks each destination's spelling before touching anything under it, so `~/Projects/docs → ~/Documents` is as unreadable as `~/Documents`. Protected folders compare without regard to letter case or Unicode normalization (`FlixPaths.folded`). Background reads re-validate at the point of use: `FlixSafeFile` resolves the path again, opens it with `O_NOFOLLOW_ANY`, refuses FIFOs and devices, checks the descriptor's real path, and copies bytes with `pread` in 4 MB chunks (never mapped, so a disconnecting share cannot crash DOKK), with a cap per use.

## Background intelligence

`FlixCoordinator.installSmartProviders(lookout:)` (`Intelligence/FlixCoordinator+SmartProviders.swift`), called by `DockCoordinator.configureFlix()` before `flix.start()`, installs three providers on `FlixIntelligence`: the analysis, Threads, and pick memory. They share one `FlixSmartServices` (Lookout's vectors and the analysis cache). `FlixIntelligence.historyChanged(items:)` coalesces history changes into one pass every two seconds: the analysis queues what needs reading, then Threads regroup.

### Threads

`FlixThreadProvider` clusters the last seven days (files and folders, no apps, links, or noise; at most 300 items) off the main actor. Two items link within 72 hours when their Lookout vectors are related (`FlixSemanticScoring`: cosine 0.72 for text, 0.82 for pictures, first guesses) or their names share a distinctive word, or within 12 hours when they share a working folder that is not a catch-all one (home, Desktop, Documents, Downloads, Pictures, Movies, Music, iCloud Drive). Connected groups of three or more are threads; at most eight, 40 members each.

A cluster keeps the previous thread it overlaps most when they share at least a third of their members; otherwise it is named after its oldest member, which keeps its identifier stable. Threads are saved in `threads.json`. Names start as the most common working folder or shared word; the provider's worker then asks Apple Intelligence for a name, emoji, and summary from member names, captions, and folders, one thread at a time. Threads that still share a name are shown as one. Threads hidden in Flix Files' sidebar stay hidden. Flix Pick names a thread on a row ("Part of …") when the file belongs to the same thread as the last file picked in that app, and only while that pick is at most 14 days old.

### The file analysis

`FlixAnalysisProvider` keeps `analysis.json` current while **Read new files on this Mac** is on: a caption for files whose names say nothing (`FlixFileNaming.isCryptic`: screenshots, camera names, `document (3)`, hashes) and, for documents a person reads, Apple Intelligence's reading of what they are (`FlixDocumentKind`). Thread names use the captions; the sensitive guard uses the kind. Each pass stamps the newest 400 files (modification date and size) and queues those without a current analysis, at most 40, newest first; its own worker reads one file at a time, only where the read policy allows (`FlixContentReader`: the first PDF pages, bounded text, Office and RTF documents through AppKit's importers, never HTML, a downscaled picture). The analyzer (`FlixFileAnalyzer`) still computes a better name and key facts as Flix Files did, so the cached records and the model call stay unchanged; nothing shows them. Records are invalidated by the stamp, at most 3,000 kept; a failed model call is retried after a day.

### Sensitive file guard

`FlixSensitiveGuard` checks files once, in the background, while **Sensitive file guard** is on, and Flix Pick never suggests a file it flagged, neither from the history nor from earlier picks (`verdict(forPath:)`). Every history change queues new files, newest first, at most 300 per pass; one worker task reads one file at a time at utility priority, through `FlixSafeFile`, so the guard never makes macOS ask. Verdicts are cached by path and modification date in `sensitive.json`. `FlixSensitiveScanner` stops at the first verdict: the name (`.pem`, `.key`, `.p12`, `.kdbx`, `id_rsa`, `.env`, "passwords"…); text (plain text, a PDF's first three pages, RTF and Word documents); Vision text recognition on pictures and scanned PDFs; and, for a picture with text no rule matched, Apple Intelligence's look at it (12 seconds at most, not sent to AI observability). `FlixSensitiveRules` holds the text rules: ID machine-readable zones and ID words, a valid IBAN, bank words, a Luhn-valid card number, and key markers. Once the analysis read a document, its kind settles the verdict (an invoice is not flagged for the account it prints). Paths marked **Not Sensitive** in Flix Files stay cleared.

### Pick memory

`FlixDragMemoryProvider` keeps `memory.json`: Flix Pick's picks by app and path, and the drops by file kind and app that Flix Files' panel counted (nothing adds to those any more). Open counts and tips Flix Files kept there are dropped at the next save. **Remember what I pick** gates reading and writing; **Forget** empties the file.

### Engines

- **Lookout** (`FlixSemanticIndex`) answers only while it runs (set up, on, started), through `LookoutEngine.storedVectors(forPaths:)`, which reads each file's averaged vector from the index without loading the in-memory vectors. Without Lookout, Threads group by time, folder, and name words.
- **Apple Intelligence** (`FlixLanguageModel`): a fresh session per call, guided generation into a `@Generable` type, greedy sampling, a timeout, silent failure. Without it, threads keep folder or word names, no captions are written, and the sensitive guard's rules decide alone.
- **Tasks and routing** (`FlixAITask`, `FlixAIRouting`): every model call names its task: `threadName`, `documentReading`, `pictureCaption`, and `pictureSensitiveCheck`. All are cheap background tasks, so by `FlixAIRouting.mayUseCloud` none may ever be sent to a cloud model.

## How Flix Pick works

Flix Pick (DEE-164) is a slim rail beside another app's Open picker that lists the files the app most likely wants. The approved design is [`mockups/flix-pick.html`](mockups/flix-pick.html), style **Tuck**: a 58-point rail of icons, 8 points beside the picker and 8 below its top, that springs open to 272 points on hover. Click selects in the picker, ⌥-click, double-click, and ⌃1–⌃5 also press its default button, and a row can be dragged in.

DEE-169 narrowed it. Beside Save pickers PostHog counted 44 showings in 30 days and no use, so Save support is gone. In Open pickers, 50 of 67 known picks were files the rail did not list, and a row that is there only for being recent repeats the picker's own Recents. So the rail now appears only for files it has a reason to suggest (see [Ranking](#ranking)), and every followed picker reports where the chosen file stood. How it behaves for a person is in the [guide](GUIDE.md#flix-pick).

### Detection

`FlixPickObserver` follows the frontmost app (NSWorkspace activation, a 120 ms settle) and moves one `FlixPickSession` to it on `FlixAXThread`. The session's `AXObserver` listens on the app element for window created, focused window changed, main window changed, and `AXSheetCreated`; each burst is coalesced for a few milliseconds and the focused window is checked: a picker is a window (subrole `AXDialog`) or an `AXSheet` child whose `AXIdentifier` is exactly `open-panel`, in the app's own process even when it is sandboxed. A `save-panel` window or sheet is not a picker to Flix Pick, and nothing in it is read. While a picker has focus the session adds destroyed, moved, and resized on the picker (and on its window for a sheet), selected rows changed on the picker and its list, and focused element changed on the app, which notices a sheet that closed without being destroyed. Nothing polls. The main actor hears about it through `FlixPickEvent` values in order (`DispatchQueue.main`); the elements never leave the thread. DOKK's own process and the apps listed under **Not in** are never observed.

Inside the picker, `FlixPickAX.controls(in:)` finds `OKButton`, `CancelButton`, `ListView` (the list view's `AXOutline`), and `ColumnView` (`AXBrowser`) by identifier, walking at most 400 container elements and never into lists, tables, browsers, or rows. A file row is an `AXTextField` whose `AXURL` is the file's URL. Every identifier is looked up; a missing one leaves its route out.

### Routes into the picker

`FlixPickRouter` tries, cheapest first:

1. **Already there**: exactly that file is selected (a multiple selection never counts).
2. **Listed row** (pickers with a list view): when the first row shows the file's folder, the rows (at most 300, within 0.8 s) are matched by `AXURL` and the list's `AXSelectedRows` is replaced by that one row, then read back. Measured at about 70 ms, nothing on screen.
3. **Go to Folder**: ⇧⌘G opens the sheet, and Return is used only as the last way to send it on. It waits up to two seconds for every modifier to be released (the ⌥ of an ⌥-click would make it ⌥⇧⌘G); then, in one block on the Accessibility thread, it checks that the picker exists and is the focused window or its sheet, and last, with nothing read after them, that the session is still attached to the app the action started in, that app has keyboard focus (its own application element's `AXFrontmost`, which carries the messaging timeout; the generation is checked again after that lookup), no modifier is held, and Secure Event Input is off, and posts to the HID event tap (`CGEventSource(stateID: .hidSystemState)`; posting to the app's process does not work). It then waits up to 1.2 s for the focused element to be this picker's `PathTextField`, sets its `AXValue` to the full path, and sends the sheet on, in this order: the field's `AXConfirm` when it offers one, else the Go to Folder sheet's `AXDefaultButton` when that sheet is not the picker and the button is not `OKButton`, else Return (the probe's route, which worked every time on macOS 27). The way is chosen first; then, whichever it is, the same final checks run in the same block right before it, with nothing else read in between: the picker is focused, the app's focused element is still this picker's `PathTextField` and its value is exactly the path, the attachment generation is unchanged, and the app has keyboard focus (for Return also no modifier held and Secure Event Input off). When any check fails, the sheet stays open with the path typed, for the person to send on. When the sheet does not close (the path is gone), it is dismissed with the field's `AXCancel` or the sheet's `AXCancelButton` (never `CancelButton`, never Escape), or left open when neither exists. For a file path macOS selects the file. 0.1–0.4 s; the sheet flashes.
4. **Confirm** (⌥-click, double-click, ⌃1–⌃5, or a double-click that arrives while the click's jump runs): the router waits up to 800 ms for the picker to show exactly that file selected, then one Accessibility block finds the controls and reads whether `OKButton` is enabled, and only after that, with nothing else read in between, makes the final checks: the picker focused, exactly that one file selected, the attachment generation unchanged (checked again after the keyboard-focus lookup), and the app holding keyboard focus. The very last read, right before `AXPress`, is the selected rows again, which must still be that same single row element, so a ⌘-click in between cannot add a second file. A picker without a list view (column or icon view) is moved to but never confirmed.

Every Accessibility call carries a 0.25 s messaging timeout, set on each element before it is queried, and each walk (finding the picker among a window's sheets, the controls, the rows, a row's cells, a field's ancestors) also has a deadline, so a picker on a stalled network folder cannot hold the shared thread for long.

The picker closing cancels the running action. A drag uses `FlixDragSession` with the row's file; a drop inside the picker's frame counts as used.

### Keys

⌃1 to ⌃5 put row 1 to 5 into the picker and press Open, the same action as an ⌥-click (trigger `keyboard`). Each row of the open rail shows its key as a small "⌃1" cap under its time. The picker's app keeps keyboard focus the whole time, so `FlixPickHotkeys` reads the keys with an active `CGEvent` tap on the login session (`.cgSessionEventTap`, inserted at the head, key-down events only), on the main run loop. The tap exists only while the rail is on screen beside an Open picker: `FlixPickCoordinator.show` starts it, and hiding, the picker closing, and the session ending stop it.

- The keys match by position (`kVK_ANSI_1` to `kVK_ANSI_5`, the number row on every layout) with ⌃ and no other modifier.
- A key is swallowed only when its row exists, so ⌃3 with two rows reaches the picker. Autorepeats of a matching key are swallowed without acting again.
- Every other key passes on unchanged. The tap reads only each key-down's key code, modifier flags, and autorepeat flag, and stores or reports none of them.
- Secure Event Input (a password field) keeps keys from every tap, so nothing happens then.
- The tap needs Accessibility, which Flix Pick needs anyway; without it `CGEvent.tapCreate` fails and the keys pass through. When macOS disables the tap for a slow callback, it turns itself back on.

⌘-digits were ruled out because they switch the picker's view, ⌥-digits because they type characters into its search field, and bare digits because the picker jumps to files by name as you type.

### Ranking

`FlixPickCandidates.suggestions(for:limit:)` builds the candidates from the [history](#the-history-it-ranks-from) (the newest 800 rows), drag memory, Threads, and earlier picks; `FlixPickRanker` scores them. Candidates are files whose type fits the app (`FlixPickDocumentTypes`: `CFBundleDocumentTypes` with role Viewer or Editor, `LSItemContentTypes` or `CFBundleTypeExtensions`, and the app's imported and exported type declarations; a catch-all or no declaration lists any file; folders only when the app declares them), plus files picked there before that the history no longer lists. The picker itself cannot help: `AXEnabled` is true even for the rows it greys out. Folders picked in Save pickers before DEE-169 stay in pick memory but are skipped. Links, apps, noise, and files the sensitive guard flagged are never suggested; earlier picks are filtered by the same standardized paths and by the sensitive guard's cached verdict for the path itself (`FlixSensitiveGuard.verdict(forPath:)`), so a flagged file picked before cannot come back through them, even after its history row was removed.

Scores add up: picked here (30 + 10 per pick up to six, plus up to 10 decaying over two weeks), part of the same Thread as this app's latest pick (22, only while that pick is at most 14 days old, `FlixPickCandidates.threadFreshness`), new in the last two days (14 to 22), kinds dragged to this app from Flix Files' panel, counted before it was removed (8 + 2 per drop up to five; nothing adds to these counts any more), and recency (20, halving roughly every two days). The weights are first guesses.

Only a confident candidate can become a row. `FlixPickSignals.isConfident` holds when the file was picked in this app before (`pickedCount > 0`) or shares a Thread with this app's latest pick (`threadName != nil`). Recency, a fresh download, drag memory, and a fitting type never put the rail on screen by themselves: the picker's Recents already lists those files, and a rail that keeps showing them teaches people to skip it.

`suggestions` returns `FlixPickSuggestions`:

- `rows`: the best confident candidates, highest score first. The coordinator asks for ten, drops files that are gone where the read policy lets DOKK look (others are kept rather than read), and shows the best five.
- `ranked`: the best ten candidates by score, confident or not, as standardized paths. They are never shown; they are there to measure what the gate held back (see [Learning what was picked](#learning-what-was-picked)).

The largest part of a row's score names its reason line. A confident row's picked part (more than 40) or Thread part (22) is never beaten by new (at most 22, and a tie goes to the Thread), drag memory (at most 18), or recency (at most 20), so a shown row is learned green or context purple. When `rows` is empty no panel appears, but the picker is still followed, so a pick there is learned and measured.

### Learning what was picked

macOS reports no button press, and the picker is gone when its destruction is reported, so `FlixPickClosing` counts only what it can tell for sure. A global mouse-down monitor (location and click count only, never keys) runs while an Open picker is followed, whether the rail shows or not, matched against the frames of `OKButton`, `CancelButton`, and the list, which the session reads at discovery and on resize and shifts on a move. A press on `CancelButton` within 1.5 seconds of the close, and after any confirm of Flix Pick's own, is a cancel and wins. Flix Pick's own press of the default button (⌥-click, double-click, ⌃1–⌃5) counts its file only with positive proof that it closed the picker: the Accessibility thread takes the press time right after `AXPress` succeeds, and the picker's destruction (`kAXUIElementDestroyedNotification`, or an "invalid element" answer, never a timeout) must come within 0.6 seconds of that time, with no sheet appearing in the app in between (a "Replace?" prompt). The session puts that press time on the close event; the coordinator credits the press only when it matches the press its action reported, and a close reported before the action reported waits for it, so neither order loses or invents a pick. A close within 1.5 seconds of a press on `OKButton`, or of a double-click in the picker's list, counts the last selected file, only when exactly one is selected. Anything else, including Return and Escape in the picker, is unknown and learns nothing, so a cancel is never counted and a keyboard confirm of the picker's own is missed. A ⌃1–⌃5 confirm goes through Flix Pick's own press, so it is credited like an ⌥-click. Picks are stored per bundle identifier and path in `FlixDragMemory.picks` (`memory.json`), at most 40 paths per app and 60 apps, the least recent going first; only while **Remember what I pick** is on, and **Forget** clears them. A picked file found gone is forgotten.

Every Open picker Flix Pick followed reports one `flix_pick_picker_closed` when it closes, shown or not: the outcome, whether the rail showed, and where the chosen file stood. `FlixPickStanding` (`Learning/FlixPickStanding.swift`, pure) works that out from the chosen path, the shown rows, and `ranked`: `row` (with its place among the rows), `candidate` (among the best ten but not shown, either held back by the gate or below the rows, with its place there), `history` (in Flix's history but not among the best ten), `untracked` (not in the history), or `none` (no known choice). A chosen row the person picked elsewhere means the rail was overlooked; a `candidate` means the gate is too strict; `history` or `untracked` mean the ranking or the history is missing the file. Only the ranks and the source leave the Mac, never the file. A picker with no confident row also sends `flix_pick_no_candidates` once, with `reason`: `no_candidates` when nothing fit at all, `not_confident` when candidates existed but none was confident. The events are in [`ANALYTICS.md`](ANALYTICS.md#flix-pick).

### Panel

`FlixPickPanelController` owns a borderless non-activating `NSPanel` that refuses key and main, at floating level, on every Space and beside full-screen apps, never hidden on deactivate. A click in it leaves the app frontmost and its picker focused. Placement is pure (`FlixPickPlacement`): Accessibility frames are converted with `appKitY = primaryMaxY − axY − height`; the side is chosen with the open width, so it flips to the left of the picker when the open rail would leave the visible frame of the picker's display, and it is pushed up above the Dock. The window always matches the body: opening widens the window first (the edge next to the picker stays put) and then springs the body open; closing springs it shut and then narrows the window. Content is laid out at the open width and clipped, so nothing reflows; the text fades in after the width starts to grow and out just before it shrinks. The header keeps the rows' columns: the logo is centred over the icons, which is all the closed rail shows, and the title starts where the file names do (`FlixPickStyle`). A row's highlight is as wide as the rail shows, a click flashes it for 160 ms, it stays tinted while its action runs, and it dims while it is dragged. The timings are in `FlixPickMotion`; every animation starts from a state change, none from pointer moves. Hit testing ignores the shadow margin. The rail closes 280 ms after the pointer leaves, unless the ⋯ menu, a drag, an action, or a footer note keeps it open. With Reduce Motion the panel only fades, the rail changes width at once, and rows do not scale when pressed; Reduce Transparency draws the solid surface (`FlixPanelGlass`, here with a 14-point corner and a shorter shadow). It hides when the picker closes or loses focus, its app moves to the back, the displays change, or the Mac sleeps; after a display change it stays hidden for that picker.

### Limits and what was not exercised

- The identifiers (`open-panel`, `OKButton`, `CancelButton`, `ListView`, `ColumnView`, `PathTextField`) are macOS's private structure, proven by two probes on macOS 27. Another macOS version may change them; Flix Pick then finds nothing or falls back to dragging.
- Not exercised: pickers in Chrome and Electron apps, row selection in column and icon view (Go to Folder is used, and confirming is skipped), multiple displays and displays with negative origins, full-screen apps, and Spaces. The rest passed hands-on acceptance on macOS 27 (2026-11-21). DEE-169's gate, keys, and measurement have not been exercised hands-on yet ([ACCEPTANCE.md](ACCEPTANCE.md#dee-169-flix-pick-changes)).
- Return and Escape in the picker are not learned.
- ⌃1–⌃5 do nothing while Secure Event Input is on.
- Context from the window behind the picker (the document it belongs to) is not read: that would mean reading a window that is not a picker. The purple reason comes from [Threads](#threads) instead.
- A file in a protected folder DOKK may not read is never checked for existence, so a deleted one can still be listed; Go to Folder then fails and the footer says to drag instead.

## Settings

**Settings → Flix Pick** is its own section under Features, like Lookout and Plugins (its identifier is still `flix`):

- **Show Flix Pick**, with what it does, a note while DOKK lacks Accessibility permission (Settings never asks for it), and the apps hidden with **Not in**, each with **Show Again**. The switch writes Flix Files' old master switch (`FlixSettings.isEnabled`) and `showsFlixPick` together (`FlixSettingsStore.pickIsOn`): it reads on only while both are, so someone who had turned Flix Files off finds Flix Pick off until they turn it on here. Off stops every source and observer and cancels every background pass; the caches stay.
- **What it learns from**: Files you open, New, saved, and downloaded files, Folders ("For apps that open folders, such as code editors."), and the watched folders with their access and **Allow…**.
- **✦ What powers it**: Lookout and Apple Intelligence status, kept current by `FlixEngineMonitor` through Observation, without polling. **Helpers**: Read new files on this Mac (the analysis), Group activity into Threads, Sensitive file guard, Hide noise, and Remember what I pick with **Forget**.
- **History**: the item count and **Clear History…**; the files stay, and nothing from before the clear comes back.

Settings are JSON under `flix.settings.v1`, Flix Files' key. Missing keys decode to their defaults, and the keys Flix Files saved for its tile, menu bar item, shortcut, open and drag behaviour, web links, window suggestions, apps, and folder suggestions are ignored and dropped at the next save.

## What is kept on the Mac

Everything stays in `~/Library/Application Support/DDock/Flix/`:

| File | What it holds |
| --- | --- |
| `history.json` | Recent files and folders: path, name, kind, last activity, its date, type, and size |
| `analysis.json` | Per path: the stamp, a caption, the document's kind, a suggested name, and key facts |
| `threads.json` | Thread names, emoji, summaries, and member identifiers |
| `sensitive.json` | Per path: the guard's verdict and its stamp, and the paths marked Not Sensitive |
| `memory.json` | Picks per app and path, and the old drop counts per file kind and app |

Flix Files' own files are left where they are and nothing reads them: `library.json` (Favorites and Smart Filters) and `links.json` (link relations) in the same folder, site icons under DOKK's Caches folder, and the morning card's last day in DOKK's defaults (`flix.morning.lastShownDay`). Converted upload copies lived in the temporary folder (`DOKK Flix Conversions`) and were removed at every launch and quit; a copy left behind by a crash now stays until macOS clears the temporary folder. None of these grows any more.

## Privacy

- The history and everything learned stay on the Mac, in DOKK's Application Support folder. Nothing Flix Pick does sends anything off the Mac: the analysis, Threads, and the sensitive guard use Apple Intelligence on the Mac and Lookout's local index.
- Spotlight metadata needs no permission. Protected folders are read only after you allow them, from a button you press.
- Flix Pick reads only windows and sheets whose `AXIdentifier` is `open-panel`; to find one it looks only at the focused window's identifier and its direct children's roles. Save pickers are not read. While an Open picker is followed, a mouse-down monitor sees the location and click count only, never keys. While the rail shows, the ⌃1–⌃5 tap sees each key-down's key code and modifiers, acts only on ⌃1–⌃5, and passes every other key on untouched; no key is stored or reported. It never asks for Accessibility.
- Every Flix model call reports metadata only to AI observability (`AIObservability.capture(…, includesContent: false)`): span name, model, latency, token counts, and a closed error code. Prompts, file names, file contents, and answers are never captured.
- Analytics count feature use without names, paths, URLs, app names, bundle identifiers, or window titles. Apps reach analytics as categories only (see [Analytics](#analytics)).

## Analytics

PostHog only, through DOKK's typed `AnalyticsEvent`. The events, counters, and person properties are listed in [`ANALYTICS.md`](ANALYTICS.md#flix-pick); the vocabulary lives in `DeeDock/Analytics/Events/AnalyticsFlixEventTypes.swift`, and the reductions in `Flix/Analytics/FlixAnalyticsMapping.swift`.

- **Flix Pick's events** (`flix_pick_*`) report the picker kind, the app's category (`FlixAppCategory`: Launch Services' web and mail handlers, then `LSApplicationCategoryType`), ranks, routes, and outcomes, never a file, a folder, or an app.
- **Settings.** `FlixSettingsStore` reports every change as `setting_changed` with `area = flix`, from `FlixSettings.analyticsProperties`: the reflected model with the watched folders and hidden apps as `watched_folder_count` and `flix_pick_excluded_app_count`.
- **Counters** in `usage_summary` count what the sources recorded, the noise among it, captions written, analysis cache hits, and failed model calls.
- **Person properties**: `flix_enabled` (the master switch) and `flix_history_count`.

## Known limitations

- Picks are learned only from mouse presses and Flix Pick's own presses, ⌃1–⌃5 included (see [Learning what was picked](#learning-what-was-picked)); Return in the picker is missed.
- The analysis and the sensitive guard read only files in folders DOKK may read (allowed watched folders and Lookout's folders). A file the guard cannot read is never flagged; one over 60 MB is not checked.
- A folder granted once and later reset with `tccutil` still counts as allowed, so the watcher could then make macOS ask again. Remove and re-add the folder to reset what DOKK remembers.
- Items moved or renamed outside DOKK keep their old path until Spotlight or the watcher reports the new one.
- The thresholds and prompts are first guesses, untuned.
