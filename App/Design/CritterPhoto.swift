import SwiftUI

/// The critter's photo, or its habitat silhouette while loading, offline, or when there is none.
/// The caller sizes and clips it. Pass `revealed: false` for critters not met yet.
struct CritterPhoto: View {
    let item: SoundItem
    var revealed = true

    var body: some View {
        ZStack {
            if revealed, let photo = item.photo {
                AsyncImage(url: photo.url, transaction: SwiftUI.Transaction(animation: .easeIn(duration: 0.25))) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else if phase.error == nil {
                        placeholder.overlay { Shimmer() }
                    } else {
                        placeholder
                    }
                }
            } else {
                placeholder
            }
        }
        .accessibilityHidden(true)
    }

    private var placeholder: some View {
        GeometryReader { geometry in
            ZStack {
                LinearGradient(colors: revealed ? item.category.colors
                                   : [Color.ink.opacity(0.06), Color.ink.opacity(0.14)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                Image(systemName: item.category.stampSymbol)
                    .font(.system(size: min(geometry.size.width, geometry.size.height) * 0.45))
                    .foregroundStyle(revealed ? Color.white : Color.ink.opacity(0.28))
                    .blur(radius: revealed ? 0 : 2)
            }
        }
    }
}
