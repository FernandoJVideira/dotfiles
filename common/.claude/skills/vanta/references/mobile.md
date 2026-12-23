# Phones: as close to a native app as the web allows

Read this for any screen that will be used on a phone (assume every app screen will). The goal is
an app that feels native on both iOS and Android: one adaptive design built from the patterns both
platforms share, in the kit's style. It does not copy either platform's chrome. Where this file
and `patterns.md` differ, this file wins below `md`.

People judge "native" by feel more than looks: the screen fits the device edge to edge, controls
sit where the thumb is, touches respond instantly, navigation slides the way the OS does, and
nothing behaves like a web page (no zooming into inputs, no hover menus, no page jump on back).
Get those right and the kit's look reads as an app's own brand, the way good native apps do.

## Contents
1. Shell and viewport
2. Installed mode (PWA, Capacitor)
3. Navigation
4. Overlays
5. Lists and rows
6. Touch
7. Forms and the keyboard
8. Type and spacing
9. Motion
10. Kit gaps

## 1. Shell and viewport

- Build mobile first: unprefixed classes are the phone layout, `md:` and up adapt it for
  larger screens. A phone is anything below `md` (768px).
- `<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">`.
  `viewport-fit=cover` lets the app draw under the notch and home indicator. Then pad with the
  safe areas: `pt-[env(safe-area-inset-top)]` on the top bar, `pb-[env(safe-area-inset-bottom)]`
  on the tab bar or any bar pinned to the bottom. Content never sits under the home indicator.
- Heights in `dvh` (`h-dvh`, `min-h-dvh`), never `100vh`: mobile browsers' collapsing bars make
  `vh` too tall, and the bottom of the screen gets cut off.
- App shell: a top bar, one scrolling content area, a bottom tab bar. Only the content scrolls;
  the bars stay put. `overscroll-behavior-y: contain` on the scroller stops the whole shell
  rubber-banding and stops pull-to-refresh firing by accident.
- Kill web tells on controls: `-webkit-tap-highlight-color: transparent` (give your own pressed
  state instead), `touch-action: manipulation` on interactive elements (no double-tap zoom
  delay), `select-none` on bars, tabs and buttons (never on content people may want to copy).

## 2. Installed mode (PWA, Capacitor)

The same code runs in a browser tab and as an installed app. Installed, it owns the whole screen,
so it should look it:

- A web manifest with `display: "standalone"`, the app's name, icons (including a maskable one)
  and `background_color` equal to `--background`, so the splash screen matches the first frame.
- `<meta name="theme-color">` twice, with `media="(prefers-color-scheme: light)"` and `dark`,
  set to the top bar's color, so the status bar blends into the app. On iOS also
  `<meta name="apple-mobile-web-app-capable" content="yes">` and
  `apple-mobile-web-app-status-bar-style` `black-translucent` (the top bar then pads with the
  safe area, from section 1).
- Detect it with `@media (display-mode: standalone)` (Tailwind: a custom `standalone:` variant)
  for the few things that differ, such as showing an in-app back button that the browser would
  otherwise provide.
- Capacitor: the same rules; use `@capacitor/status-bar` to match the status bar to the theme and
  `@capacitor/keyboard` with resize mode `native` so the layout shrinks above the keyboard.
- Respect the system's light or dark setting by default (`useColorMode()` `system`).

## 3. Navigation

- **Bottom tab bar** for 2 to 5 top-level destinations: icon above a short label (one word),
  the active tab in `text-primary` with a filled icon if the set has one, the others
  `text-muted-foreground`. About 56px tall plus the bottom safe area, a hairline `border-t` (or
  a translucent background with `backdrop-blur` when content scrolls under it). On phones it
  replaces the `Sidebar` and any hamburger menu: hidden navigation gets used less. More than 5
  destinations: the fifth tab is "More", a list of the rest.
- **Top bar** per screen: the title (centered or leading, pick one for the whole app), a back
  button on the left on pushed screens (a chevron, at least 44px wide, plus the previous
  screen's title when short), and at most one or two actions on the right as icon buttons. On
  long scrolling screens, a large title in the content that collapses into the bar on scroll
  feels native on both platforms; optional.
- **Push for drill-down.** Opening a record from a list on a phone is a new route that slides in
  from the right and back out on return, not a side `Sheet` (the desktop pattern). Each tab keeps
  its own stack: switching tabs and back returns to where the user was, at the same scroll
  position (`<KeepAlive>` around the tab's view and Vue Router `scrollBehavior` with
  `savedPosition`).
- Back works everywhere: the browser's back, Android's back gesture and the iOS edge swipe all
  pop the route, so every screen in a stack is a real route, and every sheet or dialog closes on
  back (push a history entry when it opens).
- No breadcrumbs, no footer and no pagination on phones: the stack is the breadcrumb, and lists
  load more as the user scrolls.

## 4. Overlays

- **Bottom sheets** replace centered dialogs on phones: anchored to the bottom, full width,
  rounded top corners only (`rounded-t-xl`), a grabber (a 36×5px `rounded-full bg-muted` bar)
  at the top, height fitted to content up to about 90dvh, then scrolling inside. Drag down or tap
  the backdrop to dismiss, unless the sheet holds unsaved input. Padding at the bottom includes
  the safe area. Use the kit's `BottomSheet`, or `ResponsiveDialog` for a dialog that should
  be centered on desktop.
- **Action sheets** replace dropdown menus for choosing an action: a bottom sheet with a list of
  full-width rows, the destructive one in `text-destructive`, and Cancel separated at the end.
  A destructive confirmation is an action sheet too, not a centered `AlertDialog`.
- **No hover.** Tooltips don't exist on touch: put the text on screen, or use a long-press only
  as a shortcut to something also reachable another way. `Popover` content becomes a bottom
  sheet.
- **Toasts** sit above the tab bar (bottom, offset by the bar and the safe area), short, one at
  a time, and never carry the only way to undo something important.
- A full-screen modal (slides up, "Cancel" left, "Save"/"Done" right in the top bar) is right for
  creating or editing something with several fields.

## 5. Lists and rows

- Most phone screens are lists. Rows are full width (edge to edge, or inset grouped: sections of
  rows in a `rounded-xl bg-card` block with `mx-4`), never a grid of cards.
- Each row at least 48px tall (`min-h-12`), the whole row tappable, with a pressed background on
  touch (`active:bg-muted`). Leading icon or avatar, a title, an optional muted second line,
  trailing value or chevron (the chevron only when the row pushes a screen).
- Separators are hairlines inset to start where the text starts, not under the icon; none after
  the last row of a group.
- Swipe actions on rows (archive, delete) are a bonus, never the only way: the same actions are
  also on the detail screen or in an action sheet.
- Pull to refresh only on lists whose content changes on the server; otherwise leave it out.

## 6. Touch

- Targets at least 44×44px (Apple's minimum; Android's is 48dp, so 48 where space allows), with
  at least 8px between them. An icon can look small; its tap area can't (pad it, or use the
  kit's `size="icon"` and check its size).
- Primary actions in the thumb's reach: the bottom half of the screen. A screen's main action is
  a full-width button pinned above the safe area, or the top bar's right action for Save/Done.
- Respond at once: a pressed state within 100ms on every control (the kit's `.press` on
  `Button`; give custom rows and tiles `active:` styles), and optimistic updates where the action
  will almost certainly succeed.
- Nothing depends on hover: no hover-only buttons, no hover reveals (they stay visible on touch,
  as `patterns.md` says).

## 7. Forms and the keyboard

- Inputs at `text-base` (16px) on phones, never smaller: iOS zooms the whole page into any input
  under 16px, and the page stays zoomed after.
- The right keyboard and autofill: `type` (`email`, `tel`, `url`, `number` only for real
  quantities), `inputmode` (`numeric`, `decimal`, `search`), `autocomplete` (`email`,
  `one-time-code`, `name`, `street-address`...), and `enterkeyhint` (`next`, `done`, `search`,
  `send`).
- Native pickers on phones: `<input type="date">`, `type="time"` and a native `<select>` open the
  OS's own wheel or list, which is exactly what a native app shows. Use the kit's `Select`,
  `DatePicker` and `Combobox` from `md` up, or on phones when searching a long list.
- One column, labels above fields, the submit button pinned at the bottom so the keyboard pushes
  it up rather than hiding it. Nothing important sits under where the keyboard will open.

## 8. Type and spacing

- `font=system` gives SF on iOS and Roboto on Android: the most native choice, and free. A brand
  font is fine for headings; keep body and controls on the system font when the brief allows.
- Phones read at `text-base` (16px) for content and inputs, `text-sm` for secondary lines, one
  large title size (`text-3xl font-bold tracking-tight`) for large titles. Desktop keeps
  `text-sm` UI (`md:text-sm`).
- Screen edge padding `px-4` (16px) everywhere, so every screen shares one left edge; `px-5` for
  an airy brief.

## 9. Motion

Native platforms animate navigation, so the app should too, at the `subtle` setting or above
(with `motion=none`, swap screens instantly but keep the sheet slide):

- Push: the new screen slides in from the right (and the old one shifts left a little), about
  300ms with `--ease-settle`; pop reverses it. Tab switches don't slide: they cross-fade or swap.
  Vue's `<Transition>` keyed on the route, or the View Transitions API where supported.
- Sheets slide up from the bottom (250 to 300ms) and follow the finger while dragged; let go
  past a third of their height or with a fast flick and they dismiss, otherwise they settle back.
  The kit's `BottomSheet` does this. For a drag or swipe you build yourself, read `gestures.md`.
- Under `prefers-reduced-motion`, replace slides with a short fade.

## 10. Kit gaps

Since kit 0.6 these phone pieces are in the kit (see `kit.md`, Mobile row, and the kit's
`docs/MOBILE.md`); use them. Only on an older kit version, build them the shadcn-vue way in the
project's `components/ui/` under these names and tell the user to upgrade:

| Component | What it is |
|---|---|
| `TabBar` + `TabBarItem` | The bottom tab bar from section 3, router-aware, safe-area padded |
| `AppBar` | The top bar: title, back slot, actions slot, optional large title that collapses |
| `BottomSheet` | reka-ui `Dialog` primitive anchored to the bottom, grabber, drag to dismiss |
| `ResponsiveDialog` | Same parts as `Dialog`; a bottom sheet below `md` (rename `Dialog*` to adapt a screen) |
| `ActionMenu` | One `actions` array: `DropdownMenu` on desktop, `ActionSheet` on phones |
| `ActionBar` | The screen's primary action pinned above the safe area |
| `ActionSheet` | Action list in a bottom sheet with a separate Cancel |
| `ListGroup` + `ListRow` | Inset grouped list and its row (leading, title, subtitle, trailing, chevron) |
| `safe-*` utilities | `safe-top`, `safe-bottom`, `safe-left`, `safe-right`, `safe-x`, `safe-y`, `safe-area`; plus the `standalone:` variant |

Check `references/kit.md` and the kit's exports first; if the kit has gained any of these, use
the kit's.
