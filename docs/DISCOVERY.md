# DDock Discovery

Discovery suggests unused capabilities using local signals. **Settings → Features → DDock Discovery → Suggest useful features** disables the engine and closes its callout immediately. Discovery defaults to on.

## Catalog and scheduling

`DiscoveryProposal.catalog` owns each recipe's signal, threshold, calm interval, localized copy, callout symbol, destination, and snooze interval. Six recipes ship, all launch announcements:

- A launch announcement for the Notification Feed. Discovery records one `launched` signal when it starts, and the tip becomes eligible 60 seconds later. The first launch of a version with the feed therefore shows it once the native gates allow. **Tomorrow** and the timeout snooze it for 24 hours, and its launch signal is spent for that process, so it returns on the first launch after the snooze ends. Each tip counts its signal on its own, so the launch tips queued behind it keep theirs and can still show in that process. Turning the feed on anywhere, including before the tip appears, records use and suppresses it for good. **Don't show again** does the same. The tip is not limited to updates: a new install sees it after onboarding, because onboarding windows block Discovery.
- A launch announcement for DOKK Islands (DEE-85), eligible 90 seconds after launch so it queues behind the feed's tip. **Turn On** enables islands in the shared settings and needs no permission. Islands already on, anywhere, record use and suppress it; **Don't show again** does the same.
- A launch announcement for Robi on the focused window, eligible 120 seconds after launch. **Turn On** enables Robi; without Accessibility it opens Robi's settings.
- A launch announcement for Radar (DEE-159; `harbor` in code and analytics), eligible 150 seconds after launch, so it queues behind Robi. It says that Shift-Command-Space now opens Radar and that Radar replaces Find a Window. **Open Radar** opens it at once and needs no permission. Opening Radar any other way, by either shortcut, the menu, or the tile, records use and suppresses the tip, and so does starting with Radar's shortcuts turned off or turning them off later. Radar use from before this tip shipped was never recorded, so people who already used Radar see it once. The tip names Shift-Command-Space even when another app holds that shortcut; the button still opens Radar.
- A launch announcement for Flix Files (DEE-163), eligible 180 seconds after launch, so it queues behind Radar. Flix Files is on by default, so the tip only points at it: **Open Flix Files** opens the panel above the tile, or at the pointer when no tile shows, and needs no permission. Opening Flix Files any other way records use and suppresses the tip, and so does starting with Flix Files turned off.
- A launch announcement for grouped tile menus (DEE-167), eligible 210 seconds after launch, so it queues behind Flix Files. It tells people who updated from a version with the flat app menu where Pin, Move, Islands, and Fuse went, and that **Settings → General → Tile Menus** brings the old list back. **Got It** only closes the tip, and records use so it never returns. A new install never sees it: when the coordinator is created on a Mac with no settings, display profiles, or tour record (`AnalyticsConsentStore.hasEarlierLaunch`), start-up records use before Discovery starts. Starting with **Group tile menu items** off, or turning it off later, records use as well.

The queue is FIFO and deduplicated by proposal ID. `advance` presents the first entry that is past its snooze and whose calm interval has elapsed. A snoozed entry stays in the queue and becomes eligible again when the snooze ends. The first presentation can happen as soon as its calm window and native gates permit it. Each actual presentation starts a 69-second cadence. An advance that shows nothing leaves that cadence where it is. Presentation time restarts the cadence, so a late timer keeps the 69-second minimum and does not release a catch-up burst. These intervals are lower bounds, subject to main-run-loop delivery.

There is one panel globally, with caps of two presentations per process session and three per local calendar day. Daily counts and the most recent presentation time persist across launches. The queue and each tip's signal counts do not persist. Disabling Discovery clears pending signals and the queue while retaining usage, dismissals, snoozes, and caps.

**Tomorrow**, Escape, automatic timeout, and interruption snooze that proposal for 24 hours. **Don't show again** suppresses it permanently. Using the feature a tip announces records use even with Discovery disabled.

## Presentation and local signals

The callout is a nonactivating AppKit panel with native SwiftUI buttons and English and German copy. It appears in the upper trailing corner of the usable frame of an enabled dock display, preferring the display under the pointer. It never activates DDock on presentation. An explicit click can give the panel keyboard focus. The Notification Feed CTA, **Turn On**, is the explicit opt-in: it turns the feed on. It never triggers the macOS permission prompt. Without Accessibility access, or when settings cannot be saved, it opens Settings on the feed's page, where **Enable** asks macOS.

Discovery blocks presentation during DDock drag, menu, file-picker, popover, or keyboard Dock focus. It also blocks while DDock has an ordinary window or sheet open, while mouse buttons are held outside the callout, and until system input has been idle for two seconds. Sleep and inactive sessions stop metadata observation. Space changes, application activation, and drag events dismiss an existing callout. Visible callouts also recheck native gates each second.

Discovery conservatively treats another process's layer-zero window covering the target display as fullscreen. This uses public Quartz bounds with the AppKit-to-Quartz coordinate conversion. Missing window-list data blocks presentation. No Accessibility permission is requested. Public window bounds cannot reliably identify another application's modal sheets, and v0 does not claim to detect those. DDock has no general system Focus/DND preference to reuse.

The panel has no motion. Reduce Transparency uses an opaque system background. After 20 seconds the callout snoozes unless the pointer is inside it, it owns keyboard focus, or VoiceOver is enabled.

Discovery does not watch the clipboard. Its first recipe suggested Clipboard Museum after three observed clipboard changes, using a timer that compared `NSPasteboard.changeCount`. DEE-153 removed the Museum, and the recipe, the `clipboardChanged` signal, and that timer went with it. Discovery makes no network requests.

Local preferences live in `discovery.state.v1`. Unreadable data disables Discovery without overwriting it. Explicitly changing the Discovery switch repairs that preference document.

## Backlog

File-drop tips for Throw or Window Peek, heavy-use Launcher tips, and long-unused pin tips remain planned. They have no active triggers in v0.

## Acceptance still required

- Snooze, dismiss forever, turn an announced feature on independently, and toggle Discovery. Confirm persistence across relaunch and no stacked panels.
- With a second injected catalog recipe, confirm the first eligible tip shows, a snoozed tip keeps its queue place, a refused advance leaves the 69-second slot in place, and session and daily caps still hold. No second production recipe is enabled merely for validation.
- Exercise drag, menus, sheets, file pickers, sleep, screen lock, Spaces, fullscreen windows, and monitor removal while a proposal is queued and visible.
- Check German copy, keyboard access and Escape, VoiceOver, Reduce Transparency, and display layouts with negative origins. Confirm presentation does not steal focus.

Automated tests and native interaction checks have not been run for this slice. Build evidence is recorded in `ACCEPTANCE.md`.
