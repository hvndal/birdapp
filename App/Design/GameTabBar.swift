import SwiftUI

/// One tab of the app's own tab bar.
struct GameTab: Identifiable {
    let id: String
    let title: String
    let symbol: String
}

/// The bar under the app. A gold pill slides to the chosen tab and its picture bounces.
struct GameTabBar: View {
    let tabs: [GameTab]
    let selected: String
    let select: (String) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var indicator
    @State private var bounces: [String: Int] = [:]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(tabs) { tab in
                button(tab)
            }
        }
        .padding(.horizontal, 6)
        .padding(.top, 6)
        .padding(.bottom, 2)
        .background(Color.nightTop.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) {
            Rectangle().fill(Color.hud.opacity(0.35)).frame(height: 1)
        }
        .animation(reduceMotion ? nil : .move, value: selected)
        .sensoryFeedback(.selection, trigger: selected)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isTabBar)
    }

    private func button(_ tab: GameTab) -> some View {
        let isOn = tab.id == selected
        return Button {
            if !isOn && !reduceMotion { bounces[tab.id, default: 0] += 1 }
            if !isOn { UISound.tab.play() }
            select(tab.id)
        } label: {
            VStack(spacing: 2) {
                Image(systemName: tab.symbol)
                    .font(.system(size: 20, weight: .semibold))
                    .symbolEffect(.bounce, value: bounces[tab.id, default: 0])
                    .frame(width: 54, height: 28)
                    .background {
                        if isOn {
                            Capsule()
                                .fill(Color.sunrise)
                                .matchedGeometryEffect(id: "pill", in: indicator)
                        }
                    }
                    .foregroundStyle(isOn ? Color.plum : Color.onSky.opacity(0.75))
                Text(tab.title)
                    .font(.cozy(11, relativeTo: .caption2))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .foregroundStyle(isOn ? Color.sunrise : Color.onSky.opacity(0.75))
            }
            .frame(maxWidth: .infinity, minHeight: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(.quietGame)
        // The bar stays one size, like the system's; long-press shows a large copy instead.
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityShowsLargeContentViewer {
            Label(tab.title, systemImage: tab.symbol)
        }
        .accessibilityLabel(tab.title)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
