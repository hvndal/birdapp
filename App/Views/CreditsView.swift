import SwiftUI

/// CC BY needs visible attribution, so every recording is listed here with author, licence and source.
struct CreditsView: View {
    @EnvironmentObject private var library: Library

    var body: some View {
        List {
            Section {
                Text("Every sound in WildEar is public domain, CC0 or CC BY. Thank you to the people who recorded them.")
                    .font(.cozy(15, relativeTo: .footnote))
            }
            .listRowBackground(Color.paper)

            ForEach(SoundCategory.allCases) { category in
                let items = library.sounds(in: category)
                if !items.isEmpty {
                    Section("\(category.habitat): \(category.title)") {
                        ForEach(items) { item in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(item.name)
                                    .font(.display(17, relativeTo: .headline))
                                if let title = item.originalTitle {
                                    Text("Original title: \(title)")
                                }
                                Text("By \(item.author)")
                                Text("Licence: \(item.license)")
                                if let licenseURL = item.licenseURL {
                                    Link(destination: licenseURL) {
                                        Text("Licence terms").underline()
                                    }
                                    .foregroundStyle(Color.ink)
                                    .frame(minHeight: 44)
                                    .accessibilityLabel("Licence terms for \(item.name)")
                                }
                                Link(destination: item.sourceURL) {
                                    Text("View source").underline()
                                }
                                .foregroundStyle(Color.ink)
                                .frame(minHeight: 44)
                                .accessibilityLabel("View source for \(item.name)")
                            }
                            // Without this a tap anywhere in the row would fire both links.
                            .buttonStyle(.borderless)
                            .font(.cozy(14, relativeTo: .footnote))
                        }
                    }
                    .listRowBackground(Color.paper)
                }
            }

            Section("Fonts") {
                Text("Sniglet and Quicksand are used under the SIL Open Font License.")
                    .font(.cozy(15, relativeTo: .footnote))
                NavigationLink("Sniglet licence") {
                    FontLicenseView(title: "Sniglet", resource: "OFL-Sniglet")
                }
                NavigationLink("Quicksand licence") {
                    FontLicenseView(title: "Quicksand", resource: "OFL-Quicksand")
                }
            }
            .listRowBackground(Color.paper)
        }
        .foregroundStyle(Color.ink)
        .scrollContentBackground(.hidden)
        .background(Color.cream.ignoresSafeArea())
        .navigationTitle("Credits")
    }
}

private struct FontLicenseView: View {
    let title: String
    let resource: String

    private var text: String {
        guard let url = Bundle.main.url(forResource: resource, withExtension: "txt"),
              let contents = try? String(contentsOf: url, encoding: .utf8) else {
            return "The licence text couldn't be opened. The SIL Open Font License is also available at openfontlicense.org."
        }
        return contents
    }

    var body: some View {
        ScrollView {
            Text(text)
                .font(.cozy(14, relativeTo: .footnote))
                .foregroundStyle(Color.ink)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
        }
        .background(Color.cream.ignoresSafeArea())
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
