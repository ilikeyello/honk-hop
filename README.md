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
- `tools/`: scripts that make the models (Blender), sounds, button icons and garage pictures

Easy things to change:

- `scripts/catalog.gd`: every car body, wheel, paint, driver and style is one line
- `scripts/toolboxes.gd`: toolbox prices, chances and coins
- `scripts/powers.gd`: power-up prices and upgrades
- `scripts/tuning.gd`: speeds, jump, cameras. All of it is also in the Debug screen; the INFINITE ones are for the infinite run
- `scripts/challenges.gd`: daily, weekly and main challenges, and their XP

## Racing with friends

Works in the browser version. Friends > Create party gives a 5-number code. Friends type it in (Join party) or open the shared link.

- `scripts/party.gd`: who's in the party. `scripts/online_race.gd`: what the phones tell each other in a race.
- `tools/web/party.js`: connects the browsers. The free public PeerJS server introduces them, then they talk directly. There's no server of our own.
- Every phone drives its own racer, so moves are instant. The host also drives the bots.

## Not real yet

- There's no friends list. That needs a server.
- The coin store shows prices, but nothing can be bought.

## Branches

- `main`: the project
- `gh-pages`: the web version that the play link shows
