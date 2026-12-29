# Chaos Ladder

A first-person fantasy sword roguelike where **loot is the whole loop**. You climb a tower that
never ends. Every floor is a different maze of rooms, and everything you find changes how you
fight, how you move and how you look.

## The loop
Explore the floor's rooms -> fight, open, buy, pray, forge -> grow a stranger and stronger
character -> find the ladder -> choose the next floor's rules -> climb. A boss guards every fifth floor.

## The look
Flat bright colors, dark outlines, simple shapes. Every item has its own model, and its menu
picture is a photo of that model. What you wear is what you see, in your hands and in third person.
Eight regions, each with its own colors and furniture.

## A floor
6 to 12 rooms joined by corridors, doors and ramps, at different heights. A door's color and sign
say what is behind it: fight, elite, treasure, shop, forge, shrine, exit. The game checks that every
room can be reached and builds another floor if not.

## Loot
| Kind | How many | How it grows |
|---|---|---|
| Relics | 51, of which 10 only come from fusing | No limit. Every copy adds to the effect |
| Weapons | 10 types, each with its own chain of cuts | Temper, reforge, fuse |
| Gear | 10 slots, 8 sets with bonuses at 2 and 4 pieces | Temper, reforge, fuse |
| Powers | 24, carry 4 | A second tome raises the level |
| Runes | 10, two in each power | Mix freely |
| Legendary effects | 14 | Found on legendary gear |

- **Forge**: temper (stronger), reforge (new bonuses), fuse three items of a rarity into one of the
  next, fuse two relics into a new one.
- **Wardrobe**: wear the look of any gear you have found, plus hair, eyes, skin and dyes.
- Bonus damage from relics never sets off other relics, so stacks grow without endless chains.
- Life steal heals at most a tenth of your health each second.

## Kept after death
Arts, techniques, echoes, the looks you found and the relics you discovered.

## Combat
A dash turns your cut into a thrust, a slide into a rising cut, a leap into a plunge.
Colored bolts can be cut or parried back. Two elements on one enemy react.

## Code map
`data.gd` all numbers and texts, `look.gd` item models, `doll.gd` the character, `thumbs.gd` item
pictures, `arena.gd` floors, `game.gd` rules, `player.gd`, `enemy.gd`, `ui.gd` menu style,
`menus.gd` pages, `hud.gd` fight display.

## Checks
- `tests/run_all.sh <godot> [seed]` rules, loot, floors, controls and bot climbs
- `tests/deep.sh <godot> <floors...>` how hard the tower is further up
- `tests/shots.sh <godot> <folder>` screenshots

## Questions for the next play session
1. Do you want to open one more door, every time?
2. Can you tell items apart at a glance?
3. When does a build feel broken in a good way, and when does it get dull?

## Ideas for later
Music, real character animation, secrets and events, more enemies and bosses, a story.

Older versions: `archive/2d-graybox`, `archive/3d-first`, `archive/3d-second` (one arena a floor).
