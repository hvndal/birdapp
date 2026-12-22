import SwiftUI

/// CC BY needs visible attribution, so every recording is listed here with author, licence and source.
struct CreditsView: View {
    @EnvironmentObject private var library: Library

    var body: some View {
        List {
            Section {
                Text("Every sound in WildEar is public domain, CC0 or CC BY. Thank you to the people who recorded them.")
                    .font(.footnote)
            }
            ForEach(SoundCategory.allCases) { category in
                let items = library.sounds(in: category)
                if !items.isEmpty {
                    Section("\(category.emoji) \(category.title)") {
                        ForEach(items) { item in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.name).font(.subheadline.weight(.semibold))
                                Text("\(item.author) · \(item.license)").font(.caption)
                                Link("Source", destination: item.sourceURL).font(.caption)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Credits")
    }
}
