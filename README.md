# Honk Hop Racers

A silly low-poly 3-lane kart racer for phones, made in Godot 4.7.

**Play it:** https://ilikeyello.github.io/honk-hop/

On iPhone, open the link in Safari, tap Share, then "Add to Home Screen" to play full screen.

## Controls

| Move | Phone | Keyboard |
|---|---|---|
| Change lane | Swipe left / right | A / D |
| Jump, or boost at the top of a ramp | Swipe up | W |
| Duck, or slam while in the air | Swipe down | S |
| Use power-up | Double tap | E |

## Open the project

Open `project.godot` in Godot 4.7 and press Play. The main scene is `scenes/main.tscn`.

- `scripts/`: the game. `race_sim.gd` holds all the race rules, `course_layout.gd` builds the tracks, `stage.gd` is the start screen and podium, and `game.gd` shows it all on screen.
- `art/`: models, icons and colors
- `audio/`: sounds
- `tools/`: scripts that make the models (Blender), sounds and garage pictures

Add or change unlocks in `scripts/catalog.gd`: every car body, wheel, paint, driver and style is one line there.

## Branches

- `main`: the project
- `gh-pages`: the web version that the play link shows
