import SwiftUI

/// Shown once when a new critter is collected.
struct CelebrationView: View {
    let item: SoundItem
    let onDismiss: () -> Void

    @EnvironmentObject private var library: Library
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var stamped = false

    init(item: SoundItem, onDismiss: @escaping () -> Void) {
        self.item = item
        self.onDismiss = onDismiss
    }

    var body: some View {
        ZStack {
            Color.plum.opacity(0.75)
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
        .sensoryFeedback(.success, trigger: stamped)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { onDismiss() }
        .onAppear {
            withAnimation(reduceMotion ? .easeIn(duration: 0.4)
                                       : .spring(response: 0.45, dampingFraction: 0.55).delay(0.25)) {
                stamped = true
            }
            AccessibilityNotification.Announcement(L("shell.celebrate.announce", library.name(item))).post()
        }
    }

    private var card: some View {
        VStack(spacing: 16) {
            PipView(mood: .excited, size: 120)
                .accessibilityHidden(true)
            Text(L("shell.celebrate.title"))
                .font(.display(30, relativeTo: .largeTitle))
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            stamp
            Text(library.name(item))
                .font(.display(24, relativeTo: .title2))
                .multilineTextAlignment(.center)
            Text(L("shell.celebrate.stamped"))
                .font(.cozy())
                .multilineTextAlignment(.center)
            Button(action: onDismiss) {
                Text(L("shell.celebrate.dismiss"))
                    .font(.cozy(18, relativeTo: .headline).weight(.bold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .foregroundStyle(Color.plum)
                    .background(Color.sunrise, in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .foregroundStyle(Color.ink)
        .padding(24)
        .frame(maxWidth: 360)
        .paperCard(radius: 32)
    }

    private var stamp: some View {
        ZStack {
            CritterPhoto(item: item)
                .frame(width: 116, height: 116)
                .clipShape(Circle())
            Circle()
                .strokeBorder(item.category.foreground, style: StrokeStyle(lineWidth: 4, dash: [8, 5]))
        }
        .frame(width: 130, height: 130)
        .rotationEffect(.degrees(stamped && !reduceMotion ? -10 : 0))
        .scaleEffect(stamped || reduceMotion ? 1 : 2.2)
        .opacity(stamped ? 1 : 0)
        .accessibilityHidden(true)
    }
}
