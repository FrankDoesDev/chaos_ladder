# Changelog

Newest first. Every version is a git tag: `git checkout v0.4.0` brings that version back,
`git switch -` goes back to where you were. Versions before 0.5.0 were rebuilt from snapshots without
their pictures, fonts and sounds, so they are for reading, not for playing.

## v0.6.1 - Logo (2026-12-29)
- Brand kit in `brand/`: logo, app icon, colors, type and a brand board.
- The logo is on the title screen and the loading picture, the icon on the game window.

## v0.6.0 - Danger and unlocks (2026-12-29)
Asked for: too much power in the first floors, no sense of danger, health comes back by itself,
features should open later, floors should not be predictable.
- **Wounds.** 60% of every hit stays, shown as a striped part of the health bar. Rice Balls, life
  steal, lanterns and healing powers only heal up to it. Flasks (40%), red orbs (6%), climbing (20%)
  and beating a boss (50%) heal wounds.
- Clearing a room no longer heals. You start with 2 flasks, not 3. Red orbs drop half as often.
- **Things open as you climb**: shops from floor 2; forges, runes, rare finds and elites from 3;
  shrines and healing relics from 4; fusing gear from 5; epics from 6; fusing relics from 8;
  legendaries from 9. The first boss pays out epics early. A line on arrival announces what is new.
- **Floors differ.** Lean floors hold one gift room, fair ones two, rich ones three. Never two rich
  floors in a row. Shops, forges and shrines are no longer promised.
- Two of a floor's fights usually hold loot, not three. Purses are smaller and enemies pay about half.
- Enemies follow a rhythm: easier right after a boss, hardest just before the next.
- Tests: a bot that always takes the best item, checks for wounds and unlocks.

## v0.5.0 - Scarcer loot, sprint, steady walls (2026-12-29)
Asked for: too powerful too fast, too much loot, flickering walls, sprint instead of slide.
- Relics by floor 5: 38 before, 15 after. One choice a room: one chest, one shrine, two forge works.
- Ground pound is an opener with a 4 second rest. Life steal and circling blades are weaker.
- Enemies are tougher and grow faster. Permanent arts give smaller bonuses.
- Left stick click or Ctrl sprints. A cut out of a sprint throws enemies up.
- Walls no longer overlap, outlines are solid lines.

## v0.4.0 - Loot as the whole loop (2026-12-28)
- Floors are mazes of rooms with a map. 51 stacking relics, 10 weapons, 8 gear sets, 24 powers, runes.
- Forge, shops, shrines, bosses, wardrobe, third person, eight regions, new menus.

## v0.3.0 - Melee focus (2026-12-28)
- Reflecting bolts, element reactions, ascendance, new movement, combat and menus.

## v0.2.0 - First 3D version (2026-12-28)
- First person, classes, items, powers, summons, controller support. Renamed to Chaos Ladder.

## v0.1.0 - 2D gray box (2026-12-28)
- Proof of concept. Dropped for 3D.
