# Backlog

Move a line to CHANGELOG.md when it is done.

## Watch while playing
- Are the closing rings clear in a crowd, or too much? Is the flash early enough? `GLINT` in `enemy.gd`, `PARRY_TIME` in `player.gd`.
- Do enemies stand firm too often for a build that throws them? `sturdy` in `curve.gd`.
- Is the Ladderwright hard enough by hand? Test climbs with the best of everything need about 20 seconds.
- Do Mad ladders pay enough for what they do to you? Is the black ladder worth it?
- Test climbs ended anywhere from floor 2 to past floor 12. Does that spread feel exciting or unfair?
- Are the new sounds balanced against the music?
- Is the music too loud or soft beside the sword sounds? Does any song get tiring?
- The Spellblade, Caller and Vanguard bonuses are gone. Could they return as relics or gear?
- On which floor does it get too easy, or too hard? Floor 4 is meant to be the first real wall.
- Does a wound feel fair? The share that stays is `WOUND` in `player.gd`.
- Is a lean floor tense or just empty?
- Do stacks feel worth it now that they add less and less? The limits are `SOFT` in `data.gd`.
- Which great secret is too strong, and which one do you never use? The numbers are at the top of `secrets.gd`.
- Do the great threats set you back enough, or too much? Theirs are in `threats.gd`. Bots rarely meet all five.
- Is the ladder climb too long when you see it for the twentieth time?
- Is the Paper Double or the Straw Double too good at keeping you alive?

## Next, from feedback
- **A full rebalance, in a session of its own.** Gear, relics, powers, gold, enemy health and strength, floor by floor.
  Start from `tests/curve.sh`, and from how the faster enemies and the stronger parry of 0.13.0 feel by hand.
- The check that ground pounding alone does not win rooms on floor 6 fails by luck now and then (it wins about one
  room in ten, and now and then three of six). Look at it with the rebalance.
- Enemies that punish standing still and jumping in circles.

## Later
- Great secrets and threats past floor 26.
- A story.
- A page about every enemy you have met (`save.met` already knows them).
- Models for the props of events (well, clock, smith), which are still simple shapes.
