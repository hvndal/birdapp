import SwiftUI

// Pieces shared by the radio and the mixer.

extension Station {
    var radioName: String {
        switch self {
        case .everywhere: L("radio.station.everywhere")
        case .continent(let continent): continent.title
        case .habitat(let category): category.habitat
        case .country(let code): countryName(code)
        }
    }

    /// Groups the station list: world, continents, habitats, countries.
    var radioSection: Int {
        switch self {
        case .everywhere: 0
        case .continent: 1
        case .habitat: 2
        case .country: 3
        }
    }
}

/// The glowing window at the top of the set: the station name, a scale and a needle that slides to it.
struct RadioDial: View {
    let name: String
    let position: Double     // 0...1 along the scale
    let isOnAir: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // The dial is lit glass, so its colours stay the same in dark mode.
    private static let glass = Color(hex: 0xFFF1D8)
    private static let lettering = Color(hex: 0x3A2E2A)

    init(name: String, position: Double, isOnAir: Bool) {
        self.name = name
        self.position = position
        self.isOnAir = isOnAir
    }

    var body: some View {
        VStack(spacing: 6) {
            Text(name)
                .font(.display(22, relativeTo: .title2))
                .multilineTextAlignment(.center)
            scale
                .frame(height: 40)
                .accessibilityHidden(true)
        }
        .foregroundStyle(Self.lettering)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity)
        .background(Self.glass, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var scale: some View {
        GeometryReader { geometry in
            let travel: CGFloat = max(geometry.size.width - 12, 0)
            let offset: CGFloat = travel * CGFloat(position)
            ZStack(alignment: .topLeading) {
                ticks
                needle
                    .frame(width: 12, height: geometry.size.height)
                    .offset(x: offset)
                    .animation(reduceMotion ? nil : .spring(response: 0.7, dampingFraction: 0.6), value: position)
            }
        }
    }

    private var ticks: some View {
        Canvas { context, size in
            let count = 30
            for index in 0...count {
                let x: CGFloat = 6 + (size.width - 12) * CGFloat(index) / CGFloat(count)
                let isLong = index % 5 == 0
                var path = Path()
                path.move(to: CGPoint(x: x, y: size.height))
                path.addLine(to: CGPoint(x: x, y: size.height * (isLong ? 0.3 : 0.6)))
                context.stroke(path, with: .color(Color(hex: 0x3A2E2A).opacity(0.4)), lineWidth: isLong ? 2 : 1)
            }
        }
    }

    /// Trembles a little while on air, like a real set.
    private var needle: some View {
        let still = reduceMotion || !isOnAir
        return TimelineView(.animation(minimumInterval: 1.0 / 20.0, paused: still)) { timeline in
            let t: Double = timeline.date.timeIntervalSinceReferenceDate
            let wobble: Double = still ? 0 : sin(t * 3.1) + 0.5 * sin(t * 7.3)
            Capsule()
                .fill(Color(hex: 0xD9593D))
                .frame(width: 4)
                .offset(x: CGFloat(wobble))
        }
    }
}

struct RadioStationPicker: View {
    let stations: [Station]
    let selected: Station
    let choose: (Station) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    init(stations: [Station], selected: Station, choose: @escaping (Station) -> Void) {
        self.stations = stations
        self.selected = selected
        self.choose = choose
    }

    private var matches: [Station] {
        guard !query.isEmpty else { return stations }
        return stations.filter { $0.radioName.localizedStandardContains(query) }
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(matches.filter { $0.radioSection == 0 }, id: \.self) { row($0) }
                group(L("radio.section.continents"), section: 1)
                group(L("radio.section.habitats"), section: 2)
                group(L("radio.section.countries"), section: 3)
            }
            .scrollContentBackground(.hidden)
            .background(Color.cream.ignoresSafeArea())
            .searchable(text: $query)
            .navigationTitle(L("radio.station.choose"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("radio.close")) { dismiss() }
                }
            }
        }
    }

    @ViewBuilder
    private func group(_ title: String, section: Int) -> some View {
        let here = matches.filter { $0.radioSection == section }
        if !here.isEmpty {
            Section(title) {
                ForEach(here, id: \.self) { row($0) }
            }
        }
    }

    private func row(_ station: Station) -> some View {
        Button {
            choose(station)
            dismiss()
        } label: {
            HStack {
                Text(station.radioName)
                    .foregroundStyle(Color.ink)
                Spacer()
                if station == selected {
                    Image(systemName: "checkmark")
                        .accessibilityHidden(true)
                }
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .listRowBackground(Color.paper)
        .accessibilityAddTraits(station == selected ? .isSelected : [])
    }
}

/// A pill-shaped choice.
struct RadioChip: View {
    let title: String
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.cozy(15, relativeTo: .subheadline).weight(.bold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.horizontal, 6)
                .frame(maxWidth: .infinity, minHeight: 44)
                .foregroundStyle(isOn ? Color.plum : Color.ink)
                .background(isOn ? Color.sunrise : Color.ink.opacity(0.08), in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// Chips side by side, stacked at the largest text sizes.
struct RadioChipRow<Content: View>: View {
    private let content: Content

    @Environment(\.dynamicTypeSize) private var typeSize

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 8))
            : AnyLayout(HStackLayout(spacing: 8))
        layout { content }
    }
}

struct RadioSleepTimer: View {
    let selected: Int?
    let choose: (Int?) -> Void

    private static let choices: [Int?] = [nil, 15, 30, 60]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(L("radio.sleep"), systemImage: "moon.zzz.fill")
                .font(.cozy(16, relativeTo: .headline).weight(.bold))
                .foregroundStyle(Color.ink)
                .accessibilityAddTraits(.isHeader)
            RadioChipRow {
                ForEach(Self.choices, id: \.self) { minutes in
                    RadioChip(title: title(minutes), isOn: selected == minutes) { choose(minutes) }
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .paperCard(radius: 20)
    }

    private func title(_ minutes: Int?) -> String {
        guard let minutes else { return L("radio.sleep.off") }
        return L("radio.sleep.minutes", minutes)
    }
}
