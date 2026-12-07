import SwiftUI

/// A file row's content (the mockup's file `.row`): its thumbnail or icon, its name with the matched words marked,
/// where it is and what matched inside, and when it changed. Name results and Lookout hits look alike; a name result
/// has no excerpt.
struct LookoutPanelFileRowContent: View {
    let item: LookoutPanelItem
    let terms: [String]

    var body: some View {
        // One HStack of its own: `.equatable()` wraps this view, and a wrapped view with several children would
        // lay them out in a column instead of along the row.
        HStack(spacing: 11) {
            if let file = item.fileItem {
                thumbnail(file)
                VStack(alignment: .leading, spacing: 1) {
                    LookoutPanelMarkedText(text: file.name, terms: terms)
                        .font(.system(size: 13))
                        .lineLimit(1)
                        .truncationMode(.middle)
                    detail(file)
                        .font(.system(size: 11.5))
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if let modified = file.modified {
                    Text(verbatim: LookoutPanelClipText.when(modified))
                        .font(.system(size: 11.5))
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                        .frame(minWidth: 70, alignment: .trailing)
                }
            }
        }
    }

    @ViewBuilder private func thumbnail(_ file: HubFileItem) -> some View {
        if item.isPicture {
            LookoutPanelFilePicture(file: file, style: .row)
        } else {
            LookoutPanelFileIcon(file: file, size: 30)
                .frame(width: 32, height: 32)
        }
    }

    /// "Documents › Home · …the flat at Lindenstraße 14…", with Lookout's matched words marked. One text, so a long
    /// line is cut once at its end rather than in both halves.
    @ViewBuilder private func detail(_ file: HubFileItem) -> some View {
        let location = LookoutLocation.text(forParentOf: file.url.path, home: NSHomeDirectory())
        if case .lookout(let hit) = item, let excerpt = hit.displayText, !excerpt.isEmpty {
            LookoutPanelMarkedText(text: hit.excerpt ?? "", terms: terms, marked: hit.snippet,
                                   prefix: location + " · ")
        } else {
            Text(verbatim: location)
        }
    }
}

/// Equal when it would draw the same, so a row's content isn't drawn again when only the selection or the hover
/// moved (`.equatable()` in `LookoutPanelSectionView`).
extension LookoutPanelFileRowContent: Equatable {
    nonisolated static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.item == rhs.item && lhs.terms == rhs.terms
    }
}
