extends RefCounted
## Strange encounters. Each offers a few choices, and most of them are bets.
## A choice: {title, sub, art, able, run}. run() does it and returns what happened.

const D := preload("res://scripts/data.gd")
const Wild := preload("res://scripts/wild.gd")

const LIST := {  # what stands in the room, and what the page says
	stranger = {name = "Somebody in a Hood", art = "caller", text = "\"I have something that wants to be yours,\" they say, and hold out a hand."},
	well = {name = "A Well That Talks", art = "mana", text = "\"Throw something in,\" says the well. \"Or come and get it yourself.\""},
	statue = {name = "A Statue of You", art = "swordsman", text = "It wears what you wear. It looks more tired than you feel."},
	cards = {name = "Three Cards", art = "gamble", text = "Three cards lie face down on a small table. Nobody else is here."},
	tea = {name = "A Tea Party", art = "flask", text = "Five goblins sit around a pot. One of them pushes a cup toward you."},
	mirror = {name = "A Cracked Mirror", art = "parry", text = "Your reflection carries other things than you do."},
	smith = {name = "The Drunk Smith", art = "temper", text = "\"Best smith in this tower,\" the smith says, missing the anvil. \"Give me your sword.\""},
	nest = {name = "A Warm Nest", art = "boon", text = "A single egg, as big as your head. Something inside is knocking."},
	skeleton = {name = "Dice With a Skeleton", art = "skull", text = "It has been waiting for somebody to play with. It has nothing left to lose."},
	bleeding = {name = "A Door That Is Thirsty", art = "blood", text = "There is no handle, only a bowl. The bowl is empty."},
	climber = {name = "Another Climber", art = "swordsman", text = "They sit against the wall, holding their side. \"Do you have a flask?\""},
	clock = {name = "A Stopped Clock", art = "cooldown", text = "It stopped the moment you came in."},
	knives = {name = "The Altar of Knives", art = "blade_spirits", text = "Give something up, says the writing. It does not say what you will get."},
	voice = {name = "A Voice in the Wall", art = "silence", text = "It knows your name, and how far you got last time. It is laughing."},
	fountain = {name = "The Fountain of Numbers", art = "luck", text = "The water is full of small bright numbers. Some of them are red."},
	bridge = {name = "A Rope Into the Dark", art = "climb", text = "It hangs from a hole in the ceiling. It moves, as if somebody was already on it."},
	# These have rooms of their own
	campfire = {name = "A Quiet Fire", art = "rest", text = "Somebody left it burning. For a moment nothing is trying to kill you."},
	home = {name = "The Way Home", art = "rest", text = "A small door, and behind it a lot of stairs. They all lead down. You can smell bread."},
	suffering = {name = "The Endless Suffering", art = "void_orb", text = "It is the same tower. It has no roof this time. It takes everything you carry, and everybody in there is stronger than they were."},
	wheel = {name = "The Wheel", art = "gamble", text = "Eight fields, and one of them is very small. It costs more every time."},
}
const OWN_ROOM := ["campfire", "wheel", "home", "suffering"]

static func choice(title: String, sub: String, art: String, run: Callable, able := true) -> Dictionary:
	return {title = title, sub = sub, art = art, run = run, able = able}

static func pay(g, gold: int) -> void:
	g.player.gold -= gold
	g.fx.sound("gold")

static func hurt(g, part: float) -> void:
	## Never deadly.
	var p = g.player
	var toll: float = minf(p.max_hp * part, p.hp - 1.0)
	p.hp -= toll
	p.wounds = minf(p.max_hp * 0.95, p.wounds + toll)
	g.fx.sound("hurt")

static func ambush(g, kinds: Array) -> void:
	for k in kinds: g.spawn_enemy(k, g.arena.free_spot(6.0, g.player.position))
	g.fx.sound("warn")

static func relics(g, more: float, lowest := 0) -> void:
	g.offer(D.roll_relics(g.luck() + more, 3, lowest).map(func(x): return ["relic", x]), g.front())

static func leave(words := "Walk on") -> Dictionary:
	return choice(words, "", "move", func(): return "")

static func choices(g, id: String) -> Array:
	var p = g.player
	var f: int = g.floor_number
	var cost := func(base: float) -> int: return g.price_at_floor(base)
	match id:
		"stranger":
			var ask: int = cost.call(90)
			return [
				choice("Shake the hand", "A strong relic that also takes something", "cursed", func():
					var it: String = g.a_pact()
					g.take_relic(it)
					return "The hand is empty. You carry %s now." % D.RELICS[it].name),
				choice("Ask what else they have", "%d gold for a fine relic" % ask, "golden", func(): pay(g, ask); relics(g, 0.4, 2); return "They lay out three things and are gone.", p.gold >= ask),
				leave()]
		"well":
			var coin: int = cost.call(35)
			return [
				choice("Throw in gold", "%d gold. It may be thankful" % coin, "golden", func():
					pay(g, coin)
					var r := randf()
					if r < 0.45: p.heal(p.max_hp, true); return "\"Better.\" All your wounds close."
					if r < 0.7: relics(g, 0.4); return "\"Here, I do not need these.\""
					return "\"Thank you,\" says the well. That is all.", p.gold >= coin),
				choice("Climb down", "Costs a quarter of your health. There is gear down there", "climb", func(): hurt(g, 0.25); g.offer(g.gear_choice(2, g.luck() + 0.5, 2), g.front()); return "It was deeper than it looked. You come back with something."),
				leave()]
		"statue":
			return [
				choice("Trade places for a moment", "A fine relic, and a scar for the rest of the climb", "cursed", func(): var s: String = g.scar(); relics(g, 0.4, 2); return "When you step down again, something is different: %s." % Wild.SCARS[s].name),
				choice("Break it", "Something is inside. Or somebody", "fight", func():
					if randf() < 0.5: relics(g, 0.3); return "It was hollow, and full."
					ambush(g, ["duelist"] if f >= 3 else ["husk", "husk", "husk"]); return "It was not a statue."),
				leave()]
		"cards":
			var deck := [0, 1, 2]
			deck.shuffle()
			var turn := func(i: int) -> String:
				match deck[i]:
					0: relics(g, 0.6, 2); return "The Star. Three fine relics lie on the table."
					1: g.purse(60); return "The Coin. The table is full of gold."
				var s: String = g.scar()
				return "The Fool. You feel worse: %s, %s." % [Wild.SCARS[s].name, Wild.SCARS[s].text.to_lower()]
			return [choice("The left card", "One is very good, one is good, one is a scar", "luck", func(): return turn.call(0)), choice("The middle card", "", "luck", func(): return turn.call(1)), choice("The right card", "", "luck", func(): return turn.call(2)), leave()]
		"tea":
			return [
				choice("Drink", "It smells of mint, and a little of metal", "flask", func():
					if randf() < 0.65: p.heal(p.max_hp * 0.6, true); return "It is very good tea. You feel much better."
					hurt(g, 0.2); return "It was mostly metal. The goblins find this very funny."),
				choice("Take the pot and run", "They will not like it", "fight", func(): g.take_relic("teapot"); ambush(g, ["thief", "skitter", "skitter", "husk", "husk"].slice(0, 3 + int(f > 3) * 2)); return "The pot is yours. The guests are standing up."),
				leave("Thank them and go")]
		"mirror":
			return [
				choice("Reach through", "Every relic you carry turns into another of its kind", "twin", func():
					var had: Dictionary = p.relics.duplicate()
					p.relics = {}
					for id2 in had:
						if D.RELICS[id2].has("fused") or D.RELICS[id2].has("pact"): p.relics[id2] = had[id2]; continue
						for i in had[id2]:
							var n: String = g.like(id2)
							p.relics[n] = p.relics.get(n, 0) + 1
					p.refresh()
					return "Your pockets feel strange. Everything in them is new.", not p.relics.is_empty()),
				choice("Smash it", "The frame is silver. Seven years, they say", "scrap", func(): g.purse(80); g.scars.append("unlucky"); p.refresh(); return "Good silver. You feel watched."),
				leave()]
		"smith":
			return [
				choice("Hand over your weapon", "Two times in three it comes back far better", "temper", func():
					if randf() < 0.66: p.gear.weapon.plus += 3; p.refresh(); p.redress(); return "Three blows, all of them perfect. Nobody is more surprised than the smith."
					p.gear.weapon.plus = maxi(-3, p.gear.weapon.plus - 2); p.refresh(); p.redress(); return "\"There,\" says the smith. It is bent."),
				choice("Buy the smith a drink", "Costs a flask. You get something from the cart", "flask", func(): p.flasks -= 1; g.offer(g.gear_choice(3, g.luck() + 0.3, 1), g.front()); return "\"Take one. They are all mine. Probably.\"", p.flasks > 0),
				leave()]
		"nest":
			return [
				choice("Take the egg", "Carry it and see what hatches", "boon", func(): g.take_relic("egg"); return "It is warm, and it knocks when you walk."),
				choice("Eat the egg", "+25 health for this climb", "health", func(): g.blessing({health = 25}); p.heal(25); return "You feel strong. And a little ashamed."),
				choice("Wait for the mother", "She will not be happy. She has things", "fight", func(): ambush(g, ["brood"] if f >= 3 else ["skitter", "skitter", "skitter", "skitter"]); g.owed = 1; return "She is home early.")]
		"skeleton":
			var bet: int = maxi(10, int(p.gold / 2.0))
			var own: Array = p.relics.keys().filter(func(x): return not D.RELICS[x].has("fused"))
			var thing: String = own.pick_random() if own else ""
			return [
				choice("Bet half your gold", "%d gold, double or nothing" % bet, "golden", func():
					p.gold -= bet
					if randf() < 0.5: p.gold += bet * 2; g.fx.sound("gold"); return "Two sixes. It pays with somebody else's gold."
					g.fx.sound("deny"); return "It rattles. You think that is laughter.", p.gold >= 20),
				choice("Bet a relic", ("%s: two more of it, or none" % D.RELICS[thing].name) if thing != "" else "You have none", "relics", func():
					if randf() < 0.5: g.take_relic(thing); g.take_relic(thing); return "You win. It had two of them all along."
					p.add_relic(thing, -1); g.fx.sound("deny"); return "It puts it between its ribs, with the others.", thing != ""),
				leave()]
		"bleeding":
			return [
				choice("Fill the bowl", "Costs 40% of your health. Doors like this hide treasure", "blood", func(): hurt(g, 0.4); g.offer([["relic", D.roll_relic(g.luck() + 0.5, 2)], ["relic", D.roll_relic(g.luck() + 0.5, 2)], ["item", D.make_item(f, g.luck() + 0.5, "", 3)]], g.front()); return "The door drinks, and opens a little.", p.hp > p.max_hp * 0.42),
				choice("Fill it with somebody else", "Something is coming down the stairs", "fight", func(): ambush(g, g.pack(5)); g.owed = 1; return "There will be plenty of blood in a moment."),
				leave()]
		"climber":
			return [
				choice("Give them a flask", "They have something for you", "flask", func(): p.flasks -= 1; relics(g, 0.4, 1); return "\"I will not need these. Get further than I did.\"", p.flasks > 0),
				choice("Take their bag", "They cannot stop you. Others will hear of it", "backpack", func(): g.purse(40); g.scars.append("marked"); p.refresh(); g.offer(g.gear_choice(2, g.luck() + 0.4, 2), g.front()); return "They say nothing. You are marked now."),
				leave()]
		"clock":
			return [
				choice("Wind it up", "This floor changes its mind about everything", "cooldown", func():
					g.changes = g.roll_changes(maxi(1, g.changes.size()))
					p.refresh()
					return "It ticks. The floor is now: %s." % ", ".join(g.changes.map(func(c): return D.CHANGES[c].name))),
				choice("Push the hands forward", "All your powers rise a level. You lose 15% of your health for good", "spell", func():
					g.blessing({health_pct = -0.15})
					for x in p.powers: if x != null: x.level += 1
					return "A few years pass. You remember them all."),
				leave()]
		"knives":
			var lowest := ""
			for x in p.relics: if not D.RELICS[x].has("pact") and (lowest == "" or D.RELICS[x].rarity < D.RELICS[lowest].rarity): lowest = x
			return [
				choice("Give a relic", ("%s, for one of a better kind" % D.RELICS[lowest].name) if lowest != "" else "You have none", "relics", func():
					var tier: int = mini(4, D.RELICS[lowest].rarity + 1)
					p.add_relic(lowest, -1)
					g.take_relic(D.loose(tier).pick_random())
					return "The knives turn it over, and give you something else.", lowest != "" and not D.RELICS[lowest].has("fused")),
				choice("Give a finger's worth", "A scar for +14% damage for this climb", "blood", func(): var s: String = g.scar(); g.blessing({damage = 0.14}); return "It hardly hurts. You have: %s." % Wild.SCARS[s].name),
				leave()]
		"voice":
			return [
				choice("Laugh back", "Your Nerve grows by 0.75. Something heard you", "nerve", func(): g.nerve += 0.75; ambush(g, [D.MINIS.pick_random()] if f >= 3 else g.pack(4)); return "It stops laughing. Then the wall opens."),
				choice("Ask how far you will get", "It might be in a good mood", "luck", func():
					if randf() < 0.5: g.blessing({luck = 0.35}); return "\"Further than last time.\" Your luck grows."
					g.next_grim = true; return "\"Not far.\" It sounds as if it knew something about the next ladder."),
				leave("Do not answer")]
		"fountain":
			var sip := func() -> String:
				var k: String = D.AFFIXES.keys().pick_random()
				var a: Dictionary = D.AFFIXES[k]
				var good := randf() < 0.72
				var much: float = snappedf(randf_range(a.least, a.most) * (1.3 if good else -0.9), 0.01 if D.STATS[k][1] else 1.0)
				g.blessing({k: much})
				return "%s for the rest of this climb." % ", ".join(D.describe({k: much}))
			return [
				choice("Take a sip", "One number for this climb. Most are good", "mana", sip),
				choice("Drink deep", "Four numbers", "health", func(): return "\n".join([sip.call(), sip.call(), sip.call(), sip.call()])),
				leave()]
		"bridge":
			return [
				choice("Climb it", "It skips the rest of this floor. Where to is another question", "climb", func(): g.leap_out(); return ""),
				choice("Pull hard", "Somebody might fall down", "fight", func():
					if randf() < 0.5: ambush(g, ["thief"]); return "A goblin lands on its bag, gets up and runs!"
					ambush(g, g.pack(4)); return "Several somebodies."),
				leave()]
		"home":
			return [
				choice("Go home", "Your climb ends here, as a victory. It goes into the records", "rest", func(): g.go_home(); return ""),
				leave("Look at the clouds a little longer")]
		"suffering":
			return [
				leave("Step back"),
				choice("Walk in", "Costs all relics, runes, powers, gear and gold. You keep what the five secrets taught you", "skull", func(): g.enter_endless(); return "")]
		"campfire":
			var out := [
				choice("Sleep", "Heals most of your health, wounds too, and cleans off rust. You may be woken", "rest", func():
					p.heal(p.max_hp * 0.7, true)
					g.dread.clean_all()
					if randf() < 0.22: ambush(g, g.pack(4)); return "You wake up because somebody is breathing in your ear."
					return "You dream of the way down."),
				choice("Sharpen your weapon", "+1, for free", "temper", func(): p.gear.weapon.plus += 1; p.refresh(); p.redress(); return "It cuts a hair in two."),
				choice("Stare into the flames", "Your Nerve grows by 0.5", "nerve", func(): g.nerve += 0.5; return "You are not afraid of it any more.")]
			if not g.scars.is_empty(): out.append(choice("Tend to old wounds", "Removes a scar", "health", func(): g.scars.pop_back(); p.refresh(); return "It has stopped hurting."))
			return out
		"wheel":
			var ask: int = int(cost.call(30) * pow(1.6, g.spins))
			return [
				choice("Spin", "%d gold" % ask, "gamble", func():
					pay(g, ask)
					g.spins += 1
					var r := randf()
					if r < 0.2: return "Nothing. It was close, or it wanted you to think so."
					if r < 0.42: p.gold += ask * 2; g.fx.sound("gold"); return "Twice your gold back!"
					if r < 0.6: g.take_relic(D.roll_relic(g.luck())); return "A relic drops out of the middle."
					if r < 0.7: p.flasks += 2; return "Two flasks."
					if r < 0.8: hurt(g, 0.2); return "A fist on a spring. It costs you a fifth of your health."
					if r < 0.88: var it: String = g.a_pact(); g.take_relic(it); return "A small black field. %s. You cannot give it back." % D.RELICS[it].name
					if r < 0.97: relics(g, 0.5, 2); return "Three fine relics to choose from!"
					g.take_relic(D.loose(4).pick_random()); return "THE SMALL FIELD. Bells ring. The wheel seems as surprised as you are.", p.gold >= ask),
				leave("Stop while you are ahead")]
	return [leave()]
