import SwiftUI

/// The front porch: a greeting, today's visitor, the World Pass and the eight habitats.
struct HomeView: View {
    @EnvironmentObject private var library: Library
    @EnvironmentObject private var game: GameStore
    @EnvironmentObject private var purchases: PurchaseStore
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var showingPaywall = false

    private var columns: [GridItem] {
        let column = GridItem(.flexible(), spacing: 14, alignment: .top)
        return typeSize.isAccessibilitySize ? [column] : [column, column]
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    visitorLink
                    if !purchases.entitlements.hasWorldPass {
                        worldPassButton
                    }
                    LazyVGrid(columns: columns, spacing: 14) {
                        ForEach(SoundCategory.allCases) { category in
                            habitatLink(category)
                                .riseOnScroll()
                        }
                    }
                }
                .padding()
            }
            .nightSky()
            .navigationTitle(L("shell.app.name"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        SettingsView()
                    } label: {
                        Image(systemName: "gearshape.fill")
                    }
                    .accessibilityLabel(L("shell.settings.title"))
                }
            }
            .navigationDestination(for: SoundCategory.self) { HabitatView(category: $0) }
            .navigationDestination(for: SoundItem.self) { CritterCardScreen(item: $0) }
        }
        .sheet(isPresented: $showingPaywall) { PaywallView() }
    }

    /// Picked from the voices you can hear, so the visitor is never behind a lock.
    @ViewBuilder
    private var visitorLink: some View {
        let open: [SoundItem] = library.sounds.filter { purchases.entitlements.isUnlocked($0) }
        if let visitor = Flavor.todaysVisitor(from: open) {
            let isMet: Bool = game.book.has(visitor.id)
            let name: String = isMet ? library.name(visitor) : L("shell.mystery")
            let line: String = isMet ? Flavor.mood(for: visitor)
                : L("shell.mystery.waiting", visitor.category.habitat)
            NavigationLink(value: visitor) {
                VisitorCard(item: visitor, isMet: isMet, name: name, line: line)
            }
            .buttonStyle(.game)
            .accessibilityLabel(L("shell.visitor.a11y", name, line))
            .accessibilityHint(L("shell.card.hint"))
        }
    }

    private var worldPassButton: some View {
        Button {
            showingPaywall = true
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "globe")
                    .font(.system(size: 34))
                    .foregroundStyle(Color.terracotta)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(L("shell.pass.title"))
                        .font(.display(20, relativeTo: .title3))
                    Text(L("shell.pass.subtitle"))
                        .font(.cozy(14, relativeTo: .footnote))
                    if let price = purchases.price(ProductID.worldPass) {
                        Text(price)
                            .font(.cozy(15, relativeTo: .subheadline).weight(.bold))
                    }
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.forward")
                    .accessibilityHidden(true)
            }
            .foregroundStyle(Color.ink)
            .padding(16)
            .paperCard()
            .contentShape(Rectangle())
        }
        .buttonStyle(.game)
    }

    private func habitatLink(_ category: SoundCategory) -> some View {
        let progress = game.book.progress(in: library.sounds(in: category))
        return NavigationLink(value: category) {
            HabitatCard(category: category, collected: progress.collected, total: progress.total)
        }
        .buttonStyle(.game)
        .accessibilityLabel(L("shell.habitat.a11y", category.habitat, category.title))
        .accessibilityValue(L("shell.progress.collected", progress.collected, progress.total))
    }

    private var greeting: String {
        switch Calendar.current.component(.hour, from: Date()) {
        case 5..<12: L("shell.greeting.morning")
        case 12..<18: L("shell.greeting.afternoon")
        default: L("shell.greeting.evening")
        }
    }

    private var header: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 12))
        return VStack(spacing: 0) {
            layout {
                PipView(mood: .happy, size: 96)
                    .pokeable()
                VStack(alignment: .leading, spacing: 4) {
                    Text(greeting)
                        .font(.display(30, relativeTo: .largeTitle))
                        .accessibilityAddTraits(.isHeader)
                    Text(L("shell.home.subtitle"))
                        .font(.cozy(16, relativeTo: .subheadline))
                }
                .foregroundStyle(Color.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(16)

            WaveView(colors: [.sunrise, .peach, .sky], amplitude: 10, speed: 0.8)
                .frame(height: 48)
        }
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .paperCard(radius: 28)
    }
}

private struct VisitorCard: View {
    let item: SoundItem
    let isMet: Bool
    let name: String
    let line: String
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 14))
        layout {
            CritterPhoto(item: item, revealed: isMet)
                .frame(width: 84, height: 84)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            VStack(alignment: .leading, spacing: 4) {
                Text(L("shell.visitor.title"))
                    .font(.cozy(13, relativeTo: .caption))
                Text(name)
                    .font(.display(22, relativeTo: .title2))
                Text(line)
                    .font(.cozy(15, relativeTo: .subheadline))
            }
            .multilineTextAlignment(.leading)
            .foregroundStyle(Color.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .paperCard()
    }
}

private struct HabitatCard: View {
    let category: SoundCategory
    let collected: Int
    let total: Int

    private var fraction: Double { total > 0 ? Double(collected) / Double(total) : 0 }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HabitatArt(category: category)
                .frame(height: 96)
                .frame(maxWidth: .infinity)
                .clipped()
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 6) {
                Text(category.habitat)
                    .font(.display(20, relativeTo: .title3))
                Text(category.title)
                    .font(.cozy(14, relativeTo: .footnote))
                HStack(spacing: 8) {
                    ProgressRing(value: fraction, color: category.foreground, lineWidth: 5)
                        .frame(width: 30, height: 30)
                    CountUp(value: collected) { L("shell.progress.of", $0, total) }
                        .font(.cozy(13, relativeTo: .caption))
                }
            }
            .multilineTextAlignment(.leading)
            .foregroundStyle(Color.ink)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .paperCard()
    }
}
