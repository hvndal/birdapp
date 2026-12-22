import SwiftUI

/// Everyone who lives in one habitat. Tap a row for the critter's card, or the round button to listen.
struct HabitatView: View {
    let category: SoundCategory

    @EnvironmentObject private var library: Library
    @EnvironmentObject private var player: AudioPlayer
    @EnvironmentObject private var soundBook: SoundBookStore
    @State private var selected: SoundItem?

    private var loadFailed: Bool { player.failed && player.current?.category == category }

    var body: some View {
        let items = library.sounds(in: category)
        ScrollView {
            VStack(spacing: 14) {
                header

                if items.isEmpty {
                    emptyState
                } else {
                    LazyVStack(spacing: 12) {
                        ForEach(items) { item in
                            HabitatRow(item: item, level: soundBook.book.level(for: item.id)) {
                                selected = item
                            }
                        }
                    }
                }
            }
            .padding()
        }
        .background(Color.cream.ignoresSafeArea())
        .navigationTitle(category.habitat)
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $selected) { CritterCardScreen(item: $0) }
        .safeAreaInset(edge: .bottom) {
            if loadFailed {
                Text("We couldn't load that sound. Check your connection and tap play to try again.")
                    .font(.cozy(15, relativeTo: .footnote))
                    .foregroundStyle(Color.ink)
                    .padding(14)
                    .paperCard(radius: 18)
                    .padding(.horizontal)
                    .padding(.bottom, 8)
            }
        }
        .onChange(of: loadFailed) { _, failed in
            if failed {
                UIAccessibility.post(notification: .announcement, argument: "That sound couldn't load.")
            }
        }
        .onDisappear {
            // Opening a critter's card keeps the sound going; leaving the habitat stops it.
            if selected == nil, player.current?.category == category { player.stop() }
        }
    }

    private var header: some View {
        VStack(spacing: 0) {
            HabitatArt(category: category)
                .frame(height: 180)
                .frame(maxWidth: .infinity)
                .clipped()
                .accessibilityHidden(true)
            VStack(spacing: 4) {
                Text(category.habitat)
                    .font(.display(30, relativeTo: .largeTitle))
                    .accessibilityAddTraits(.isHeader)
                Text("\(category.title): \(category.tagline)")
                    .font(.cozy(15, relativeTo: .subheadline))
            }
            .multilineTextAlignment(.center)
            .foregroundStyle(Color.ink)
            .padding(14)
            .frame(maxWidth: .infinity)
        }
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .paperCard()
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            PipView(mood: .sleepy, size: 130)
            Text("All quiet in the \(category.habitat)")
                .font(.display(22, relativeTo: .title2))
            Text("Nobody has moved in yet. Pip is having a little nap until someone does.")
                .font(.cozy(16))
        }
        .multilineTextAlignment(.center)
        .foregroundStyle(Color.ink)
        .padding(24)
        .frame(maxWidth: .infinity)
        .paperCard()
    }
}

private struct HabitatRow: View {
    let item: SoundItem
    let level: FriendLevel
    let open: () -> Void

    @EnvironmentObject private var player: AudioPlayer

    private var isPlaying: Bool { player.current?.id == item.id && player.isPlaying }
    private var name: String { level == .unmet ? "A mystery voice" : item.name }

    var body: some View {
        HStack(spacing: 12) {
            Button(action: open) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(name)
                        .font(.display(19, relativeTo: .headline))
                    Text(level.title)
                        .font(.cozy(14, relativeTo: .footnote))
                }
                .multilineTextAlignment(.leading)
                .foregroundStyle(Color.ink)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(name), \(level.title)")
            .accessibilityHint("Opens this critter's card")

            Button {
                // A failed player can't resume, so start over.
                if player.failed && player.current?.id == item.id { player.play(item) }
                else { player.toggle(item) }
            } label: {
                Image(systemName: isPlaying ? "pause.circle.fill" : "play.circle.fill")
                    .font(.system(size: 42))
                    .foregroundStyle(Color.paper, item.category.foreground)
                    .frame(minWidth: 48, minHeight: 48)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isPlaying ? "Pause \(name)" : "Play \(name)")
            .sensoryFeedback(.selection, trigger: isPlaying)
        }
        .padding(14)
        .paperCard(radius: 20)
    }
}
