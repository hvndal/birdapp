import SwiftUI

/// A few short pages that introduce Pip, then an optional home country. Shown once, on first launch.
struct OnboardingView: View {
    let onDone: () -> Void

    @EnvironmentObject private var library: Library
    @EnvironmentObject private var game: GameStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var page = 0
    @State private var showingPicker = false

    private struct Page: Identifiable {
        let id: Int
        let mood: PipMood
        let title: String
        let text: String
    }

    private var pages: [Page] {
        [
            Page(id: 0, mood: .happy, title: L("shell.onboard.meet.title"), text: L("shell.onboard.meet.text")),
            Page(id: 1, mood: .listening, title: L("shell.onboard.listen.title"), text: L("shell.onboard.listen.text")),
            Page(id: 2, mood: .excited, title: L("shell.onboard.fog.title"), text: L("shell.onboard.fog.text")),
        ]
    }

    /// The home country page comes after the introduction pages.
    private var lastPage: Int { pages.count }
    private var isLast: Bool { page == lastPage }

    private var homeButtonTitle: String {
        guard let code = game.exploration.homeCountry else { return L("shell.onboard.home.choose") }
        return HomeCountryPicker.displayName(code: code, in: library.map.countries)
    }

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Spacer()
                Button(L("shell.onboard.skip"), action: onDone)
                    .font(.cozy())
                    .foregroundStyle(Color.ink)
                    .frame(minWidth: 44, minHeight: 44)
                    .opacity(isLast ? 0 : 1)
                    .disabled(isLast)
                    .accessibilityHidden(isLast)
                    .accessibilityLabel(L("shell.onboard.skip.a11y"))
            }

            TabView(selection: $page) {
                ForEach(pages) { item in
                    introPage(item).tag(item.id)
                }
                homePage.tag(lastPage)
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .indexViewStyle(.page(backgroundDisplayMode: .always))

            nextButton
        }
        .padding()
        .background(Color.cream.ignoresSafeArea())
        .sheet(isPresented: $showingPicker) { pickerSheet }
    }

    private var nextButton: some View {
        Button {
            if isLast {
                onDone()
            } else {
                withAnimation(reduceMotion ? nil : .easeInOut) { page += 1 }
            }
        } label: {
            Text(isLast ? L("shell.onboard.start") : L("shell.onboard.next"))
                .font(.display(22))
                .frame(maxWidth: .infinity)
                .padding()
                .foregroundStyle(Color.plum)
                .background(Color.sunrise, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func introPage(_ item: Page) -> some View {
        ScrollView {
            introContent(mood: item.mood, title: item.title, text: item.text)
                .padding(.horizontal)
                .padding(.top, 32)
                .padding(.bottom, 56)
        }
    }

    private var homePage: some View {
        ScrollView {
            VStack(spacing: 20) {
                introContent(mood: .happy, title: L("shell.onboard.home.title"),
                             text: L("shell.onboard.home.text"))
                if !library.map.countries.isEmpty {
                    homeButton
                }
            }
            .padding(.horizontal)
            .padding(.top, 32)
            .padding(.bottom, 56)
        }
    }

    private func introContent(mood: PipMood, title: String, text: String) -> some View {
        VStack(spacing: 20) {
            PipView(mood: mood, size: 160)
            Text(title)
                .font(.display(32, relativeTo: .largeTitle))
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            Text(text)
                .font(.cozy(19))
                .multilineTextAlignment(.center)
        }
        .foregroundStyle(Color.ink)
        .frame(maxWidth: .infinity)
    }

    private var homeButton: some View {
        Button {
            showingPicker = true
        } label: {
            Label(homeButtonTitle, systemImage: "house.fill")
                .font(.cozy(18, relativeTo: .headline).weight(.bold))
                .foregroundStyle(Color.ink)
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .frame(minHeight: 44)
                .paperCard()
        }
        .buttonStyle(.plain)
        .accessibilityHint(L("shell.onboard.home.hint"))
    }

    private var pickerSheet: some View {
        NavigationStack {
            HomeCountryPicker(countries: library.map.countries, selected: game.exploration.homeCountry) { code in
                game.setHomeCountry(code)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("shell.close")) { showingPicker = false }
                }
            }
        }
    }
}
