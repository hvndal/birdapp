import SwiftUI

/// The front porch: a greeting, today's visitor and the eight habitats.
struct HomeView: View {
    @EnvironmentObject private var library: Library
    @EnvironmentObject private var soundBook: SoundBookStore
    @Environment(\.dynamicTypeSize) private var typeSize

    private var columns: [GridItem] {
        let column = GridItem(.flexible(), spacing: 14, alignment: .top)
        return typeSize.isAccessibilitySize ? [column] : [column, column]
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header

                    if let visitor = Flavor.todaysVisitor(from: library.sounds) {
                        let isMet = soundBook.book.level(for: visitor.id) != .unmet
                        let name = isMet ? visitor.name : "A mystery voice"
                        let line = isMet ? Flavor.mood(for: visitor)
                            : "Someone in the \(visitor.category.habitat) is waiting to meet you."
                        NavigationLink(value: visitor) {
                            VisitorCard(item: visitor, name: name, line: line)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Today's visitor: \(name). \(line)")
                        .accessibilityHint("Opens this critter's card")
                    }

                    LazyVGrid(columns: columns, spacing: 14) {
                        ForEach(SoundCategory.allCases) { category in
                            habitatLink(category)
                        }
                    }

                    NavigationLink {
                        CreditsView()
                    } label: {
                        Text("Credits and licences")
                            .font(.cozy(15, relativeTo: .footnote))
                            .underline()
                            .foregroundStyle(Color.ink)
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                }
                .padding()
            }
            .background(Color.cream.ignoresSafeArea())
            .navigationTitle("WildEar")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: SoundCategory.self) { HabitatView(category: $0) }
            .navigationDestination(for: SoundItem.self) { CritterCardScreen(item: $0) }
        }
    }

    private func habitatLink(_ category: SoundCategory) -> some View {
        let progress = soundBook.book.progress(in: library.sounds(in: category))
        return NavigationLink(value: category) {
            HabitatCard(category: category, collected: progress.collected, total: progress.total)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(category.habitat), \(category.title)")
        .accessibilityValue("\(progress.collected) of \(progress.total) collected")
    }

    private var greeting: String {
        switch Calendar.current.component(.hour, from: Date()) {
        case 5..<12: "Good morning"
        case 12..<18: "Good afternoon"
        default: "Good evening"
        }
    }

    private var header: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 12))
        return VStack(spacing: 0) {
            layout {
                PipView(mood: .happy, size: 96)
                VStack(alignment: .leading, spacing: 4) {
                    Text(greeting)
                        .font(.display(30, relativeTo: .largeTitle))
                        .accessibilityAddTraits(.isHeader)
                    Text("Who shall we listen for today?")
                        .font(.cozy(16, relativeTo: .subheadline))
                }
                .foregroundStyle(Color.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(16)

            WaveView(colors: [.sunrise, .peach, .sky], amplitude: 10, speed: 0.8)
                .frame(height: 48)
        }
        .background(Color.paper)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
    }
}

private struct VisitorCard: View {
    let item: SoundItem
    let name: String
    let line: String
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 14))
        layout {
            HabitatArt(category: item.category)
                .frame(width: 84, height: 84)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text("Today's visitor")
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
                    ProgressRing(value: fraction, color: category.colors.first ?? .moss, lineWidth: 5)
                        .frame(width: 30, height: 30)
                    Text("\(collected) of \(total)")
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
