import Testing
@testable import DeeDock

struct ApplicationTileMenuPlanTests {
    @Test("A pinned, running app's grouped menu keeps everyday rows on top and folds the rest into Options and Dock")
    func groupedRunningPinnedApp() {
        let plan = ApplicationTileMenuPlan(.init(
            grouped: true, isAvailable: true, isRunning: true, isRunningInBackground: false,
            isPinned: true, hasIslands: true, hasPinDestinations: true, hasMelt: true,
            hasBadgeMemory: true, hasDockMenuEntries: true,
            applicationActions: [.showInFinder, .setHidden(true), .bringAllToFront, .quit]
        ))

        #expect(plan.entries == [
            .dockMenuEntries, .separator,
            .openFiles, .separator,
            .options([.pin, .movePrevious, .moveNext, .separator,
                      .islands, .pinOnDisplay, .separator,
                      .showInFinder, .melt, .badgeMemory]),
            .dock, .separator,
            .applicationAction(.setHidden(true)), .applicationAction(.bringAllToFront), .applicationAction(.quit),
        ])
    }
}
