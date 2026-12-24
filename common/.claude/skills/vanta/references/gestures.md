# Gestures and springs

For things the user moves with a finger or the mouse: a custom sheet, a swipeable row, a card that can be
thrown, a carousel. The kit's `BottomSheet` already drags, so use it before building your own. Everything
else on the screen keeps the motion rules in `SKILL.md`: short transitions, no springs.

## When a transition is not enough

A CSS transition runs for a fixed time towards a fixed end. It doesn't know how fast the finger was moving,
and changing its mind halfway looks like a stumble. Use a spring when the user can let go at speed, or can
grab the element again while it is still moving. For the rest, a transition is simpler and right.

Use the spring library the project already has. If it has none, ask before adding one.

## While the finger is down

- React on `pointerdown`, not on `click`: the element shows it is held.
- Call `setPointerCapture`, so the drag goes on when the pointer leaves the element. Handle `pointercancel`
  like a release without speed.
- Remember where in the element the grab happened and keep that point under the finger. The element must
  not jump to center itself.
- Wait for about 10px of movement before deciding between a drag, a scroll and a tap. Set `touch-action`
  for the direction the browser may still scroll (`pan-y` for a row that swipes sideways).
- Keep the positions and times of the last 100ms. The speed at release is the distance over the time in
  that window, in px/s; the last event alone is too noisy.
- Past the end of its range, the element follows less and less instead of stopping dead:

```ts
// How far to move for a drag of `over` px past the edge of an element `size` px long.
const resist = (over: number, size: number) => (over * size * 0.55) / (size + 0.55 * Math.abs(over))
```

## On release

1. **Work out where it was heading**, not where it was let go. A short, fast flick should go as far as a
   long, slow drag.
2. **Pick the resting place closest to that point**: open, closed, the next slide.
3. **Start the spring at the finger's speed**, so there is no visible change between the drag and the
   animation.

```ts
// Where a free scroll would come to rest: about half a second's worth of the current speed.
const heading = position + velocity * 0.499
const target = stops.reduce((a, b) => (Math.abs(b - heading) < Math.abs(a - heading) ? b : a))
```

Libraries differ in the speed they expect. Most take px/s; one that animates from 0 to 1 needs the speed
divided by the distance left (`velocity / (target - position)`). Check, because a wrong unit looks like a
jump.

## Choosing the spring

Describe it by two things: how fast it answers (`response`, in seconds) and how much it overshoots
(`ratio`: 1 is no overshoot, lower bounces more).

| Movement | ratio | response |
|---|---|---|
| Default, and anything that wasn't thrown | 1 | 0.4 |
| A sheet or drawer let go at speed | 0.8 | 0.3 |

Only something the user threw may overshoot. A menu that opened from a click may not.

Libraries that take stiffness and damping (with a mass of 1) get them from the same two numbers:

```ts
const spring = (ratio: number, response: number) => ({
  stiffness: (2 * Math.PI / response) ** 2,
  damping: (4 * Math.PI * ratio) / response,
})
```

## Interrupting it

- Never block input while something moves.
- When the element is grabbed mid-flight, stop the animation and start the drag from where it is **on the
  screen now**, not from where it was going. Starting from the target is what makes it jump.
- When only the target changes, keep the current speed and point the spring at the new target.
- Movement in two directions gets one spring for each direction, because their speeds differ.

## Before it is done

- It leaves the way it came: a sheet from the bottom goes back to the bottom.
- Each gesture also has a button and works from the keyboard.
- With `prefers-reduced-motion`, dragging still follows the finger, but the release fades or goes straight
  to the end, with no spring.
- Try it on a real phone: a slow drag, a fast flick, and grabbing it again halfway.

Based on what Apple teaches in the talk "Designing Fluid Interfaces" (WWDC 2018).
