import SwiftUI

/// The map as a searchable list: every country with critters, plus the sea and Dreamland.
struct MapListView: View {
    /// Called when a place is opened, so the map can follow along behind.
    let onOpen: (MapPlace) -> Void

    @EnvironmentObject private var library: Library
    @EnvironmentObject private var game: GameStore
    @State private var search = ""

    private struct Entry: Identifiable {
        let id: String
        let name: String
        let continent: Continent?
        let met: Int
        let total: Int
        let clarity: Double
    }

    private var entries: [Entry] {
        let grouped = Dictionary(grouping: library.sounds.filter { $0.country != nil }, by: { $0.country! })
        let clarity = game.exploration.clarity(countries: library.map.countries, sounds: library.sounds,
                                               book: game.book)
        var result: [Entry] = []
        for (code, sounds) in grouped {
            let name = countryName(code)
            if !search.isEmpty && !name.localizedStandardContains(search) { continue }
            let progress = game.book.progress(in: sounds)
            result.append(Entry(id: code, name: name,
                                continent: library.map.country(code: code)?.continent ?? sounds.first?.continent,
                                met: progress.collected, total: progress.total,
                                clarity: clarity[code] ?? 0))
        }
        return result.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    var body: some View {
        let rows = entries
        List {
            ForEach(Continent.allCases) { continent in
                section(continent, rows: rows.filter { $0.continent == continent })
            }
            if search.isEmpty { elsewhere }
        }
        .scrollContentBackground(.hidden)
        .nightSky()
        .overlay {
            if rows.isEmpty && !search.isEmpty {
                ContentUnavailableView.search(text: search)
            }
        }
        .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always),
                    prompt: Text(L("map.search")))
        .navigationTitle(L("map.list.title"))
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: MapPlace.self) { place in
            MapPlaceView(place: place)
                .onAppear { onOpen(place) }
        }
    }

    @ViewBuilder
    private func section(_ continent: Continent, rows: [Entry]) -> some View {
        if !rows.isEmpty {
            Section {
                ForEach(rows) { entry in
                    NavigationLink(value: MapPlace.country(entry.id)) {
                        row(entry)
                    }
                    .gameRow()
                }
            } header: {
                Text(continent.title)
                    .foregroundStyle(Color.onSky)
            }
        }
    }

    private func row(_ entry: Entry) -> some View {
        let symbol: String = entry.clarity >= 1 ? "sun.max.fill"
            : (entry.clarity >= 0.5 ? "cloud.sun.fill" : "cloud.fog.fill")
        let state: String = entry.clarity >= 1 ? L("map.state.clear")
            : (entry.clarity >= 0.5 ? L("map.state.thin") : L("map.state.fog"))
        return HStack(spacing: 12) {
            Image(systemName: symbol)
                .foregroundStyle(Color.terracotta)
                .frame(width: 28)
                .accessibilityLabel(Text(state))
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.name)
                    .font(.cozy(17, relativeTo: .headline).weight(.bold))
                Text(L("map.progress", entry.met, entry.total))
                    .font(.cozy(13, relativeTo: .footnote))
            }
        }
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
    }

    private var elsewhere: some View {
        let revealed = Exploration.dreamlandRevealed(book: game.book)
        let hasSea = library.sounds.contains { MapPlace.isAtSea($0) }
        return Section {
            if hasSea {
                NavigationLink(value: MapPlace.sea) {
                    Label(L("map.sea.title"), systemImage: "water.waves")
                        .frame(minHeight: 44)
                }
                .gameRow()
            }
            NavigationLink(value: MapPlace.dreamland) {
                Label(revealed ? L("map.dreamland.title") : L("map.dreamland.mystery"),
                      systemImage: revealed ? "moon.stars.fill" : "cloud.fog.fill")
                    .frame(minHeight: 44)
            }
            .gameRow()
        } header: {
            Text(L("map.list.elsewhere"))
                .foregroundStyle(Color.onSky)
        }
    }
}
