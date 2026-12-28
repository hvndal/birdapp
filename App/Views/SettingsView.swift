import SwiftUI

/// Home country, purchases, the wallet, credits and privacy.
/// Push it onto an existing NavigationStack; it does not make its own.
struct SettingsView: View {
    @EnvironmentObject private var library: Library
    @EnvironmentObject private var game: GameStore
    @EnvironmentObject private var purchases: PurchaseStore
    @State private var showingPaywall = false
    @AppStorage("wildear.crt") private var crt = true
    @AppStorage(UISound.settingKey) private var sounds = true

    private var homeName: String {
        guard let code = game.exploration.homeCountry else { return L("shell.country.none") }
        return HomeCountryPicker.displayName(code: code, in: library.map.countries)
    }

    var body: some View {
        List {
            homeSection
            purchaseSection
            walletSection
            aboutSection
        }
        .scrollContentBackground(.hidden)
        .nightSky()
        .navigationTitle(L("shell.settings.title"))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showingPaywall) { PaywallView() }
    }

    private var homeSection: some View {
        Section {
            Group {
            NavigationLink {
                HomeCountryPicker(countries: library.map.countries,
                                  selected: game.exploration.homeCountry) { code in
                    game.setHomeCountry(code)
                }
            } label: {
                LabeledContent(L("shell.settings.country"), value: homeName)
            }
            }
            .gameRow()
        } header: {
            Text(L("shell.settings.home"))
                .foregroundStyle(Color.onSky)
        } footer: {
            Text(L("shell.settings.home.footer"))
                .foregroundStyle(Color.onSky)
        }
    }

    private var purchaseSection: some View {
        Section {
            Group {
            if purchases.entitlements.hasWorldPass {
                Label(L("shell.pass.owned"), systemImage: "checkmark.seal.fill")
            } else {
                Button {
                    showingPaywall = true
                } label: {
                    Label(L("shell.pass.title"), systemImage: "globe")
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                }
            }
            Button {
                Task { await purchases.restore() }
            } label: {
                HStack {
                    Label(L("shell.settings.restore"), systemImage: "arrow.clockwise")
                    Spacer()
                    if purchases.isBusy && purchases.pendingID == nil { SoundBars(color: .ink) }
                }
                .frame(minHeight: 44)
            }
            .disabled(purchases.isBusy)
            }
            .gameRow()
        } header: {
            Text(L("shell.settings.purchases"))
                .foregroundStyle(Color.onSky)
        } footer: {
            Text(L("shell.settings.purchases.footer"))
                .foregroundStyle(Color.onSky)
        }
    }

    private var walletSection: some View {
        Section {
            Group {
            walletRow(title: L("shell.wallet.lanterns"), symbol: "flame.fill",
                      count: game.wallet.lanterns,
                      detail: L("shell.wallet.lanterns.earn", Wallet.crittersPerLantern))
            walletRow(title: L("shell.wallet.hints"), symbol: "lightbulb.fill",
                      count: game.wallet.hints,
                      detail: L("shell.wallet.hints.earn", Wallet.rightAnswersPerHint))
            // The shop also sells both, for World Pass owners too.
            Button {
                showingPaywall = true
            } label: {
                Label(L("shell.wallet.more"), systemImage: "bag.fill")
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            }
            }
            .gameRow()
        } header: {
            Text(L("shell.wallet.title"))
                .foregroundStyle(Color.onSky)
        } footer: {
            Text(L("shell.wallet.footer"))
                .foregroundStyle(Color.onSky)
        }
    }

    private func walletRow(title: String, symbol: String, count: Int, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label(title, systemImage: symbol)
                Spacer()
                Text(count, format: .number)
                    .font(.display(20, relativeTo: .title3))
            }
            Text(detail)
                .font(.cozy(14, relativeTo: .footnote))
        }
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
    }

    /// Nil until project.yml has the number App Store Connect gives the app.
    private static var reviewURL: URL? {
        guard let id = Bundle.main.object(forInfoDictionaryKey: "AppStoreID") as? String, !id.isEmpty else {
            return nil
        }
        return URL(string: "https://apps.apple.com/app/id\(id)?action=write-review")
    }

    private var aboutSection: some View {
        Section {
            Group {
            NavigationLink {
                CreditsView()
            } label: {
                Label(L("shell.settings.credits"), systemImage: "heart.fill")
                    .frame(minHeight: 44)
            }
            VStack(alignment: .leading, spacing: 6) {
                Label(L("shell.settings.privacy"), systemImage: "lock.shield.fill")
                Text(L("shell.settings.privacy.text"))
                    .font(.cozy(14, relativeTo: .footnote))
            }
            .padding(.vertical, 4)
            .accessibilityElement(children: .combine)
            if let privacyURL = URL(string: "https://www.mander.tech/apps/wildear/privacy") {
                Link(destination: privacyURL) {
                    Label("Privacy Policy", systemImage: "hand.raised.fill")
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                }
            }
            if let termsURL = URL(string: "https://www.mander.tech/apps/wildear/terms") {
                Link(destination: termsURL) {
                    Label("Terms of Use", systemImage: "doc.text.fill")
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                }
            }
            Toggle(isOn: $sounds) {
                Label(L("shell.settings.sounds"), systemImage: "speaker.wave.2.fill")
            }
            .frame(minHeight: 44)
            Toggle(isOn: $crt) {
                Label(L("map.crt"), systemImage: "tv.fill")
            }
            .frame(minHeight: 44)
            if let url = Self.reviewURL {
                Link(destination: url) {
                    Label(L("shell.settings.rate"), systemImage: "star.fill")
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                }
            }
            }
            .gameRow()
        } header: {
            Text(L("shell.settings.about"))
                .foregroundStyle(Color.onSky)
        }
    }
}

/// A searchable list of countries, used by Settings and the introduction.
/// It dismisses itself once a choice is made.
struct HomeCountryPicker: View {
    let countries: [MapCountry]
    let selected: String?
    let onSelect: (String?) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var rows: [Row] = []

    private struct Row: Identifiable {
        let id: String
        let name: String
    }

    /// The country's name in the player's language, or the map's English name.
    static func displayName(code: String, in countries: [MapCountry]) -> String {
        let localized: String = countryName(code)
        if localized != code { return localized }
        return countries.first { $0.code == code }?.name ?? code
    }

    private var visibleRows: [Row] {
        guard !query.isEmpty else { return rows }
        return rows.filter { $0.name.localizedStandardContains(query) }
    }

    var body: some View {
        List {
            choice(name: L("shell.country.none"), code: nil)
            ForEach(visibleRows) { row in
                choice(name: row.name, code: row.id)
            }
        }
        .scrollContentBackground(.hidden)
        .nightSky()
        .searchable(text: $query, prompt: Text(L("shell.country.search")))
        .navigationTitle(L("shell.country.title"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: build)
    }

    private func choice(name: String, code: String?) -> some View {
        let isSelected = code == selected
        return Button {
            onSelect(code)
            dismiss()
        } label: {
            HStack {
                Text(name)
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark")
                        .accessibilityHidden(true)
                }
            }
            .foregroundStyle(Color.ink)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .gameRow()
    }

    private func build() {
        guard rows.isEmpty else { return }
        let named: [Row] = countries.map { country in
            let localized: String = countryName(country.code)
            return Row(id: country.code, name: localized == country.code ? country.name : localized)
        }
        rows = named.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}
