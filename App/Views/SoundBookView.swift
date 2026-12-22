import SwiftUI

struct SoundBookView: View {
    @EnvironmentObject private var library: Library
    @EnvironmentObject private var player: AudioPlayer
    @EnvironmentObject private var soundBook: SoundBookStore

    @State private var selected: SoundItem?
    @ScaledMetric(relativeTo: .body) private var tileWidth: CGFloat = 100
    @ScaledMetric(relativeTo: .title) private var ringSize: CGFloat = 130

    var body: some View {
        NavigationStack {
            ScrollView {
                if library.sounds.isEmpty {
                    emptyState(title: "The book is waiting",
                               message: "There are no sounds to collect yet.")
                } else {
                    LazyVStack(alignment: .leading, spacing: 20) {
                        overall
                        if soundBook.book.progress(in: library.sounds).collected == 0 {
                            emptyState(title: "Your first friend is out there",
                                       message: "Visit a habitat and listen to a voice all the way to the end. It will be stamped in here.")
                        }
                        ForEach(SoundCategory.allCases) { category in
                            section(for: category)
                        }
                    }
                    .padding()
                }
            }
            .background(Color.cream.ignoresSafeArea())
            .foregroundStyle(Color.ink)
            .navigationTitle("Sound Book")
        }
        .sheet(item: $selected, onDismiss: {
            player.stop()
            soundBook.isCardSheetOpen = false
        }) { item in
            detail(for: item)
        }
    }

    private var overall: some View {
        let progress = soundBook.book.progress(in: library.sounds)
        let value = progress.total > 0 ? Double(progress.collected) / Double(progress.total) : 0
        return VStack(spacing: 10) {
            ZStack {
                ProgressRing(value: value, color: Color.peach, lineWidth: 12)
                Text("\(progress.collected)/\(progress.total)")
                    .font(.display(28))
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                    .padding(20)
            }
            .frame(width: ringSize, height: ringSize)
            Text("voices collected")
                .font(.cozy())
        }
        .frame(maxWidth: .infinity)
        .padding()
        .paperCard()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(progress.collected) of \(progress.total) voices collected")
    }

    private func emptyState(title: String, message: String) -> some View {
        VStack(spacing: 10) {
            PipView(mood: .sleepy, size: 110)
                .accessibilityHidden(true)
            Text(title)
                .font(.display(22, relativeTo: .title2))
                .multilineTextAlignment(.center)
            Text(message)
                .font(.cozy())
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(24)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func section(for category: SoundCategory) -> some View {
        let items = library.sounds(in: category)
        if !items.isEmpty {
            let progress = soundBook.book.progress(in: items)
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    ProgressRing(value: Double(progress.collected) / Double(items.count),
                                 color: category.foreground, lineWidth: 5)
                        .frame(width: 36, height: 36)
                        .accessibilityHidden(true)
                    Text(category.habitat)
                        .font(.display(22, relativeTo: .title2))
                    Spacer()
                    Text("\(progress.collected)/\(progress.total)")
                        .font(.cozy(15, relativeTo: .subheadline))
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(category.habitat), \(progress.collected) of \(progress.total) collected")
                .accessibilityAddTraits(.isHeader)

                LazyVGrid(columns: [GridItem(.adaptive(minimum: tileWidth), spacing: 12, alignment: .top)],
                          spacing: 12) {
                    ForEach(items) { item in
                        tile(for: item)
                    }
                }
            }
        }
    }

    private func tile(for item: SoundItem) -> some View {
        let level = soundBook.book.level(for: item.id)
        let isMet = level != .unmet
        let color = item.category.colors[1]
        return Button {
            soundBook.isCardSheetOpen = true
            selected = item
        } label: {
            VStack(spacing: 6) {
                Image(systemName: item.category.stampSymbol)
                    .font(.system(size: 26))
                    .foregroundStyle(isMet ? Color.white : Color.ink.opacity(0.25))
                    .frame(width: 56, height: 56)
                    .background(isMet ? color : Color.ink.opacity(0.06), in: Circle())
                    .rotationEffect(.degrees(isMet ? Double(Flavor.stableIndex(item.id, count: 17) - 8) : 0))
                Text(isMet ? item.name : "?")
                    .font(.cozy(13, relativeTo: .footnote).weight(.bold))
                    .multilineTextAlignment(.center)
                Text(level.title)
                    .font(.cozy(11, relativeTo: .caption2))
                    .multilineTextAlignment(.center)
            }
            .padding(10)
            .frame(maxWidth: .infinity, minHeight: 130)
            .background(isMet ? Color.paper : Color.clear,
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(isMet ? item.category.foreground : Color.ink.opacity(0.25),
                                  style: StrokeStyle(lineWidth: 2, dash: isMet ? [] : [6, 5]))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isMet ? "\(item.name), \(level.title)" : "Mystery voice, not met yet")
        .accessibilityHint("Opens the card")
    }

    private func detail(for item: SoundItem) -> some View {
        NavigationStack {
            CritterCardScreen(item: item)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { selected = nil }
                }
            }
        }
        .accessibilityHidden(soundBook.newlyCollected != nil)
        // A sheet covers the root view, so the celebration has to appear here too.
        .overlay {
            if let found = soundBook.newlyCollected {
                CelebrationView(item: found) { soundBook.newlyCollected = nil }
            }
        }
    }
}
