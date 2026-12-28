import SwiftUI

/// Shown after the App Store confirms a purchase or a restore: the padlock springs open
/// and what was gained flies out of it.
private struct UnlockOverlay: ViewModifier {
    @EnvironmentObject private var purchases: PurchaseStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .overlay {
                if let unlock = purchases.unlocked {
                    UnlockMomentView(unlock: unlock) { purchases.unlocked = nil }
                        .id(unlock.id)
                        .transition(.opacity)
                }
            }
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.3), value: purchases.unlocked?.id)
    }
}

extension View {
    /// Add to the root and to any sheet that can buy something.
    func unlockMoment() -> some View { modifier(UnlockOverlay()) }
}

private struct UnlockMomentView: View {
    let unlock: PurchaseStore.Unlock
    let onDone: () -> Void

    @EnvironmentObject private var library: Library
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isOpen = false
    @State private var isOut = false

    /// Voices the purchase opened.
    private var voices: [SoundItem] {
        let bought = Entitlements(owned: unlock.productIDs)
        return library.sounds.filter { $0.tier == .pass && bought.isUnlocked($0) }
    }

    var body: some View {
        ZStack {
            Color.nightTop.opacity(0.9)
                .ignoresSafeArea()
                .accessibilityHidden(true)

            GeometryReader { geometry in
                ScrollView {
                    card
                        .padding(24)
                        .frame(maxWidth: .infinity, minHeight: geometry.size.height)
                }
            }
        }
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { onDone() }
        .task {
            if reduceMotion {
                isOpen = true
                isOut = true
            } else {
                // A restore is something already owned, so it gets to the point sooner.
                try? await Task.sleep(for: .milliseconds(unlock.restored ? 150 : 400))
                withAnimation(.spring(response: 0.4, dampingFraction: 0.5)) { isOpen = true }
                try? await Task.sleep(for: .milliseconds(unlock.restored ? 150 : 350))
                isOut = true
            }
            AccessibilityNotification.Announcement(title).post()
        }
    }

    private var title: String { L(unlock.restored ? "unlock.restored" : "unlock.title") }

    private var card: some View {
        VStack(spacing: 16) {
            padlock
            if !voices.isEmpty { fan }
            Text(title)
                .font(.display(30, relativeTo: .largeTitle))
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            gained
            Button(action: onDone) {
                Text(L("collect.done"))
                    .font(.cozy(18, relativeTo: .headline).weight(.bold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .gameFace(in: Capsule())
            }
            .buttonStyle(.game)
        }
        .foregroundStyle(Color.ink)
        .padding(24)
        .frame(maxWidth: 360)
        .paperCard(radius: 32)
    }

    private var padlock: some View {
        ZStack(alignment: .bottom) {
            Shackle()
                .stroke(Color.ink, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                .frame(width: 44, height: 48)
                // Lifts and swings on its right leg.
                .rotationEffect(.degrees(isOpen && !reduceMotion ? 32 : 0), anchor: .bottomTrailing)
                .offset(y: isOpen ? -46 : -34)
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.sunrise)
                .overlay {
                    RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.ink, lineWidth: 3)
                }
                .overlay {
                    Image(systemName: isOpen ? "waveform" : "lock.fill")
                        .font(.system(size: 26, weight: .bold))
                        .foregroundStyle(Color.plum)
                        .contentTransition(.symbolEffect(.replace))
                }
                .frame(width: 72, height: 56)
                .scaleEffect(isOpen && !reduceMotion ? 1.08 : 1)
        }
        .frame(height: 108, alignment: .bottom)
        .accessibilityHidden(true)
    }

    /// Stamps, not photos, so no mystery voice is given away.
    private var fan: some View {
        // One of each kind first, so a mixed pack doesn't show the same stamp five times.
        var kinds = Set<String>()
        let lead = voices.filter { kinds.insert($0.category.stampSymbol).inserted }
        let shown = Array((lead + voices.filter { voice in !lead.contains { $0.id == voice.id } }).prefix(5))
        return HStack(spacing: -8) {
            ForEach(Array(shown.enumerated()), id: \.element.id) { index, item in
                let place = Double(index) - Double(shown.count - 1) / 2
                Image(systemName: item.category.stampSymbol)
                    .font(.system(size: 22))
                    .foregroundStyle(Color.white)
                    .frame(width: 52, height: 52)
                    .background(LinearGradient(colors: item.category.colors,
                                               startPoint: .topLeading, endPoint: .bottomTrailing), in: Circle())
                    .overlay { Circle().strokeBorder(Color.ink, lineWidth: 2) }
                    .rotationEffect(.degrees(isOut ? place * 9 : 0))
                    .offset(y: isOut ? place * place * 4 : -60)
                    .scaleEffect(isOut ? 1 : 0.2)
                    .opacity(isOut ? 1 : 0)
                    .animation(reduceMotion ? nil : .tap.delay(Double(index) * 0.05), value: isOut)
            }
        }
        .frame(height: 76)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var gained: some View {
        if !voices.isEmpty {
            CountUp(value: voices.count) { L("unlock.voices", $0) }
                .font(.cozy(18, relativeTo: .headline).weight(.bold))
                .multilineTextAlignment(.center)
        }
        if unlock.productIDs.contains(ProductID.lanterns) {
            consumable(L("collect.paywall.lanterns", ProductID.lanternsPerPurchase), symbol: "flame.fill")
        }
        if unlock.productIDs.contains(ProductID.hints) {
            consumable(L("collect.paywall.hints", ProductID.hintsPerPurchase), symbol: "lightbulb.fill")
        }
    }

    private func consumable(_ text: String, symbol: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .foregroundStyle(Color.terracotta)
                .symbolEffect(.bounce, value: isOut)
            Text(text)
        }
        .font(.cozy(18, relativeTo: .headline).weight(.bold))
    }
}

/// The hoop of a padlock.
private struct Shackle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let radius = rect.width / 2
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + radius))
        path.addArc(center: CGPoint(x: rect.midX, y: rect.minY + radius), radius: radius,
                    startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        return path
    }
}
