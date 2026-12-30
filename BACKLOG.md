# Backlog

Move a line to CHANGELOG.md when it is done.

## Fix next
- A test climb rarely gets stuck walking to the exit room (2 of 24 or so, floors 3 and 6, "square" rooms). Fights
  do start when standing in the middle of any room, so look at the path or the doorway, or the bot itself.
- Mark the models of merged relics as unused in `tracking/ASSETS.csv`, add `wright.glb` there and in CREDITS.

## Watch while playing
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
- Permanent unlocks between climbs: earn the right to find new relics or weapons.
- Enemies that punish standing still and jumping in circles.

## Later
- Great secrets and threats past floor 26.
- A story.
- A page about every enemy you have met (`save.met` already knows them).
- Models for the props of events (well, clock, smith), which are still simple shapes.
- Export a Windows build that runs without Godot.
