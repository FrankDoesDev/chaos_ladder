# Changelog

Newest first. Every version is a git tag: `git checkout v0.4.0` brings that version back,
`git switch -` goes back to where you were. Versions before 0.5.0 were rebuilt from snapshots without
their pictures, fonts and sounds, so they are for reading, not for playing.

## Not released yet
- Nothing changes for players. Under the hood: the numbers worth balancing, the colors and light of every region, and
  the loudness of every sound each have one place now (`data.gd`, `curve.gd`, `mix.gd`). The game keeps them locked.
- The tower can use rooms laid out by hand among the ones it makes up (`rooms.gd`, none yet). A new enemy or power can
  be like an existing one, with numbers, color and size of its own (`like` in `data.gd`).
- Gear has its numbers in one place too: rarities, what pieces can roll, curses, armor sets, off hands, legendary
  effects, runes, floor changes and how far stacking goes. Texts take their numbers from there, so they cannot disagree.
  There is room for pieces of gear made by hand (none yet).
- `release/check.py` goes through the finished download and stops the release if it holds anything but committed
  files of the game.
- **Relic cards** use one size of words that fits the card. Long relics used to end in tiny print.

## v0.13.1 - Masculine looks (2027-01-01)
Asked for: more masculine haircuts and such, because the hero had drifted from androgynous to feminine.
- **The cause**: every haircut, even the short ones, had long strands down to the chin, and the face had gained
  lashes, blush and a pointed chin. Short haircuts lost those strands.
- **Faces**: Even (the new default, plain and androgynous), Sharp, Square, and Soft, which is the old one.
- **Eleven short haircuts**: undercut, crew cut, side part, combed back, mohawk, tousled, warrior's tail, locs,
  flat top, shaved, layered. 25 in all, shown from short to long.
- **Seven beards**: stubble, moustache, goatee, short, full, braided, sideburns. They fit every face.
- **Builds**: Medium (the new default, shoulders a little wider), Broad, and Slim, which is the old one. Armor grows with you.

## v0.13.0 - Playtest notes (2027-01-01)
Asked for, after a playtest: chests that do not flicker, powers on the buttons you like, enemies that
resist being thrown, clear forge uses and prices, text that fits, softer effects, marks on new things, a
clearer map, a salvage button that does what it says, more looks, calmer neon floors, a parry worth using.
- **The Grimoire works like the bag.** Tomes and runes are kept. Put any power on any button, swap two, or put
  one away with its runes. A fifth tome no longer replaces anything. A power put in during a fight warms up first.
- **Attacks can be read.** A ring closes around an enemy that is about to strike: orange means parry as it shuts,
  red means get away. Its weapon flashes and rings when a parry pressed now is on time.
- **The parry** has a longer window, leaves an enemy open for three seconds, and makes your next cut 1.5 times as strong.
- **Enemies** learn on the way up, from floor 3 to 12: they swing and recover faster, turn with you for longer, and step in to reach you.
- **Keeping their feet.** From floor 3 an enemy may stand firm when thrown or pushed, more often higher up and when
  thrown again and again, and may recover in the air.
- **Forge**: a flame over it for every use left, with a count, and the same on its page.
- **Prices** float large above shrines and wares while you are in the room. The blood shrine shows its price too.
- **Map**: rooms you have not visited are dark with a broken outline, cleared rooms are gray with a green tick, and
  rooms where something is left keep their color. There is a legend, and the small map shows the same.
- **Glowing yellow marks** on new gear, relics, tomes, runes, secrets, feats, styles and techniques, and on the tab they are in.
- **Salvage the weak** takes everything without a green arrow, up to the rarity you set, and says how many that is.
- **Softer effects**: voids, clouds, blasts, fire, beams, bolts and ladder clouds are smoke and light instead of solid shapes.
- **Looks**: 14 haircuts, colored hair tips, 7 face marks, 8 extras, and more hair, eye and skin colors.
- **Neon Shrine**: the glaring pink outlines are gone and the colors are calmer.
- **Ladder rooms**: the pillar of light no longer stands in the room you are in.
- **Text** shrinks or wraps before it can leave its box, and a test checks every page.
- **Chests** rebuilt so that no two parts share a surface. `tests/chests.gd` looks for flicker from every side.

## v0.12.0 - The complexity curve (2026-12-30)
Asked for: fewer and clearer relics, a page with every stat, deleting saves with the controller, a tower
boss on floor 30, an endless mode behind a portal, earlier secrets, bigger and more varied rooms, and
ladders that start simple.
- **The curve.** `scripts/curve.gd` says on which floor each thing first appears. Floor 1 is as plain as possible.
- **Relics**: similar ones merged, 77 left, in plain words. Old climbs keep theirs as the merged ones.
- **Character page** in the pause menu: every stat and effect, and what each one comes from.
- **Controller**: save files can be deleted (X, or down to Delete), and every page is tested for reach.
- **Rooms**: larger, ten shapes, eleven layouts inside.
- **Ladders**: twelve kinds. One plain ladder on floor 1, two simple ones on 2 and 3, then more and stranger.
- **The roof** on floor 30, with the Ladderwright. Beating him opens the way home and The Endless Suffering:
  it takes everything you carry, and goes on without a roof, harder.
- **Secrets** open on floors 3, 5, 10, 15 and 20.
- **Feats**: 17 deeds that put new relics, weapons and omens into the tower for good.
- **Balance**: relics that repeat a cut counted your bonuses twice; no longer. Bosses brace against huge
  bursts and cannot be kept off balance for a whole fight.
- **A download** for Windows: `release/build.sh` makes it, with credits and licenses inside.
- **No locked doors for ever**: an enemy that cannot walk to you for seven seconds is brought back into the fight.

## v0.11.0 - The deep floors (2026-12-30)
Asked for: no more items scrapped by accident, hands that really hold weapons, nothing clipping through
the hero, something new that changes the game every five floors, new threats that hurt, a climb you can
see, clearer stacking, no more wall jump exploit.
- **Five great secrets.** The bosses of floors 5, 10, 15, 20 and 25 each open one, on its own page.
  - *Forms*: write combos of three deeds and choose what they set off. Practice makes them stronger.
  - *The Stray*: a beast that becomes what you feed it, and carries relics in its belly that count twice.
  - *The Loom*: tie a power to a deed (a parry, a dodge, a fifth kill) and it casts itself.
  - *Your Domain*: fill it by fighting, then open a place with your own law, at a price you pick.
  - *Broken Laws*: break a rule of the game for the rest of the climb. Each has a drawback.
- **Five great threats**, starting on floors 6, 11, 16, 21 and 26. The Magpie steals relics and must be
  hunted down. Rust mites eat your gear. The dark swallows rooms and hollows out your health. Your own
  double takes your powers. The tower learns how you fight, and resists it.
- **A small menu on every item** (X on a controller, right click): equip, move, drop, salvage.
  Salvaging Rare or better asks first. Options has a switch for that.
- **Weapons are held the way they really are**, after photos and manuals: claws on the back of the hand,
  scythes by their two grips, long blades in both hands. The swings follow from that.
- **Hands, arms and capes stay outside the body.** Capes sway a little. The face is softer.
- **You climb the ladder** hand over hand, into a cloud that glows in the color of its danger.
- **Stacking is explained**: every relic says what your copies do and what one more would add.
- One wall kick for each jump, and rooms have a ceiling.
- Fixed: the fuse list at the forge ran off the page. Now it has pages.
- Tests: `secrets`, `threats` and `holds` in the bot, the secrets pages with a controller.

## v0.10.0 - A bigger cast (2026-12-29)
Asked for: a better hero, even more enemies and relics, no ballooning power, icons of the right size,
a Comet Rush you can see, a scythe that swings like one.
- **New hero.** Elbows, knees, real hands, a coat and a scarf, five hairstyles, new ways to stand and run.
  Long weapons are held in both hands.
- **14 new enemies**, each with its own trick: letters that dive, toads that pounce, a mole that digs up
  under you, a crab whose shell turns blades, a chanter that shields others. One new boss, two new mini
  bosses. Every floor picks its own cast, and new kinds are introduced with a hint.
- **35 new relics** with models, 127 in all. Most change how you fight and few simply add damage.
  Four are made at a forge, two are pacts.
- **Power no longer balloons.** Stacking gives full value at first, then adds less and less (`D.SOFT`).
  Test climbers past floor 16 used to need 0.05 to 0.09 seconds a kill. Now it is 0.3 to 1.0 or more.
- **Comet Rush flies.** You become the comet, with fire behind you and a crater where you land.
- **Scythes and all other blades** turn their edge into the cut, and spins turn the whole body.
- Signs over pickups and doors are all the same size now, whatever their picture is.
- Models for the wolves, blades and golems that fight for you.
- Fixed: for one frame at the start of a climb you saw your sword from the inside.
- Tests: `charms` checks the new relics and the limits, `RELICS=5 tests/deep.sh` a climber who opens everything.

## v0.9.0 - Wild runs (2026-12-29)
Asked for: no placeholder sounds, much better models, working dual wield and lantern, doors that show
what is behind them, a new ladder system, far more items, rooms and events, and a high score.
- **Ladders are gambles.** Each one names its danger and its prize, from Calm to Mad, and sometimes a
  black ladder tells you nothing. Every climb starts under an omen, and some dangers leave scars.
- **High score.** Kills, floors and nerve count. Dangerous ladders raise nerve, which multiplies
  everything. The best climbs are on the new Records page.
- **Never the same twice.** 18 events, trials, vaults, hidden doors, roaming enemies, 7 mini bosses,
  6 kinds of floor plan, new room shapes, larger maps, floor vents.
- **More to find.** 40 new relics, 4 new weapons (glaive, claws, nodachi, cleaver), 4 new off hands (bell, skull,
  banner, censer), more runes, powers, traits and unique effects.
- **New models** for every enemy, your character, all weapons, armor, off hands, chests and relics.
  Enemies walk, swing their arms and look at you. `art/pipeline` builds all of them:
  `blender -b --python art/pipeline/build.py -- [names]`.
- **New sounds** for everything, mixed from CC0 recordings by `sounds/build.py`.
- Fixed: both hands cut with paired weapons, in third person too. Lanterns hang from their ring and swing.
- Doors show the symbol of the room behind them.
- Tests: `wild` and `kin` in the bot, pictures of enemies, hands, armor, ladders and events.

## v0.8.0 - Soundtrack (2026-12-29)
Asked for: a chiptune power metal soundtrack.
- Four songs and a lament, written for the game: "Every Rung Was a Sword" (title), "Steps of Steel"
  (odd floors), "No Two Floors Alike" (even floors), "It Guards the Way Up" (bosses), "You Fell" (death).
- The music follows the climb. Exploring is calm: arpeggios, soft bass. When a room locks, guitars,
  double bass drums and twin leads join in step, and they leave when you win. Menus muffle it.
- Separate volumes for music and sounds, on the title and in the pause menu.
- `music/compose.py` writes every note and sound. Change it and run it to change the songs.
- Tests: the right song at every moment, layers of equal length.
- `brand/app-icon.ico`, the icon of the desktop shortcut.

## v0.7.0 - Title screen and save files (2026-12-29)
Asked for: a title screen from the brand kit that does not look like the pause menu, save files
instead of classes.
- **Title screen.** The menu is the logo: a gold ladder with a rung for every choice, and the one you
  are on breaks loose as the red sword. Behind it, a ladder made of swords climbs up the tower.
- **Foot of the ladder.** Opening a file lowers the view to your character, in the gear of your climb.
  Relics, Wardrobe, Arts and Altar open from there.
- **Three save files**, each with its own progress, look and climb. Deleting asks first. The single
  save from before becomes file I, and a copy of it stays beside it.
- **Climbs are saved** on arriving at a floor. "Save and leave" in the pause menu, or just closing the
  game, brings you back to the start of that floor: the same rooms and loot, so no second roll.
- **No more classes.** Everyone starts with the Swordsman's longsword, Blade Wave and bonuses.
- Options on the title too, with new ones for sound and full screen. They count for all files.
- W, A, S, D and the arrow keys move through menus, Esc or B goes back.
- Tests: save files, resumed climbs, the new title with mouse, keys and controller.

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
