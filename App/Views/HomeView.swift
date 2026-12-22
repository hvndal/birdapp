import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var library: Library

    private let columns = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header

                    LazyVGrid(columns: columns, spacing: 14) {
                        ForEach(SoundCategory.allCases) { category in
                            NavigationLink(value: category) {
                                CategoryCard(category: category, count: library.sounds(in: category).count)
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    NavigationLink {
                        QuizView(pool: library.sounds)
                    } label: {
                        Label("Guess the sound", systemImage: "questionmark.bubble.fill")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(.pink.gradient, in: RoundedRectangle(cornerRadius: 20))
                            .foregroundStyle(.white)
                    }

                    NavigationLink {
                        CreditsView()
                    } label: {
                        Text("Credits & licences")
                            .font(.footnote)
                            .frame(maxWidth: .infinity)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding()
            }
            .navigationDestination(for: SoundCategory.self) { CategoryView(category: $0) }
            .navigationBarTitleDisplayMode(.inline)
            .background(Color(.systemGroupedBackground))
        }
    }

    private var header: some View {
        ZStack(alignment: .bottomLeading) {
            WaveView(colors: [.cyan, .purple, .pink], amplitude: 16)
                .frame(height: 140)
                .clipShape(RoundedRectangle(cornerRadius: 28))
                .background(
                    LinearGradient(colors: [.indigo.opacity(0.9), .purple.opacity(0.8)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: 28)
                )
            VStack(alignment: .leading, spacing: 2) {
                Text("WildEar")
                    .font(.system(.largeTitle, design: .rounded, weight: .heavy))
                Text("Tap a world. Hear who lives there.")
                    .font(.subheadline)
            }
            .foregroundStyle(.white)
            .padding(18)
        }
    }
}

struct CategoryCard: View {
    let category: SoundCategory
    let count: Int

    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 24)
                .fill(LinearGradient(colors: category.colors,
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
            WaveView(colors: [.white, .white.opacity(0.7), .white.opacity(0.5)], amplitude: 8, speed: 0.8)
                .frame(height: 60)
                .frame(maxHeight: .infinity, alignment: .bottom)
                .clipShape(RoundedRectangle(cornerRadius: 24))
            VStack(alignment: .leading, spacing: 4) {
                Text(category.emoji).font(.system(size: 38))
                Text(category.title)
                    .font(.system(.title3, design: .rounded, weight: .bold))
                Text(category.tagline)
                    .font(.caption)
                    .lineLimit(2)
                Text(count == 1 ? "1 sound" : "\(count) sounds")
                    .font(.caption2.weight(.semibold))
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(.black.opacity(0.2), in: Capsule())
            }
            .foregroundStyle(.white)
            .padding(14)
        }
        .frame(height: 170)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(category.title), \(count) sounds")
    }
}
