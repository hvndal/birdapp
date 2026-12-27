import SwiftUI

/// The Play tab: choose "Guess who" or "Flip cards", and see how many of Pip's Hints are left.
struct PlayScreen: View {
    @EnvironmentObject private var game: GameStore

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    PipView(mood: .happy, size: 120)
                        .pokeable()
                    Text(L("play.hub.intro"))
                        .font(.display(24, relativeTo: .title2))
                        .multilineTextAlignment(.center)
                        .accessibilityAddTraits(.isHeader)
                    quizLink
                    cardsLink
                    hintBalance
                }
                .padding()
            }
            .nightSky()
            .navigationTitle(L("play.title"))
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var quizLink: some View {
        NavigationLink {
            QuizView()
        } label: {
            GameChoice(title: L("play.quiz.title"), subtitle: L("play.quiz.subtitle"),
                       symbol: "questionmark.bubble.fill", tint: Color.sunrise)
        }
        .buttonStyle(.game)
    }

    private var cardsLink: some View {
        NavigationLink {
            FlashcardsView()
        } label: {
            GameChoice(title: L("play.cards.title"), subtitle: L("play.cards.subtitle"),
                       symbol: "rectangle.on.rectangle.angled", tint: Color.sky)
        }
        .buttonStyle(.game)
    }

    private var hintBalance: some View {
        HStack(spacing: 12) {
            Image(systemName: "lightbulb.fill")
                .font(.system(size: 26))
                .foregroundStyle(Color.terracotta)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                CountUp(value: game.wallet.hints) { L("play.hints.balance", $0) }
                    .font(.cozy(17).weight(.bold))
                Text(L("play.hints.earn", Wallet.rightAnswersPerHint))
                    .font(.cozy(14, relativeTo: .footnote))
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .paperCard(radius: 20)
        .accessibilityElement(children: .combine)
    }
}

private struct GameChoice: View {
    let title: String
    let subtitle: String
    let symbol: String
    let tint: Color

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 28))
                .foregroundStyle(Color.plum)
                .frame(width: 64, height: 64)
                .background(tint, in: Circle())
                .overlay { Circle().strokeBorder(Color.ink, lineWidth: 3) }
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.display(22, relativeTo: .title2))
                Text(subtitle)
                    .font(.cozy(15, relativeTo: .subheadline))
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            Image(systemName: "chevron.forward")
                .accessibilityHidden(true)
        }
        .foregroundStyle(Color.ink)
        .padding(16)
        .frame(maxWidth: .infinity)
        .paperCard()
        .contentShape(Rectangle())
    }
}

/// Who the games may ask about: critters already met and not locked, so no name is ever spoiled.
@MainActor
enum PlayPool {
    static func critters(library: Library, game: GameStore, purchases: PurchaseStore) -> [SoundItem] {
        let book: SoundBook = game.book
        let entitlements: Entitlements = purchases.entitlements
        return library.sounds.filter { book.has($0.id) && entitlements.isUnlocked($0) }
    }
}

/// Pip with a short message: the games' empty and finished states.
struct PlayMessageCard: View {
    let mood: PipMood
    let title: String
    let text: String

    var body: some View {
        VStack(spacing: 12) {
            PipView(mood: mood, size: 130)
            Text(title)
                .font(.display(22, relativeTo: .title2))
            Text(text)
                .font(.cozy(16))
        }
        .multilineTextAlignment(.center)
        .foregroundStyle(Color.ink)
        .padding(24)
        .frame(maxWidth: .infinity)
        .paperCard()
    }
}
