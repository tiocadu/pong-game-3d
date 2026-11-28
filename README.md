# Pong 3D

A prototype for **Godot 4.1 or later**, with no external assets or plugins.

## Getting started

1. Open Godot and import `project.godot` from this folder.
2. Press **F6** with `main.tscn` open, or **F5** to run the project.
3. Move the **mouse** to control the cyan paddle horizontally and vertically.
4. **Click or press Space** to serve, including after each point. First to **7** wins.

**Esc** pauses/resumes · **R** restarts the match · **M** toggles sound · **H** toggles the landing guide.

The help toggle in the upper-right corner also shows or hides the golden square. The guide starts enabled and keeps your choice when you restart the match. Only this marker is hidden; the trail, projections, and depth bar remain visible. In-game labels are currently in Portuguese.

## Ball spin

Move the paddle **at the moment of impact**: a sideways swipe curves the ball in that direction, while a vertical swipe adds upward or downward spin. Faster movement produces more spin, up to a limit. Movement is measured on the paddle itself: continuing to push the mouse when the paddle is already at the arena boundary adds no spin.

The **spin sensitivity** slider in the upper-left corner adjusts how strongly paddle movement transfers into rotation, from **0.25× to 2×**, including during a match. **1×** preserves the original feel; lower values produce gentler spin, while higher values produce more spin from the same gesture. The maximum spin limit still applies. This setting affects only the player's future hits, without changing paddle movement speed, the CPU, or a ball already in flight. Dragging the slider neither serves nor moves the paddle. The setting is retained when restarting a match and resets to 1× when reopening the game.

The ball has rotating stripes and a small **spin percentage** indicator. Spin fades during flight and on wall bounces. A hit with a stationary paddle neutralizes the previous spin; hitting with the paddle's edge still changes the outgoing angle. The golden prediction marker accounts for curves and bounces. The CPU uses the same prediction, with reaction delay, inaccuracy, and limited movement speed.

On macOS, run this from Terminal inside the project folder:

```sh
/Applications/Godot.app/Contents/MacOS/Godot --path .
```

## How it works

The camera looks lengthwise into a 12 × 8 × 20-unit arena. The ball bounces off the four walls and the paddles, moving along all three axes. The CPU has limited movement and reaction speed. Hitting with the paddle's edges changes the ball's direction; its speed gradually increases up to a limit.

The frames and grid convey depth. The near paddle is translucent; the trail, light projections on the floor and wall, and the bottom bar help locate the ball. The small golden square predicts where it will reach the player's plane.

The scene and controls are in `scripts/game.gd`; `main.tscn` is the entry point. `scripts/flight.gd` shares the dynamics between the ball, prediction, and CPU: a transverse force proportional to the cross product of spin and velocity, spin decay, and bounces. Flight uses fixed 4 ms steps. Spin and speed limits, along with a minimum forward velocity, prevent the ball from orbiting or getting stuck. Each paddle applies new spin based on its movement velocity at impact.

## Validation

The automated test covers serves, walls, paddles, scoring, winning, pausing, spin direction, decay, neutralization, the optional guide, and 80 curved trajectories with prediction and bounces:

```sh
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script res://tests/smoke.gd
```

The prototype, optional guide, and spin were tested manually. The sensitivity slider was reviewed statically. The automated tests above still need to be run in an environment with Godot available.
