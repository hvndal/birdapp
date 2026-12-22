import SwiftUI

/// Three short pages that introduce Pip. Shown once, on first launch.
struct OnboardingView: View {
    let onDone: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var page = 0

    private struct Page: Identifiable {
        let id: Int
        let mood: PipMood
        let title: String
        let text: String
    }

    private let pages: [Page] = [
        Page(id: 0, mood: .happy, title: "Meet Pip",
             text: "Pip loves listening. Together you'll discover who's singing, humming and splashing out there."),
        Page(id: 1, mood: .listening, title: "Listen to the end",
             text: "Hear a sound all the way through and that critter joins your Sound Book."),
        Page(id: 2, mood: .excited, title: "Play to make friends",
             text: "Guess who's calling. The more you listen and recognise them, the closer you become."),
    ]

    private var isLast: Bool { page == pages.count - 1 }

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Spacer()
                Button("Skip", action: onDone)
                    .font(.cozy())
                    .foregroundStyle(Color.ink)
                    .padding(8)
                    .opacity(isLast ? 0 : 1)
                    .disabled(isLast)
                    .accessibilityHidden(isLast)
                    .accessibilityLabel("Skip introduction")
            }

            TabView(selection: $page) {
                ForEach(pages) { item in
                    pageView(item).tag(item.id)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .indexViewStyle(.page(backgroundDisplayMode: .always))

            Button {
                if isLast {
                    onDone()
                } else {
                    withAnimation(reduceMotion ? nil : .easeInOut) { page += 1 }
                }
            } label: {
                Text(isLast ? "Start" : "Next")
                    .font(.display(22))
                    .frame(maxWidth: .infinity)
                    .padding()
                    .foregroundStyle(Color.plum)
                    .background(Color.sunrise, in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding()
        .background(Color.cream.ignoresSafeArea())
    }

    private func pageView(_ item: Page) -> some View {
        ScrollView {
            VStack(spacing: 20) {
                PipView(mood: item.mood, size: 160)
                Text(item.title)
                    .font(.display(32, relativeTo: .largeTitle))
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                Text(item.text)
                    .font(.cozy(19))
                    .multilineTextAlignment(.center)
            }
            .foregroundStyle(Color.ink)
            .frame(maxWidth: .infinity)
            .padding(.horizontal)
            .padding(.top, 32)
            .padding(.bottom, 56)
        }
    }
}
