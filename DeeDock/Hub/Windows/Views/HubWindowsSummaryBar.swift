import SwiftUI

/// The line above the window groups: "N windows in M apps".
struct HubWindowsSummaryBar: View {
    let windowCount: Int
    let appCount: Int

    var body: some View {
        HStack(spacing: 10) {
            Text(.hubWindowsSummary(String(localized: .hubWindowsWindowCount(windowCount)),
                                    String(localized: .hubWindowsAppCount(appCount))))
                .font(.system(size: 12.5))
                .foregroundStyle(.secondary)
                .contentTransition(.numericText())
                .animation(.snappy, value: windowCount)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 22)
        .frame(height: 44)
    }
}

#if DEBUG
#Preview("Summary bar") {
    HubWindowsSummaryBar(windowCount: 9, appCount: 5)
        .frame(width: 900)
}
#endif
