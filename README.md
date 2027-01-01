![Chaos Ladder](screenshots/readme/title.jpg)

# Chaos Ladder

*Every rung was a sword once.*

A single-player fantasy sword roguelike, in first or third person. You climb a tower that never stays
the same, one floor at a time. It starts out simple. It does not stay that way.

**[Download the latest version for Windows](https://github.com/FrankDoesDev/chaos_ladder/releases/latest)**

This is an early version, and feedback is very welcome.

| | |
|---|---|
| ![A fight in the Moonlit Garden](screenshots/readme/moonlit_garden.jpg) | ![A greatsword in the Cloud Palace](screenshots/readme/cloud_palace.jpg) |
| ![A scythe in the Ember Foundry](screenshots/readme/ember_foundry.jpg) | ![Four ladders to choose from](screenshots/readme/ladders.jpg) |

## What you do

- **Fight up close** with 14 kinds of weapons. Parry, dash, launch enemies into the air, and mix elements.
- **Choose your ladder.** Every floor ends with a way up, and later with several. Some pay you, some cost you, some do both.
- **Build something strange** out of 77 relics, magic, runes and armor. One page shows every stat and where it comes from.
- **Find out what the tower is hiding.** New rules keep appearing the higher you get.
- **Come back stronger.** Feats put new things into the tower for good, even if you fall.

![The character page](screenshots/readme/character.jpg)

## How to start

1. Download the zip from the [releases page](https://github.com/FrankDoesDev/chaos_ladder/releases/latest) and unpack all of it into a folder.
2. Open `Chaos Ladder.exe`. Keep the `.pck` file next to it.

Windows may say "Windows protected your PC", because the game is not signed. Choose "More info", then
"Run anyway". Your saves are kept when you move to a newer version.

## Controls

| | Keyboard and mouse | Controller (Xbox names) |
|---|---|---|
| Move, look | WASD, mouse | Left stick, right stick |
| Cut, hold for a charged cut | Left click | RT |
| Guard, tap in time to parry | Right click | LT |
| Jump | Space | A |
| Dash | Shift | B |
| Sprint | Ctrl | L3 |
| Powers | Q, E, X, C | LB, RB, D-pad left and right |
| Healing flask | R | Y |
| Take, open, climb | F | X |
| Map | M | D-pad down |
| First or third person | V | R3 |
| Your gear and stats | Tab | View |

## Run it from the source

Open `project.godot` in [Godot](https://godotengine.org) 4.8. `tests/run_all.sh <godot>` runs the
checks, and `release/build.sh <godot>` makes the download. What changed in each version is in
[CHANGELOG.md](CHANGELOG.md).

## Credits

Made with Godot. Icons come from [game-icons.net](https://game-icons.net) (CC BY 3.0), and sound
recordings from [OpenGameArt](https://opengameart.org) (CC0). The models and the music were made for this
game. Everyone is named in [CREDITS.md](CREDITS.md).
