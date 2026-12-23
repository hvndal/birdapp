import SwiftUI

/// Home country, purchases, the wallet, credits and privacy.
/// Push it onto an existing NavigationStack; it does not make its own.
struct SettingsView: View {
    @EnvironmentObject private var library: Library
    @EnvironmentObject private var game: GameStore
    @EnvironmentObject private var purchases: PurchaseStore
    @State private var showingPaywall = false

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
        .foregroundStyle(Color.ink)
        .scrollContentBackground(.hidden)
        .background(Color.cream.ignoresSafeArea())
        .navigationTitle(L("shell.settings.title"))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showingPaywall) { PaywallView() }
    }

    private var homeSection: some View {
        Section {
            NavigationLink {
                HomeCountryPicker(countries: library.map.countries,
                                  selected: game.exploration.homeCountry) { code in
                    game.setHomeCountry(code)
                }
            } label: {
                LabeledContent(L("shell.settings.country"), value: homeName)
            }
        } header: {
            Text(L("shell.settings.home"))
        } footer: {
            Text(L("shell.settings.home.footer"))
        }
        .listRowBackground(Color.paper)
    }

    private var purchaseSection: some View {
        Section {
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
                    if purchases.isBusy { ProgressView() }
                }
                .frame(minHeight: 44)
            }
            .disabled(purchases.isBusy)
        } header: {
            Text(L("shell.settings.purchases"))
        } footer: {
            Text(L("shell.settings.purchases.footer"))
        }
        .listRowBackground(Color.paper)
    }

    private var walletSection: some View {
        Section {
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
        } header: {
            Text(L("shell.wallet.title"))
        } footer: {
            Text(L("shell.wallet.footer"))
        }
        .listRowBackground(Color.paper)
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

    private var aboutSection: some View {
        Section {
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
        } header: {
            Text(L("shell.settings.about"))
        }
        .listRowBackground(Color.paper)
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
        .background(Color.cream.ignoresSafeArea())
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
        .listRowBackground(Color.paper)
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
