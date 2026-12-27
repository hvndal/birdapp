---
name: micro-interactions
description: Use when building or reviewing app or web screens that feel static, flat or cheap, or when asked for animations, micro-interactions, haptics, motion polish or an "interaction overhaul". Covers buttons, tabs, counters, cards, lists, drag and drop, undo and maps, with SwiftUI and web recipes.
---

# Micro-interactions overhaul

Motion answers the finger and shows what changed. Add it where it does one of those, and nowhere else.

## Method

1. **List every control and state change** on every screen: taps, toggles, numbers, lists, sheets,
   deletes, loading, success, failure.
2. **Match each to a pattern** below. One main motion per action.
3. **Build the shared pieces once** (a button style, a few modifiers) and apply them everywhere.
4. **Verify**: build, open every screen, try interrupting each animation, turn on Reduce Motion,
   large text and a screen reader.

## Rules

- **Interruptible.** Use springs driven by state. Never chain delays; a second tap must redirect the
  motion, not queue behind it.
- **Fast.** Presses 0.2 to 0.3 s, layout changes 0.35 to 0.5 s. Nothing blocks input.
- **Reduce Motion** swaps movement for a fade, or nothing. Information never depends on motion.
- **Haptics** for selection, success and impact only. None for scrolling or passive playback.
- **Gestures never steal scrolling.** Inside a scroll view, react to a drag only when it is mostly
  sideways, or use tap and hold.
- **Every gesture has a plain alternative**: a button or an accessibility action.
- **Animate transforms and opacity**, not layout in a loop. Stop anything endless when off screen.

## Patterns

| Pattern | When | SwiftUI | Web |
|---|---|---|---|
| Button press | every button | custom `ButtonStyle`: scale 0.95, haptic | `:active` scale, pointer events |
| Tab indicator | tabs, segmented chips | `matchedGeometryEffect` pill | shared layout element |
| Number counter | scores, progress, balances | `.contentTransition(.numericText())` | tween the number, tabular figures |
| Expanding card | summary to detail | conditional content in one card, spring | grid-template-rows, FLIP |
| Magnetic button | one or two hero buttons | `@GestureState` offset, clamped | pointer distance to transform |
| Spotlight | showpiece cards | radial gradient at drag or tap point | CSS variables from pointer |
| Icon morphing | play/pause, add/added | `.contentTransition(.symbolEffect(.replace))` | SVG path morph or crossfade |
| Expanding button | secondary forms | button grows into field | width and content transition |
| Slide direction | steps, cards, rounds | `.transition(.asymmetric(...))` | direction-aware translate |
| Animated sorting | lists that reorder | `withAnimation` around the sort, stable ids | FLIP |
| Drag and drop | ordering | `.draggable` / `.dropDestination` | pointer drag with placeholder |
| Interruptible animation | flips, toggles | `Animatable` modifier with a spring | springs, `element.animate` with reversal |
| Animated undo | delete, remove | do it at once, show a timed Undo bar | same, with a countdown ring |

Also worth adding: a shake for a wrong answer and a pop for a right one; cards that rise as they
scroll into view (`scrollTransition`); a mascot or logo that reacts to a poke; a symbol that bounces
when its tab is chosen; a speaker icon that pulses while sound plays; skeletons instead of spinners;
a brief glow on whatever the user just changed.

## Interface sounds

- Short (under 0.4 s, a fanfare under 1 s), quiet and from one family of timbres.
- Only for press, selection, flip, success, error, removal, undo, a long journey and drop.
- Make them in code or use ones you are licensed for. Never talk over the app's own audio.
- Follow the ringer switch and offer an off switch. On iOS use system sounds, not the media player.
- On the web, start audio only after a user gesture.

## Maps that feel big

- Markers and scenery grow far more slowly than the land (size proportional to zoom^0.6).
- Reveal a finer layer of detail as you get closer.
- Long jumps pull back, travel and dive in, for longer the farther they go.
- A scale bar in real units.
- A cloud layer higher than the ground that you pass through.

## Don't

- Animate on a timer with nothing happening, except one quiet ambient touch.
- Add bounce to destructive or payment actions.
- Confirm with a dialog what can be undone.

## In this repository

`App/Design/Motion.swift` (press, magnetic, spotlight, shake, poke, rise, counter, undo, flip),
`App/Design/GameTabBar.swift`, `App/Design/UISound.swift` with `tools/make_ui_sounds.py`, and the map in `docs/brand/world/tpl.html`.
