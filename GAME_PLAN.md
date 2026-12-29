# Chaos Ladder

A first- and third-person fantasy sword roguelike where **loot is the whole loop**. You climb a tower that
never ends. Every floor is a different maze of rooms, and everything you find changes how you
fight, how you move and how you look.

## The loop
Explore the floor's rooms -> fight, open, buy, pray, forge -> grow a stranger and stronger
character -> find the ladder -> choose the next floor's rules -> climb. A boss guards every fifth floor and leaves a gift of relics.

## The look
Flat bright colors, dark outlines, simple shapes. Every item has its own model, and its menu
picture is a photo of that model. What you wear is what you see, in your hands and in third person.
Eight regions, each with its own colors and furniture.

## A floor
6 to 12 rooms joined by corridors, doors and ramps, at different heights. A door's color and sign
say what is behind it: fight, elite, treasure, shop, forge, shrine, exit. The game checks that every
room can be reached and builds another floor if not.

Lean floors hold one room without a fight, fair ones two, rich ones three. Which ones, nobody knows.

## Danger
- Assume that players always take the best thing. The tower stays just above what that gives them.
- 60% of every hit is a wound. Only flasks, red orbs, climbing and bosses heal wounds.
- The tower does not follow the player's strength. It has a rhythm of five floors: easier after a
  boss, hardest before the next, so you feel strong at times and hunted at others.
- What opens when is in `data.gd`: `FROM`, `TOP_RARITY`, `RELIC_FROM`, `RHYTHM`.
- Target: a bot with average reflexes and perfect choices dies around floors 4 to 7.

## Loot is scarce, so that it matters
- Two of a floor's fights, sometimes three, hold a relic, gear or magic. Other fights pay gold.
- Treasure room: three chests, open one. Shrine: pray at one. Forge: two works, then it is cold.
- Ordinary enemies almost never drop loot. An elite gives one choice of two relics or a rare piece of gear.
- Target: about 3 relics a floor, and an ordinary enemy takes 3 cuts on floor 1 and about 8 on floor 12.
  `tests/curve.sh` measures this. The version before gave 8 relics a floor and one-cut kills from floor 8.
- Neither standing still nor ground pounding alone may win rooms. `run_all.sh` tests both.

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
- Life steal heals at most a twentieth of your health each second.

## Kept after death
Arts, techniques, echoes, the looks you found and the relics you discovered.

## Combat
A dash turns your cut into a thrust, a sprint into a rising cut. In the air the sprint
button is a ground pound: harder from higher up, ready again after 4 seconds, an opener and not a finisher.
Colored bolts can be cut or parried back. Two elements on one enemy react.

## Code map
`data.gd` all numbers and texts, `look.gd` item models, `doll.gd` the character, `thumbs.gd` item
pictures, `arena.gd` floors, `game.gd` rules, `player.gd`, `enemy.gd`, `ui.gd` menu style,
`menus.gd` pages, `hud.gd` fight display.

## Checks
- `tests/run_all.sh <godot> [seed]` rules, loot, floors, controls and bot climbs
- `tests/curve.sh <godot> [seed]` relics, cuts per enemy and danger, floor by floor
- `tests/planes.gd` finds surfaces that share a place and would flicker
- `tests/closeups.gd` pictures of corners and doorways, with a number for shimmer
- `tests/deep.sh <godot> <floors...>` how hard the tower is further up
- `tests/shots.sh <godot> <folder>` screenshots

## Questions for the next play session
1. Do you stop and think before you take or buy something?
2. Can you tell items apart at a glance?
3. On which floor does it get too easy, or too hard?

## Ideas for later
Music, real character animation, secrets and events, more enemies and bosses, a story.

History: CHANGELOG.md. Ideas and open points: BACKLOG.md. Older versions are git tags.
