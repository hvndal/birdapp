import SwiftUI

/// A small padlock on anything that needs the World Pass or a continent pack.
struct LockedBadge: View {
    var body: some View {
        Image(systemName: "lock.fill")
            .font(.footnote.weight(.bold))
            .foregroundStyle(Color.plum)
            .padding(6)
            .background(Color.sunrise, in: Circle())
            .overlay { Circle().strokeBorder(Color.ink, lineWidth: 1.5) }
            .accessibilityLabel(L("collect.locked"))
    }
}

/// One-time unlocks and earnable consumables. Present it as a sheet.
/// Prices come from the App Store only; none are written in the app.
struct PaywallView: View {
    /// The continent the player was looking at, or nil to offer every pack.
    var continent: Continent?

    @EnvironmentObject private var library: Library
    @EnvironmentObject private var game: GameStore
    @EnvironmentObject private var purchases: PurchaseStore
    @Environment(\.dismiss) private var dismiss
    @State private var noticeKey: String?

    init(continent: Continent? = nil) {
        self.continent = continent
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    header
                    // Never sell a pass that would unlock nothing.
                    if passCount(nil) > 0 || purchases.entitlements.hasWorldPass { worldPass }
                    packs
                    consumables
                    footer
                }
                .padding()
            }
            .nightSky()
            .navigationTitle(L("collect.paywall.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("collect.close")) { dismiss() }
                }
            }
        }
        .unlockMoment()
        .gameScreen()
        .task { await purchases.loadProducts() }
        // An alert on the root view cannot appear over this sheet, so store messages are shown here.
        .onChange(of: purchases.messageKey) { _, key in
            guard let key else { return }
            noticeKey = key
            purchases.messageKey = nil
        }
        .alert(noticeText, isPresented: noticeShown) {
            Button(L("collect.ok")) { noticeKey = nil }
        }
    }

    private var noticeText: String {
        guard let noticeKey else { return "" }
        return L(noticeKey)
    }

    private var noticeShown: Binding<Bool> {
        Binding(get: { noticeKey != nil }, set: { shown in
            if !shown { noticeKey = nil }
        })
    }

    // MARK: - Sections

    private var header: some View {
        let free = library.sounds.filter { $0.tier == .free }.count
        return VStack(spacing: 10) {
            PipView(mood: .excited, size: 96)
                .accessibilityHidden(true)
            Text(L("collect.paywall.headline"))
                .font(.display(26))
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            Text(L("collect.paywall.promise"))
                .font(.cozy(17).weight(.bold))
                .multilineTextAlignment(.center)
            Text(L("collect.paywall.free", free, library.sounds.count))
                .font(.cozy(15, relativeTo: .subheadline))
                .multilineTextAlignment(.center)
        }
    }

    private var worldPass: some View {
        offer(id: ProductID.worldPass,
              title: L("collect.paywall.worldPass"),
              detail: L("collect.paywall.worldPass.detail", passCount(nil)),
              symbol: "globe")
    }

    /// Only packs that actually unlock something are offered.
    private var packContinents: [Continent] {
        let wanted: [Continent] = continent.map { [$0] } ?? Continent.land
        return wanted.filter { ProductID.pack($0) != nil && passCount($0) > 0 }
    }

    @ViewBuilder
    private var packs: some View {
        // The sea and Dreamland have no pack of their own.
        if let continent, ProductID.pack(continent) == nil, passCount(nil) > 0 {
            Text(L("collect.paywall.worldOnly"))
                .font(.cozy(15, relativeTo: .subheadline))
                .multilineTextAlignment(.center)
        }
        ForEach(packContinents) { land in
            packCard(land)
        }
    }

    @ViewBuilder
    private func packCard(_ land: Continent) -> some View {
        if let id = ProductID.pack(land) {
            offer(id: id,
                  title: L("collect.paywall.pack", land.title),
                  detail: L("collect.paywall.pack.detail", passCount(land)),
                  symbol: "map.fill")
        }
    }

    private var consumables: some View {
        VStack(spacing: 16) {
            offer(id: ProductID.lanterns,
                  title: L("collect.paywall.lanterns", ProductID.lanternsPerPurchase),
                  detail: L("collect.paywall.lanterns.detail", Wallet.crittersPerLantern, game.wallet.lanterns),
                  symbol: "flame.fill")
            offer(id: ProductID.hints,
                  title: L("collect.paywall.hints", ProductID.hintsPerPurchase),
                  detail: L("collect.paywall.hints.detail", Wallet.rightAnswersPerHint, game.wallet.hints),
                  symbol: "lightbulb.fill")
        }
    }

    private var footer: some View {
        VStack(spacing: 8) {
            Button {
                Task { await purchases.restore() }
            } label: {
                Text(L("collect.paywall.restore"))
                    .opacity(purchases.isBusy && purchases.pendingID == nil ? 0 : 1)
                    .overlay {
                        if purchases.isBusy && purchases.pendingID == nil { SoundBars(color: .onSky) }
                    }
                    .font(.cozy(16).weight(.bold))
                    .underline()
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.game)
            .disabled(purchases.isBusy)
            Text(L("collect.paywall.footnote"))
                .font(.cozy(13, relativeTo: .footnote))
                .multilineTextAlignment(.center)
            HStack(spacing: 16) {
                if let privacyURL = URL(string: "https://www.mander.tech/apps/wildear/privacy") {
                    Link("Privacy Policy", destination: privacyURL)
                }
                if let termsURL = URL(string: "https://www.mander.tech/apps/wildear/terms") {
                    Link("Terms of Use", destination: termsURL)
                }
            }
            .font(.cozy(13, relativeTo: .footnote).weight(.semibold))
            .underline()
            .foregroundStyle(Color.onSky)
        }
    }

    // MARK: - Pieces

    /// How many voices sit behind the paywall, everywhere or on one continent.
    private func passCount(_ land: Continent?) -> Int {
        library.sounds.filter { $0.tier == .pass && (land == nil || $0.continent == land) }.count
    }

    private func offer(id: String, title: String, detail: String, symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: symbol)
                    .font(.title2)
                    .foregroundStyle(Color.terracotta)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.display(20, relativeTo: .title3))
                    Text(detail)
                        .font(.cozy(15, relativeTo: .subheadline))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            purchaseControl(id: id, title: title)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .paperCard()
    }

    private func ownedLabel(_ id: String) -> String? {
        if purchases.entitlements.owned.contains(id) { return L("collect.paywall.owned") }
        if purchases.entitlements.hasWorldPass && ProductID.packs.contains(id) {
            return L("collect.paywall.included")
        }
        return nil
    }

    @ViewBuilder
    private func purchaseControl(id: String, title: String) -> some View {
        if let owned = ownedLabel(id) {
            Label(owned, systemImage: "checkmark.circle.fill")
                .font(.cozy(16, relativeTo: .callout).weight(.bold))
                .frame(maxWidth: .infinity, minHeight: 44)
        } else {
            buyButton(id: id, title: title)
        }
    }

    private func buyButton(id: String, title: String) -> some View {
        let price: String? = purchases.price(id)
        let shown: String = price ?? L("collect.paywall.pricePlaceholder")
        let spoken: String
        if let price {
            spoken = L("collect.paywall.buy", title, price)
        } else {
            spoken = L("collect.paywall.buyNoPrice", title)
        }
        return Button {
            Task { await purchases.buy(id) }
        } label: {
            Group {
                if purchases.pendingID == id {
                    SoundBars()
                } else if price == nil && purchases.isLoadingPrices {
                    // A price-sized blank until the App Store answers.
                    Capsule()
                        .fill(Color.plum.opacity(0.2))
                        .frame(width: 72, height: 16)
                        .overlay { Shimmer().clipShape(Capsule()) }
                } else {
                    Text(shown)
                }
            }
                .font(.cozy(17, relativeTo: .headline).weight(.bold))
                .multilineTextAlignment(.center)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, minHeight: 48)
                .gameFace(in: Capsule())
        }
        .buttonStyle(.game)
        .disabled(purchases.isBusy)
        .accessibilityLabel(spoken)
    }
}
