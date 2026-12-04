import SwiftUI

/// Opt-in capabilities rather than appearance or placement choices, so every value here is
/// configured once for the whole app and nothing is overridable per display.
struct FeaturesPageContent: View {
    let page: SettingsPage
    let context: SettingsContext

    private var source: SettingsValueSource { context.source() }
    private var locked: Bool { context.isLocked() }

    /// Winter's mode, also reporting where it was changed. The **Snow** menu item reports its own.
    private var winterMode: Binding<DockWinterMode> {
        let binding = source.binding(\.winter.mode)
        return Binding(get: { binding.wrappedValue }, set: { mode in
            let previous = binding.wrappedValue
            binding.wrappedValue = mode
            if mode != previous { Analytics.track(.winterModeChanged(from: previous, to: mode, source: .settings)) }
        })
    }

    var body: some View {
        switch page {
        case .islands:
            DockIslandsSettingsPane(source: source, profiles: context.profiles,
                                    plans: context.coordinator?.islandPlans, locked: locked)
        case .shelfAndTrash:
            SettingsCard(title: .settingsShelf, footnote: .settingsShelfHelp) {
                SettingsToggleRow(title: .settingsShowShelf, isOn: source.binding(\.showShelf))
            }
            .disabled(locked)
            SettingsCard(title: .settingsTrash, footnote: .settingsTrashHelp) {
                SettingsToggleRow(title: .settingsShowTrash, isOn: source.binding(\.showTrash))
                SettingsToggleRow(title: .settingsConfirmBeforeEmptyingTrash,
                                  isOn: source.binding(\.confirmBeforeEmptyingTrash))
                #if DEBUG
                TrashRefreshIntervalDebugRow()
                #endif
            }
            .disabled(locked)
        case .drives:
            VolumesSettingsCard(source: source).disabled(locked)
            if let volumes = context.coordinator?.volumes {
                VolumeArrangementSettingsCard(store: volumes.arrangement, mounted: volumes.items,
                                              visibility: VolumeVisibility(settings: source.value))
                    .disabled(!source.value.showVolumes)
            }
        case .hub:
            HubGlassSettingsCard(isOn: source.binding(\.hubGlassTint), locked: locked)
            if let files = context.coordinator?.hub.files {
                HubFilesSidebarSettingsCard(sidebar: files.sidebar)
            }
        case .capsules:
            SettingsCard(title: .settingsCapsules, footnote: .settingsCapsulesHelp) {
                SettingsToggleRow(title: .settingsShowCapsules, isOn: source.binding(\.showSessionCapsules))
            }
            .disabled(locked)
        case .badges:
            AppBadgesSettingsCard(isOn: source.binding(\.showAppBadges),
                                  showCounts: source.binding(\.showAppBadgeCounts),
                                  windowAccess: context.windowAccess, locked: locked)
            if let coordinator = context.coordinator {
                BadgeMemorySettingsCard(open: { coordinator.showBadgeMemory() })
            }
        case .notificationFeed:
            NotificationFeedSettingsCard(isOn: source.binding(\.showNotificationFeed),
                                         clearsOnClose: source.binding(\.notificationFeedClearsOnClose),
                                         windowAccess: context.windowAccess,
                                         feed: context.coordinator?.notificationFeed, locked: locked)
        case .harbor:
            HarborSettingsCard(shortcut: source.binding(\.harborShortcutEnabled),
                               tile: source.binding(\.showHarborTile),
                               appNames: source.binding(\.harborShowsAppNames),
                               unavailableShortcuts: context.coordinator.map {
                                   Set(HarborShortcut.Combination.allCases).subtracting($0.harbor.heldShortcuts)
                               } ?? [],
                               locked: locked)
            PreviewPermissionsSettingsCard(windowAccess: context.windowAccess, screenCapture: context.screenCapture,
                                           footnote: .harborPermissionsHelp)
        case .robi:
            RobiSettingsPane(store: context.coordinator?.robi.store ?? RobiStore(defaults: nil),
                             controller: context.coordinator?.robi,
                             windowAccess: context.windowAccess, screenCapture: context.screenCapture)
        case .windowPeek:
            // Permissions stay usable on their own page even when unreadable settings block edits.
            WindowPeekSettingsPane(source: source, persistentSettingsDisabled: locked)
            if let coordinator = context.coordinator {
                PeekHistorySettingsCard(history: coordinator.peekHistory)
            }
        case .actionTiles:
            if let actions = context.coordinator?.actionTiles { ActionTilesSettingsCard(controller: actions) }
            if let destinations = context.coordinator?.fileDestinations {
                LauncherFileDestinationsSettingsCard(store: destinations)
            }
        case .multipleDisplays:
            SettingsCard(title: .secondaryDockTitle, footnote: .secondaryDockHelp) {
                SettingsToggleRow(title: .secondaryDockToggle,
                                  isOn: source.binding(\.secondaryDisplayAppsOnly))
            }
            .disabled(locked)
        case .appSuggestions:
            if let coordinator = context.coordinator {
                LauncherSuggestionsSettingsView(store: coordinator.launcherSuggestions,
                                                applications: coordinator.launcherApplications)
            }
        case .localHistory:
            if let coordinator = context.coordinator {
                DockTimelineSettingsCard(history: coordinator.localHistory,
                                         browse: { coordinator.browseLocalHistory() })
            }
        case .permissions:
            PreviewPermissionsSettingsCard(windowAccess: context.windowAccess,
                                           screenCapture: context.screenCapture)
        case .discovery:
            if let coordinator = context.coordinator {
                DiscoverySettingsCard(discovery: coordinator.discovery)
            }
        case .soapBubbles:
            SettingsCard(title: .soapBubblesTitle, footnote: .soapBubblesSettingsHelp) {
                SettingsToggleRow(title: .soapBubblesEnable, subtitle: .soapBubblesEnableHelp,
                                  isOn: source.binding(\.soapBubbleEffects))
            }
            .disabled(locked)
        case .winter:
            DockWinterSettingsCard(mode: winterMode, snowfall: source.binding(\.winter.snowfall),
                                   everyDisplay: source.binding(\.winter.everyDisplay),
                                   holidays: source.binding(\.winter.holidays),
                                   lightPattern: source.binding(\.winter.lightPattern))
                .disabled(locked)
            #if DEBUG
            DockWinterHeatDebugCard(monitor: .shared)
            #endif
        default:
            EmptyView()
        }
    }
}

#if DEBUG
#Preview("Soap bubbles, off") {
    SettingsCard(title: .soapBubblesTitle, footnote: .soapBubblesSettingsHelp) {
        SettingsToggleRow(title: .soapBubblesEnable, subtitle: .soapBubblesEnableHelp,
                          isOn: .constant(false))
    }
    .padding(24)
    .frame(width: SettingsMetrics.columnWidth)
}

#Preview("Soap bubbles, on") {
    SettingsCard(title: .soapBubblesTitle, footnote: .soapBubblesSettingsHelp) {
        SettingsToggleRow(title: .soapBubblesEnable, subtitle: .soapBubblesEnableHelp,
                          isOn: .constant(true))
    }
    .padding(24)
    .frame(width: SettingsMetrics.columnWidth)
    .preferredColorScheme(.dark)
}
#endif
