# Honk Hop Racers

A silly voxel 3-lane kart racer for phones, made in Godot 4.7.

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

## Art rules

Everything is made of blocks on one grid. `tools/blender/voxels.py` only knows how to
place blocks, so new models follow these rules by themselves:

1. 1 voxel = 1 Blender unit = 0.2 m in the game (`Models.VOXEL`), for cars, people and houses alike.
2. Only straight blocks. No bevels, no smooth shading, no turned pieces.
3. Flat colors from `art/palette.gd`, roughness 0.85, specular 0.1.
4. People are 16 to 18 voxels tall, with an 8 x 8 x 8 head.
5. Race cars are 14 wide (almost a whole lane), 24 to 28 long, with bodies 6 to 9 tall.
   Wheels are 3 wide and 5, 6 or 8 across, with the corners cut off so they look round.
   The driver's full-size head and shoulders stick out on top.
