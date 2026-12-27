---
name: alive-ui
description: Use when any app or website screen looks good but feels static, flat or cheap; when building or reviewing micro-interactions, screen transitions, skeleton loading, empty and error states, paywalls and purchase success animations, vector or Lottie art, haptics or interface sounds; or when asked to "make it feel alive" or for an interaction overhaul.
---

# Alive UI

Good layout is a still picture. Alive means every touch is answered, every wait is shaped like what is
coming, every change shows where it went, and the few big moments feel earned.

## How to run it

1. **Inventory.** For every screen list: controls, values that change, lists, things that load, things
   that can be empty or fail, ways in and out, and money moments. Put it in a table.
2. **Plan.** One row, one treatment, from the tables below. Write "none" where stillness is right.
3. **Show the plan** before a large overhaul, and say which behaviours change.
4. **Shared pieces first** (press style, skeleton, toast, celebration, motion tokens), then screens.
5. **Verify** on a real device: interrupt everything halfway, slow network, Reduce Motion, large text,
   screen reader, a phone on silent. Say what you could not check.

## Motion tokens

| Token | Use | Value |
|---|---|---|
| tap | press, toggle, chip | spring 0.28 s, damping 0.6 to 0.7 |
| move | cards, lists, sheets | spring 0.42 s, damping 0.82 |
| screen | page to page | 0.35 to 0.5 s, ease out |
| moment | success, unlock | 0.8 to 1.5 s, skippable |
| stagger | items appearing | 30 to 50 ms apart, stop after about 8 |

Enter with ease out, leave faster than you entered. Animate transform and opacity only.

## Micro: one control

| Trigger | Treatment |
|---|---|
| Press | sinks and springs back, light haptic |
| Toggle, segmented control, tabs | indicator slides between options |
| Value changes | digits roll, bar or ring eases |
| Icon changes meaning | morph (play/pause, add/added, heart) |
| Right / wrong | pop / small shake, plus colour and a symbol |
| Add, remove, reorder | rows travel to their new place |
| Delete | happens at once, timed Undo bar |
| Drag | item lifts, a gap opens where it will land |
| Hero button, showpiece card | leans to or lights under the finger |
| Mascot or logo | reacts when poked |

## Macro: screens and flows

- **Shared element:** the thing tapped grows into the next screen, and shrinks back.
- **Direction:** forward comes from the leading edge of travel, back reverses it. Mirror for
  right-to-left languages.
- **Sheets** follow the finger, keep its speed on release and can be caught mid-flight.
- **First appearance:** header, then content, staggered. Not on every revisit.
- **Scroll:** headers collapse, cards rise into place, one layer of parallax at most.
- **Onboarding:** each page's art answers the page swipe.
- **Success:** say what was gained, show it arriving where it now lives.
- **Maps and canvases:** markers grow slower than the land, finer detail appears close up, long jumps
  pull back then dive, add a scale bar.

## Waiting: never a bare spinner

1. Under **200 ms**, show nothing. A flash of skeleton is worse than a pause.
2. Then a **skeleton in the exact shape** of the content, so nothing jumps when it arrives.
3. One shared shimmer sweep, 1.5 to 2 s, low contrast. Still with Reduce Motion.
4. At about **3 s** say what is happening. At about **10 s** offer retry or go back.
5. Content crossfades in. Cache it so a second visit needs no skeleton.

Also: optimistic updates for likes and saves (roll back with a message); progress bars only when you
know the progress; the button that started work shows it, and cannot be pressed twice.

```swift
struct Skeleton: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var calm
    func body(content: Content) -> some View {
        content.redacted(reason: .placeholder)
            .phaseAnimator([0.5, 1.0]) { view, o in view.opacity(calm ? 0.7 : o) }
                animation: { _ in .easeInOut(duration: 0.9) }
            .accessibilityLabel("Loading")
    }
}
```

```css
.skeleton { background: linear-gradient(90deg,#8882 25%,#8884 50%,#8882 75%) 0 0/200% 100%;
            animation: sweep 1.6s linear infinite; border-radius: 8px; }
@keyframes sweep { to { background-position: -200% 0 } }
@media (prefers-reduced-motion: reduce) { .skeleton { animation: none } }
```

Empty states get a small living illustration and one action. Errors say what happened and how to fix
it, with no celebration-style motion.

## Money moments

| Step | Treatment |
|---|---|
| Paywall opens | what you get is shown moving: the locked things, peeking |
| Choosing a plan | selection slides, price rolls |
| Buy pressed | button becomes its own progress; nothing else moves |
| System payment sheet | leave it alone |
| Success | unlock moment: lock opens, items fly to their place, one haptic, one sound |
| Cancelled | return quietly, no guilt |
| Failed or pending | plain message, clear next step |
| Restore | same unlock moment, shorter |

Never play success before the store confirms it. No fake countdowns, fake scarcity or moving close
buttons; prices and the close button stay still and readable.

## Vector art that moves

Pick the lightest tool that does the job.

| Need | Use |
|---|---|
| Icons | the platform's symbol effects, or SVG with CSS |
| Simple shapes, confetti, checkmarks, locks | draw in code (SwiftUI `Canvas`/`Path`, SVG) |
| Illustrated one-off played as is | Lottie (`lottie-ios`, `lottie-web`; a dependency) |
| Art that reacts to state or touch | Rive (a dependency) |

When making your own: brand colours as tokens, one focal motion, idle life (breathe, blink) that stops
off screen, parts rotating about real joints, followers lagging slightly, ending on a clean still frame
that also serves Reduce Motion. Keep files small. Use only art you made or are licensed to ship, and
never copy another product's characters.

A check mark that draws itself, with no library:

```swift
Path { p in p.move(to: .init(x: 8, y: 26)); p.addLine(to: .init(x: 20, y: 38)); p.addLine(to: .init(x: 44, y: 12)) }
    .trim(from: 0, to: done ? 1 : 0)
    .stroke(.green, style: .init(lineWidth: 6, lineCap: .round, lineJoin: .round))
    .frame(width: 52, height: 52)
    .animation(.spring(duration: 0.5).delay(0.1), value: done)
```

## Touch and sound

- Haptics: selection, success, failure, impact. Nothing for scrolling.
- Sounds: short, quiet, one family of timbres; press, tab, flip, success, error, remove, drop. Make
  them in code or license them. Follow the silent switch, offer an off switch, never talk over the
  app's own audio. On the web, only after a user gesture.

## Non-negotiables

- Springs driven by state; a second tap redirects, never queues.
- Reduce Motion: fade or nothing. Nothing is told by motion, colour or sound alone.
- Drags never steal scrolling; every gesture has a button or accessibility action.
- 60 fps or cut it. Stop endless loops off screen and in the background.
- Restraint: one main motion per action, and leave reading text still.

## Done means

Every row of the inventory is handled or marked "none"; every load has a skeleton and a slow path;
purchase success, failure, cancel and restore were each tried in a sandbox; Reduce Motion and silent
mode were checked; and you reported what was not tested on a device.
