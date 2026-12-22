import SwiftUI

struct CategoryView: View {
    let category: SoundCategory
    @EnvironmentObject private var library: Library
    @EnvironmentObject private var player: AudioPlayer

    var body: some View {
        let items = library.sounds(in: category)
        ZStack(alignment: .top) {
            LinearGradient(colors: category.colors.map { $0.opacity(0.25) },
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()

            if items.isEmpty {
                ContentUnavailableView(
                    "No \(category.title.lowercased()) yet",
                    systemImage: "waveform.slash",
                    description: Text("Run tools/build_catalog.py to fetch openly licensed recordings.")
                )
            } else {
                List(items) { item in
                    SoundRow(item: item)
                        .listRowBackground(Color.clear)
                }
                .scrollContentBackground(.hidden)
            }
        }
        .navigationTitle("\(category.emoji) \(category.title)")
        .onDisappear { player.stop() }
        .safeAreaInset(edge: .bottom) {
            if player.failed {
                Text("Couldn't load that sound. Check your connection.")
                    .font(.footnote)
                    .padding(8)
                    .background(.thinMaterial, in: Capsule())
            }
        }
    }
}

struct SoundRow: View {
    let item: SoundItem
    @EnvironmentObject private var player: AudioPlayer

    private var isActive: Bool { player.current?.id == item.id && player.isPlaying }

    var body: some View {
        Button {
            player.toggle(item)
        } label: {
            HStack(spacing: 14) {
                Image(systemName: isActive ? "pause.circle.fill" : "play.circle.fill")
                    .font(.system(size: 36))
                    .foregroundStyle(item.category.colors.first ?? .accentColor)
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.name).font(.headline)
                    if let sci = item.scientificName {
                        Text(sci).font(.caption).italic().foregroundStyle(.secondary)
                    }
                    Text("\(item.author) · \(item.license)")
                        .font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer()
            }
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isActive)
        .accessibilityLabel("\(item.name), \(isActive ? "playing" : "tap to play")")
    }
}
