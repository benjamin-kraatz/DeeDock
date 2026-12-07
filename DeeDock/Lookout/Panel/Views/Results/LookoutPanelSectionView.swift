import SwiftUI

/// One section of the list: its header, its strong rows, a quiet line when it has none, the private-copies line under
/// recent clips, and the "Weaker … matches" fold. Clips copied while the panel is open slide into "Recent clips", and
/// a fold's rows fade in while the rows below make room; the list decides when anything animates
/// (`LookoutPanelResultList`).
struct LookoutPanelSectionView: View {
    let model: LookoutPanelModel
    let section: LookoutPanelSection
    /// The selected row's identity, read once by the list.
    let selectedID: LookoutPanelItemID?
    /// The words to mark in the rows.
    let terms: [String]
    let skippedPrivate: Int
    let highlight: Namespace.ID

    var body: some View {
        let _ = LookoutPanelPerf.countBody(.section)
        let expanded = model.expandedFolds.contains(section.kind)
        // No stack: the header, the rows and the fold are children of the list's lazy stack, so rows out of view
        // aren't built.
        Group {
            LookoutPanelSectionHeader(kind: section.kind, count: section.kind == .recent ? nil : section.strong.count,
                                      isPaused: model.clipboardState == .paused)
            ForEach(section.strong) { item in
                row(item)
                    .transition(section.kind == .recent
                        ? LookoutPanelMotion.rowTransition(reduceMotion: model.reduceMotion) : .opacity)
            }
            if section.isEmpty {
                emptyLine
            }
            if section.kind == .recent, skippedPrivate > 0 {
                LookoutPanelSkippedLine(count: skippedPrivate)
            }
            if !section.weak.isEmpty {
                LookoutWeakFold(count: section.weak.count, isExpanded: expanded, title: foldTitle) {
                    withAnimation(LookoutPanelMotion.fold(reduceMotion: model.reduceMotion)) {
                        model.toggleFold(section.kind)
                    }
                }
                if expanded {
                    ForEach(section.weak) { row($0).transition(.opacity) }
                }
            }
        }
    }

    @ViewBuilder private func row(_ item: LookoutPanelItem) -> some View {
        let isSelected = selectedID == item.id
        switch item {
        case .clip(let clip, let match):
            LookoutPanelRow(isSelected: isSelected, highlight: highlight,
                            accessibilityLabel: LookoutPanelClipText.accessibilityLabel(clip),
                            actions: clipActions(item, clip), select: { model.select(item) },
                            activate: { model.runPrimary(item) }) {
                LookoutPanelClipRowContent(clip: clip, match: match, terms: terms,
                                           isAdding: model.clipboard.isAddingClip && !clip.hasVector
                                               && model.freshClipIDs.contains(clip.id),
                                           reduceMotion: model.reduceMotion)
                    .equatable()
            }
            .id(item.id)
        case .name, .lookout:
            LookoutPanelRow(isSelected: isSelected, highlight: highlight,
                            accessibilityLabel: fileLabel(item), actions: fileActions(item),
                            select: { model.select(item) }, activate: { model.runPrimary(item) }) {
                LookoutPanelFileRowContent(item: item, terms: terms)
                    .equatable()
            }
            .id(item.id)
        }
    }

    private func clipActions(_ item: LookoutPanelItem, _ clip: ClipSummary) -> [LookoutPanelRowAction] {
        [LookoutPanelRowAction(title: .lookoutPanelCopy) { model.copy(item) },
         LookoutPanelRowAction(title: .lookoutPanelHintSearchWith) { model.searchWith(item) },
         LookoutPanelRowAction(title: clip.isPinned ? .lookoutPanelUnpin : .lookoutPanelPin) { model.togglePin(clip) },
         LookoutPanelRowAction(title: .lookoutPanelDelete) { model.delete(clip) }]
    }

    private func fileActions(_ item: LookoutPanelItem) -> [LookoutPanelRowAction] {
        [LookoutPanelRowAction(title: .lookoutPanelShowInFinder) { model.reveal(item) },
         LookoutPanelRowAction(title: .lookoutPanelHintFindSimilar) { model.searchWith(item) },
         LookoutPanelRowAction(title: .lookoutPanelCopy) { model.copy(item) }]
    }

    private func fileLabel(_ item: LookoutPanelItem) -> String {
        guard let file = item.fileItem else { return "" }
        let location = LookoutLocation.text(forParentOf: file.url.path, home: NSHomeDirectory())
        if case .lookout(let hit) = item, let text = hit.displayText.map({ LookoutSnippet(marked: $0).text }) {
            return "\(file.name), \(location): \(text)"
        }
        return "\(file.name), \(location)"
    }

    private var foldTitle: LocalizedStringResource {
        section.kind == .meaning || section.kind == .names
            ? .lookoutPanelWeakFiles(section.weak.count) : .lookoutPanelWeakClips(section.weak.count)
    }

    @ViewBuilder private var emptyLine: some View {
        switch section.kind {
        case .recent, .clipboard:
            LookoutPanelQuietLine(text: .lookoutPanelNoClips)
        case .names:
            EmptyView()
        case .meaning:
            LookoutPanelMeaningNote(status: model.lookoutStatus, setUp: { model.host?.setUpLookout() })
        }
    }
}

/// "No clips match." and the like (the mockup's `.empty`).
struct LookoutPanelQuietLine: View {
    let text: LocalizedStringResource

    var body: some View {
        Text(text)
            .font(.system(size: 12))
            .foregroundStyle(.tertiary)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// "2 copies marked private by the app, not kept" under recent clips (the mockup's `.skipped`). Only the count is
/// known: those copies were never read.
struct LookoutPanelSkippedLine: View {
    let count: Int

    var body: some View {
        Label {
            Text(.lookoutPanelSkipped(count))
        } icon: {
            Image(systemName: "shield")
        }
        .labelStyle(LookoutPanelLockLabelStyle())
        .font(.system(size: 11.5))
        .foregroundStyle(.tertiary)
        .padding(.horizontal, 10)
        .padding(.top, 2)
        .padding(.bottom, 6)
    }
}
