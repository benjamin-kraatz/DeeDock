import SwiftUI

/// A file row's content (the mockup's file `.row`): its thumbnail or icon, its name with the matched words marked,
/// where it is and what matched inside, and when it changed. Name results and Lookout hits look alike; a name result
/// has no excerpt.
struct LookoutPanelFileRowContent: View {
    let item: LookoutPanelItem
    let terms: [String]

    var body: some View {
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

    @ViewBuilder private func thumbnail(_ file: HubFileItem) -> some View {
        if item.isPicture {
            LookoutThumbnail(item: file, kind: .picture, size: 32, cornerRadius: 6)
                .frame(width: 44, height: 32)
        } else {
            HubFilesItemIcon(item: file, size: 30)
                .frame(width: 32, height: 32)
        }
    }

    /// "Documents › Home · …the flat at Lindenstraße 14…", with Lookout's matched words marked.
    private func detail(_ file: HubFileItem) -> some View {
        let location = LookoutLocation.text(forParentOf: file.url.path, home: NSHomeDirectory())
        return HStack(spacing: 0) {
            Text(verbatim: location)
            if case .lookout(let hit) = item, let excerpt = hit.displayText, !excerpt.isEmpty {
                Text(verbatim: " · ")
                LookoutPanelMarkedText(text: hit.excerpt ?? "", terms: terms, marked: hit.snippet)
            }
        }
    }
}
