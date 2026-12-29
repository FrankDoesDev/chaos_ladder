# Chaos Ladder

A first-person, melee-first, high fantasy sword roguelike. You climb a tower that never ends, and every
floor changes the rules. You die, but your swordsmanship stays with you.

## Two kinds of progress
| Lost on death | Kept forever |
|---|---|
| Gear, powers, boons, gold | **Arts**: Blade, Guard, Footwork, Sorcery, Calling. They level by being used |
| | **Techniques**: new moves that Arts unlock |
| | **Echoes**: earned by climbing, spent at the foot of the ladder |

## One floor
Fight waves -> loot chest -> pick one of two ladders (each shows its rule changes)
-> pick a boon, spend gold -> climb. A boss guards every fifth floor.

## Movement
Fast run, double jump, two dash charges, slide, plunge, wall kick. Moves flow into
each other: a slide jump keeps its speed, and what you were doing picks your cut.

| Coming out of | Your cut becomes |
|---|---|
| Standing | A three-cut chain, the third is heavy |
| Holding | A charged cut |
| A dash | A long thrust |
| A slide | A rising cut that throws enemies into the air |
| The air (press slide) | A plunge that hits all around |

## Reflecting and elements
- Colored bolts can be sent back: cut them (goes where you look) or parry them
  (flies back to the sender, much stronger). Crimson orbs cannot be returned.
- Returning a bolt, or cutting a brazier, puts that element on your blade.
- Two different elements on one enemy react: Shatter, Combustion, Overload, Sunder,
  Brittle, Contagion. The Grimoire page lists them.
- Elemental enemies shrug off their own element and fear the opposite one.

## Interface
Style lives in `scripts/ui.gd`, clickable parts in `slab.gd`, pages in `menus.gd`,
the fight display in `hud.gd`. Change `ui.gd` to restyle everything at once.

## What is in the prototype
- 4 classes, 4 sword types, 5 gear slots, 5 rarities, legendary effects
- 10 powers, including 3 summons
- 14 floor changes that stack as you go higher
- Keyboard and mouse, or any controller
- 7 enemy types, elites, 3 bosses, 5 tower regions that repeat, stronger each time

## Questions this prototype must answer
1. Does swinging, parrying and dashing feel good on floor 1 with no upgrades?
2. Do the floor changes alter how you play, or only the numbers?
3. After dying, do you want to go straight back in?

## Next, depending on the answers
1. Combat feel: more enemy tells, more techniques per sword type
2. Real models, animation, sound and music (CC0, listed in CREDITS.md)
3. Rooms and vertical spaces, not just arenas; events, shops, secrets
4. A story told by the tower, class-specific power trees

The first idea, a 2D game, is kept in `archive/2d-graybox`.
The first 3D version, before the new movement and menus, is in `archive/3d-first`.
