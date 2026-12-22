import SwiftUI

/// "My night": up to four collected voices looping together, each at its own volume.
/// Pushed from the radio, so it has no NavigationStack of its own.
struct MixerScreen: View {
    @EnvironmentObject private var library: Library
    @EnvironmentObject private var game: GameStore
    @EnvironmentObject private var purchases: PurchaseStore
    @EnvironmentObject private var mixer: MixPlayer

    @State private var mixName = ""
    @State private var pickerSounds: [SoundItem] = []
    @State private var picking = false
    @State private var pendingDelete: Mix?
    @State private var saves = 0

    @ScaledMetric(relativeTo: .title) private var playSize: CGFloat = 84

    /// Only critters you have met and are allowed to hear.
    private var eligible: [SoundItem] {
        library.sounds.filter { game.book.has($0.id) && purchases.entitlements.isUnlocked($0) }
    }

    private var tracks: [SoundItem] { mixer.trackItems.map { $0.item } }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 16) {
                if eligible.isEmpty {
                    emptyState
                } else {
                    content
                }
            }
            .padding()
        }
        .background(Color.cream.ignoresSafeArea())
        .navigationTitle(L("radio.mix.title"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { if mixName.isEmpty { mixName = mixer.mix.name } }
        .sheet(isPresented: $picking) {
            MixPicker(sounds: pickerSounds)
        }
        .confirmationDialog(L("radio.mix.deleteTitle"), isPresented: deleting,
                            titleVisibility: .visible, presenting: pendingDelete) { mix in
            Button(L("radio.mix.delete"), role: .destructive) { game.deleteMix(mix.id) }
            Button(L("radio.cancel"), role: .cancel) {}
        } message: { mix in
            Text(mix.name)
        }
        .sensoryFeedback(.success, trigger: saves)
    }

    private var deleting: Binding<Bool> {
        Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } })
    }

    @ViewBuilder
    private var content: some View {
        Text(L("radio.mix.intro", Mix.maxTracks))
            .font(.cozy(16))
            .foregroundStyle(Color.ink)
            .multilineTextAlignment(.center)

        ForEach(tracks) { item in
            MixTrackRow(item: item, volume: volume(of: item.id)) { mixer.remove(item.id) }
        }

        if !mixer.mix.isFull { addButton }

        if !mixer.mix.tracks.isEmpty {
            playButton
            RadioSleepTimer(selected: mixer.sleepMinutes) { mixer.setSleepTimer($0) }
            saveBox
        }

        if !game.mixes.isEmpty { savedMixes }
    }

    // MARK: - Pieces

    private var emptyState: some View {
        VStack(spacing: 12) {
            PipView(mood: .sleepy, size: 130)
                .accessibilityHidden(true)
            Text(L("radio.mix.empty.title"))
                .font(.display(22, relativeTo: .title2))
                .accessibilityAddTraits(.isHeader)
            Text(L("radio.mix.empty.body"))
                .font(.cozy(16))
        }
        .multilineTextAlignment(.center)
        .foregroundStyle(Color.ink)
        .padding(24)
        .frame(maxWidth: .infinity)
        .paperCard()
    }

    private var addButton: some View {
        Button {
            pickerSounds = eligible.sorted {
                library.name($0).localizedStandardCompare(library.name($1)) == .orderedAscending
            }
            picking = true
        } label: {
            Label(L("radio.mix.add"), systemImage: "plus.circle.fill")
                .font(.cozy(17, relativeTo: .headline).weight(.bold))
                .foregroundStyle(Color.terracotta)
                .frame(maxWidth: .infinity, minHeight: 56)
                .paperCard(radius: 20)
        }
        .buttonStyle(.plain)
    }

    private var playButton: some View {
        Button {
            if mixer.isPlaying { mixer.pause() } else { mixer.play() }
        } label: {
            Image(systemName: mixer.isPlaying ? "pause.fill" : "play.fill")
                .font(.system(size: playSize * 0.4, weight: .bold))
                .foregroundStyle(Color.plum)
                .frame(width: playSize, height: playSize)
                .background(Color.sunrise, in: Circle())
                .shadow(color: .black.opacity(0.15), radius: 6, y: 3)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(mixer.isPlaying ? L("radio.pause") : L("radio.play"))
    }

    private var saveBox: some View {
        VStack(spacing: 10) {
            TextField(L("radio.mix.name"), text: $mixName)
                .font(.cozy(17))
                .foregroundStyle(Color.ink)
                .submitLabel(.done)
                .padding(.horizontal, 14)
                .frame(minHeight: 48)
                .background(Color.ink.opacity(0.06), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            Button { save() } label: {
                Text(L("radio.mix.save"))
                    .font(.cozy(17, relativeTo: .headline).weight(.bold))
                    .foregroundStyle(Color.plum)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .background(Color.sunrise, in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(14)
        .paperCard(radius: 20)
    }

    private var savedMixes: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L("radio.mix.saved"))
                .font(.display(22, relativeTo: .title2))
                .foregroundStyle(Color.ink)
                .accessibilityAddTraits(.isHeader)
            ForEach(game.mixes) { mix in
                savedRow(mix)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func savedRow(_ mix: Mix) -> some View {
        HStack(spacing: 8) {
            Button { load(mix) } label: {
                HStack(spacing: 10) {
                    Image(systemName: "play.circle.fill")
                        .font(.system(size: 30))
                        .foregroundStyle(Color.terracotta)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(mix.name)
                            .font(.display(18, relativeTo: .headline))
                        Text(voices(in: mix))
                            .font(.cozy(13, relativeTo: .footnote))
                    }
                    .multilineTextAlignment(.leading)
                }
                .foregroundStyle(Color.ink)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(L("radio.mix.load.hint"))

            Button { pendingDelete = mix } label: {
                Image(systemName: "trash")
                    .foregroundStyle(Color.ink)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L("radio.mix.delete.named", mix.name))
        }
        .padding(12)
        .paperCard(radius: 18)
    }

    // MARK: - Actions

    private func volume(of soundID: String) -> Binding<Double> {
        Binding(get: { mixer.mix.tracks.first { $0.soundID == soundID }?.volume ?? 0 },
                set: { mixer.setVolume($0, for: soundID) })
    }

    private func voices(in mix: Mix) -> String {
        let names: [String] = mix.tracks.compactMap { track in
            guard let item = library.sound(id: track.soundID) else { return nil }
            return game.book.has(item.id) ? library.name(item) : L("radio.mystery")
        }
        return names.joined(separator: ", ")
    }

    /// Saving under a name you already used replaces that mix; a new or empty name makes a new one.
    private func save() {
        var copy = mixer.mix
        let typed = mixName.trimmingCharacters(in: .whitespacesAndNewlines)
        if typed.isEmpty {
            copy.name = unusedDefaultName()
            copy.id = UUID()
        } else {
            copy.name = typed
            copy.id = game.mixes.first { $0.name == typed }?.id ?? UUID()
        }
        game.saveMix(copy)
        mixName = copy.name
        saves += 1
    }

    /// "My night 1", "My night 2", ... skipping numbers a saved mix already has.
    private func unusedDefaultName() -> String {
        let taken = Set(game.mixes.map { $0.name })
        var number = 1
        while taken.contains(L("radio.mix.defaultName", number)) { number += 1 }
        return L("radio.mix.defaultName", number)
    }

    private func load(_ mix: Mix) {
        mixer.load(mix, sounds: library.sounds, entitlements: purchases.entitlements)
        mixName = mix.name
        mixer.play()
    }
}

private struct MixTrackRow: View {
    let item: SoundItem
    let volume: Binding<Double>
    let remove: () -> Void

    @EnvironmentObject private var library: Library

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                CritterPhoto(item: item)
                    .frame(width: 52, height: 52)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                Text(library.name(item))
                    .font(.display(18, relativeTo: .headline))
                    .frame(maxWidth: .infinity, alignment: .leading)
                // The card carries the recording and photo credits.
                NavigationLink {
                    CritterCardScreen(item: item)
                } label: {
                    Image(systemName: "info.circle")
                        .font(.system(size: 22))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L("radio.mix.card", library.name(item)))
                Button(action: remove) {
                    Image(systemName: "xmark.circle")
                        .font(.system(size: 22))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L("radio.mix.remove", library.name(item)))
            }
            HStack(spacing: 10) {
                Image(systemName: "speaker.fill")
                    .accessibilityHidden(true)
                Slider(value: volume, in: 0...1)
                    .frame(minHeight: 44)
                    .accessibilityLabel(L("radio.mix.volume", library.name(item)))
                Image(systemName: "speaker.wave.3.fill")
                    .accessibilityHidden(true)
            }
        }
        .foregroundStyle(Color.ink)
        .padding(12)
        .paperCard(radius: 20)
    }
}

/// A searchable list of the critters you can invite into the mix. Tap again to take one out.
private struct MixPicker: View {
    let sounds: [SoundItem]

    @EnvironmentObject private var library: Library
    @EnvironmentObject private var mixer: MixPlayer
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    private var matches: [SoundItem] {
        guard !query.isEmpty else { return sounds }
        return sounds.filter { library.name($0).localizedStandardContains(query) }
    }

    var body: some View {
        NavigationStack {
            List {
                Section(L("radio.mix.count", mixer.mix.tracks.count, Mix.maxTracks)) {
                    ForEach(matches) { item in
                        row(item)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.cream.ignoresSafeArea())
            .searchable(text: $query)
            .navigationTitle(L("radio.mix.add"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("radio.done")) { dismiss() }
                }
            }
        }
    }

    private func row(_ item: SoundItem) -> some View {
        let isAdded = mixer.mix.tracks.contains { $0.soundID == item.id }
        return Button {
            if isAdded { mixer.remove(item.id) } else { _ = mixer.add(item) }
        } label: {
            HStack(spacing: 12) {
                CritterPhoto(item: item)
                    .frame(width: 44, height: 44)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(library.name(item))
                        .font(.cozy(17))
                    Text(item.category.habitat)
                        .font(.cozy(13, relativeTo: .footnote))
                }
                .foregroundStyle(Color.ink)
                Spacer()
                if isAdded {
                    Image(systemName: "checkmark.circle.fill")
                        .accessibilityHidden(true)
                }
            }
            .frame(minHeight: 48)
            .contentShape(Rectangle())
        }
        .disabled(!isAdded && mixer.mix.isFull)
        .listRowBackground(Color.paper)
        .accessibilityAddTraits(isAdded ? .isSelected : [])
    }
}
