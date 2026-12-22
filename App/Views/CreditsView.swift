import SwiftUI

extension Photo {
    /// The licence deed matching the photo's licence name. Plain public domain has none.
    var licenseDeedURL: URL? {
        let words = license.lowercased().replacingOccurrences(of: "-", with: " ")
            .split(separator: " ").map(String.init)
        if words.first == "cc0" { return URL(string: "https://creativecommons.org/publicdomain/zero/1.0/") }
        guard words.count >= 3, words[0] == "cc", words[1] == "by" else { return nil }
        let port: String = words.count > 3 ? words[3] + "/" : ""
        return URL(string: "https://creativecommons.org/licenses/by/\(words[2])/\(port)")
    }
}

/// CC BY needs visible attribution, so every recording and photo is listed here
/// with author, licence and source. The list is lazy and searchable.
struct CreditsView: View {
    @EnvironmentObject private var library: Library
    @EnvironmentObject private var game: GameStore
    @State private var query = ""

    private struct CreditGroup: Identifiable {
        let category: SoundCategory
        let items: [SoundItem]
        var id: SoundCategory { category }
    }

    private var groups: [CreditGroup] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return SoundCategory.allCases.compactMap { (category: SoundCategory) -> CreditGroup? in
            var items = library.sounds(in: category)
            if !needle.isEmpty { items = items.filter { matches($0, needle) } }
            return items.isEmpty ? nil : CreditGroup(category: category, items: items)
        }
    }

    /// Critters not met yet stay a mystery here too.
    private func displayName(_ item: SoundItem) -> String {
        game.book.has(item.id) ? library.name(item) : L("collect.mystery")
    }

    private func matches(_ item: SoundItem, _ needle: String) -> Bool {
        // A title often is the critter's name, so it is only searchable once met.
        let title: String? = game.book.has(item.id) ? item.originalTitle : nil
        let fields: [String?] = [displayName(item), title, item.author, item.license,
                                 item.photo?.author, item.photo?.license]
        return fields.contains { $0?.localizedStandardContains(needle) ?? false }
    }

    var body: some View {
        let shown = groups
        return List {
            if query.isEmpty {
                introSection
            } else if shown.isEmpty {
                Text(L("collect.credits.noMatches"))
                    .font(.cozy(15, relativeTo: .footnote))
                    .listRowBackground(Color.paper)
            }

            ForEach(shown) { group in
                Section {
                    ForEach(group.items) { item in
                        row(item)
                    }
                } header: {
                    Text(L("collect.credits.section", group.category.habitat, group.category.title))
                }
                .listRowBackground(Color.paper)
            }

            if query.isEmpty {
                mapSection
                fontsSection
            }
        }
        .foregroundStyle(Color.ink)
        .scrollContentBackground(.hidden)
        .background(Color.cream.ignoresSafeArea())
        .navigationTitle(L("collect.credits.title"))
        .searchable(text: $query, prompt: Text(L("collect.credits.search")))
    }

    private var introSection: some View {
        Section {
            Text(L("collect.credits.intro"))
                .font(.cozy(15, relativeTo: .footnote))
            Text(L("collect.credits.mystery"))
                .font(.cozy(15, relativeTo: .footnote))
        }
        .listRowBackground(Color.paper)
    }

    private func row(_ item: SoundItem) -> some View {
        let name = displayName(item)
        return VStack(alignment: .leading, spacing: 4) {
            Text(name)
                .font(.display(17, relativeTo: .headline))
            if let title = item.originalTitle {
                CreditTitle(title: title, hidden: !game.book.has(item.id))
            }
            Text(L("collect.recording.by", item.author, item.license))
            if let licenseURL = item.licenseURL {
                creditLink(L("collect.licenceTerms"), to: licenseURL,
                           spoken: L("collect.credits.licenceFor", name))
            }
            creditLink(L("collect.source"), to: item.sourceURL,
                       spoken: L("collect.credits.sourceFor", name))
            if let photo = item.photo {
                photoRows(photo, name: name)
            }
        }
        // Without this a tap anywhere in the row would fire every link.
        .buttonStyle(.borderless)
        .font(.cozy(14, relativeTo: .footnote))
    }

    @ViewBuilder
    private func photoRows(_ photo: Photo, name: String) -> some View {
        Text(L("collect.photo.by", photo.author, photo.license))
        if let deed = photo.licenseDeedURL {
            creditLink(L("collect.photo.licenceTerms"), to: deed,
                       spoken: L("collect.credits.photoLicenceFor", name))
        }
        creditLink(L("collect.photo.source"), to: photo.sourceURL,
                   spoken: L("collect.credits.photoSourceFor", name))
    }

    private func creditLink(_ title: String, to url: URL, spoken: String) -> some View {
        Link(destination: url) {
            Text(title)
                .underline()
                .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
        }
        .foregroundStyle(Color.ink)
        .accessibilityLabel(spoken)
    }

    private var mapSection: some View {
        Section {
            Text(L("collect.credits.map.text"))
                .font(.cozy(15, relativeTo: .footnote))
        } header: {
            Text(L("collect.credits.map"))
        }
        .listRowBackground(Color.paper)
    }

    private var fontsSection: some View {
        Section {
            Text(L("collect.credits.fonts.text"))
                .font(.cozy(15, relativeTo: .footnote))
            NavigationLink(L("collect.credits.fontLicence", "Sniglet")) {
                FontLicenseView(title: "Sniglet", resource: "OFL-Sniglet")
            }
            NavigationLink(L("collect.credits.fontLicence", "Quicksand")) {
                FontLicenseView(title: "Quicksand", resource: "OFL-Quicksand")
            }
        } header: {
            Text(L("collect.credits.fonts"))
        }
        .listRowBackground(Color.paper)
    }
}

/// The licence asks for the work's title. For an unmet critter it waits behind a warning.
private struct CreditTitle: View {
    let title: String
    let hidden: Bool

    @State private var revealed = false

    var body: some View {
        if hidden && !revealed {
            Button { revealed = true } label: {
                Text(L("collect.credits.showTitle"))
                    .underline()
                    .multilineTextAlignment(.leading)
                    .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .foregroundStyle(Color.ink)
        } else {
            Text(L("collect.originalTitle", title))
        }
    }
}

private struct FontLicenseView: View {
    let title: String
    let resource: String

    private var text: String {
        guard let url = Bundle.main.url(forResource: resource, withExtension: "txt"),
              let contents = try? String(contentsOf: url, encoding: .utf8) else {
            return L("collect.credits.fontMissing")
        }
        return contents
    }

    var body: some View {
        ScrollView {
            Text(text)
                .font(.cozy(14, relativeTo: .footnote))
                .foregroundStyle(Color.ink)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
        }
        .background(Color.cream.ignoresSafeArea())
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
