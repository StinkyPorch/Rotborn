extends RefCounted
## The cavern answers how strong you are (2026-12-24). Health of enemies follows what the team can really deal,
## and how hard they hit a hero follows how tough that one hero is, both against what a normal hero has by that
## round. A normal build never notices; a broken one meets enemies that grew with it. Loaded by path.
##
## Not all of it is taken back (HP_ANSWER, BITE_ANSWER): a good build still feels good, it just can't end the game.

const DEPTH := preload("res://depth.gd")
const HP_ANSWER := 0.84          # 1 = enemies grow exactly as much as you are ahead, 0 = not at all

const HP_MOST := 40.0


static var round_num := 1        # (main.gd _start_round)
static var hp_now := 1.0         # what this round's enemies got, for the Tab board (joined screens hear it)

## What a normal hero has by round r, times what they started with
static func normal_power(r: float) -> float:
	return 1.0 + 0.26 * r + 0.12 * maxf(0.0, r - 10.0)   # (from whole runs played by bots: about 3.5 at round 9, 5 at 14, 8 at 24)
static func normal_tough(r: float) -> float:
	return 1.0 + 0.03 * r

## How much damage hero p deals, times what the hero starts with. Everything that adds to it counts
static func power(p) -> float:
	if p.hero.is_empty():
		return 1.0
	var h: Dictionary = p.hero
	var swings: bool = p.weapon in ["cleave", "slam", "spin", "orbs"]
	var hit: float = p.damage / float(h["damage"])
	var pace: float = float(h["delay"]) / p.fire_delay
	var shots: float = 1.0 + (0.12 if swings else p.EXTRA_SHOT) * (p.projectiles - 1) + (0.0 if swings else 0.18 * p.pierce_bonus)
	var crit: float = (1.0 + p.crit_chance * (p.crit_mult - 1.0)) / 1.05
	if p.execute_bonus > 0.0:   # the last 30% of every enemy goes this much faster
		crit /= 0.7 + 0.3 / (1.0 + p.execute_bonus)
	if p.frenzy > 0.0:
		pace *= 1.2
	if p.berserk > 0.0:
		pace *= 1.0 + p.berserk * 0.4
	# what comes on top of the weapon, in hits of the weapon
	var delay: float = p.fire_delay
	var more := 0.0
	more += p.aura_dmg * p.aura_share() * delay / 0.6 * 1.4
	more += p.CHAIN_DMG * 1.7 / p.chain_every if p.chain_every > 0 else 0.0
	more += 2.0 * 2.5 * delay / p.nova_every if p.nova_every > 0.0 else 0.0
	more += p.blossom_dmg * 0.6 if p.blossom else 0.0
	more += p.BLADE_DMG * p.blade_mult * p.blades * 0.35
	more += 0.25 * (1.0 / p.ability_cd_mult - 1.0)
	more += 0.35 if p.trades.has("w_hire") else 0.0
	more += p.wild * delay   # (cavern_cards.gd)
	more += minf(p.thorns * 0.12, 1.5)   # (hits back at whatever bites: a tank's damage)
	return maxf(0.2, hit * pace * crit * (shots + more))

# How much a hero can take (2026-12-29). It used to be measured against what that hero starts with, so a tank's own
# health and armour counted for nothing. Now it is what every hero is measured by: the damage it takes to bring them
# down in a fight of FIGHT seconds (health, damage reduction, armour, and everything that heals or blocks meanwhile).
const FRAIL := 85.0              # what someone thin starts with...
const THIN := 100.0              # ...up to this much health a hero counts as thin, and what they start with is normal for them
const FIGHT := 8.0
const BLOW_THEN := 14.0          # one blow in the first rounds: what a blocked hit is worth...
const SMALL_THEN := 7.0          # ...and a small bite, for armour that takes a bit off each
static func stamina(p) -> float:
	var harder: float = 1.0 + 0.05 * round_num
	var small: float = SMALL_THEN * harder
	var armour: float = small / maxf(small * p.ARMOUR_LEAST, small - p.flat_armor)
	var heals: float = p.regen + minf(p.LEECH_RATE, 0.4 * p.heal_per_kill + 4.0 * p.lifesteal_chance) + (0.012 * p.max_hp if p.second_wind else 0.0)
	var got: float = (p.max_hp + heals * FIGHT) / p.dmg_taken * (0.5 + 0.5 * armour)
	if p.shield_every > 0.0:
		got += BLOW_THEN * harder * FIGHT / p.shield_every
	if p.hero_id == "bulwark":   # (nothing hurts him behind the shield wall)
		got *= 1.0 + 0.1 / p.ability_cd_mult
	return got

## The same, 1 = someone thin who has just started (their own health and what heals them from the start: nobody thin
## pays for what they are born with)
static func tough(p) -> float:
	if p.hero.is_empty():
		return 1.0
	var born: float = p.hero["hp"]
	var from := FRAIL if born > THIN else maxf(FRAIL, born + FIGHT * float({"witch": 1.0, "reaper": 0.4}.get(p.hero_id, 0.0)))
	return maxf(0.2, stamina(p) / from)

## Next to what's normal by now
static func sturdy(p) -> float:
	return tough(p) / normal_tough(round_num)

## How much longer someone this sturdy lasts than someone thin. It climbs quickly, then hardly at all: a tank stands
## about half again as long, however much is piled up (the first rounds leave them more of it)
const LASTS := 0.62
static func lasts(x: float) -> float:
	if x <= 1.0:
		return 1.0
	var early := clampf((round_num - 2) / 3.0, 0.0, 1.0)
	return lerpf(lerpf(1.0, x, 0.7), 1.0 + LASTS * (1.0 - exp(1.0 - x)) + 0.04 * log(x), early)

## Enemy health now: what the whole team deals together. One broken hero moves it for everyone, so whoever is
## behind gets part of the difference back on their own hits (lend): they stay useful next to that friend
const LEND := 0.6
const LEND_MOST := 4.0
static func hp_scale(heroes: Array) -> float:
	var all := []
	var sum := 0.0
	for p in heroes:
		if is_instance_valid(p):
			all.append([p, power(p)])
			sum += all[-1][1]
	if all.is_empty():
		return 1.0
	hp_now = answer(sum / all.size())
	team_heat = team(all.map(func(a): return build(a[0])))
	for a in all:
		a[0].rating = build(a[0])
		a[0].lend = clampf(pow(hp_now / answer(a[1]), LEND), 1.0, LEND_MOST)
	return hp_now

## Bosses and mini bosses (2027-01-01): each hero's own build counts, all of it, so a fight lasts about as long
## whatever you built; and someone who is behind meets a little less of one
const BOSS_LEAST := 0.72
static func boss_scale(heroes: Array) -> float:
	var sum := 0.0
	var n := 0
	for p in heroes:
		if is_instance_valid(p):
			sum += clampf(power(p) / normal_power(round_num), lerpf(1.0, BOSS_LEAST, clampf((round_num - 4) / 6.0, 0.0, 1.0)), HP_MOST * 1.5)
			n += 1
	return sum / n if n > 0 else 1.0

## How strong a whole build is next to a normal one: what it deals, and more for one that can take a lot. (Someone
## thin loses nothing by it.)
static func build(p) -> float:
	return power(p) / normal_power(round_num) * pow(maxf(1.0, sturdy(p)), 0.4)

# ---- How hard and how many (2026-12-27) ----
# The same words as on the Tab board (hero_card.gd build_word): BEHIND under 0.8 times normal, BROKEN from 3 times.
# Whoever runs away is hit harder and gets more enemies, faster; whoever is behind gets hit softer. More than one
# broken hero in a team adds to it, so three of them meet far worse than one does. Nothing changes in between.
const BROKEN := 3.0
const EACH_BROKEN := 0.3         # on top for every broken hero after the first
const HEAT_MOST := 2.6
const HIT_MORE := 0.36           # harder hits for each step of heat (a hero who is just BROKEN is at 1)...
const HIT_LESS := 0.3            # ...softer ones for whoever is behind
const HIT_OWN := 0.55            # how much of it is your own build; the rest is the team's
const HIT_ROOM := 0.45           # what is added never takes a blow past this share of full health
const COUNT_MORE := 0.32         # more enemies in a round...
const PACE_MORE := 0.55          # ...quicker after each other...
const CROWD_MORE := 0.25         # ...and more alive at once
const EASE_FROM := 3.0           # being behind counts from here (nobody has much before)...
const EASE_FULL := 7.0           # ...in full from here
static var team_heat := 0.0      # this moment, -1 (all far behind) .. HEAT_MOST (joined screens hear it with hp_now)

## -1 far behind, 0 normal, 1 broken, 2 four times that
static func heat(r: float) -> float:
	if r < 0.8:
		return -clampf((0.8 - r) / 0.4, 0.0, 1.0) * clampf((round_num - EASE_FROM) / (EASE_FULL - EASE_FROM), 0.0, 1.0)
	if r <= 1.2:
		return 0.0
	if r < BROKEN:
		return log(r / 1.2) / log(BROKEN / 1.2)
	return 1.0 + minf(1.0, log(r / BROKEN) / log(4.0))

static func team(ratings: Array) -> float:
	if ratings.is_empty():
		return 0.0
	var sum := 0.0
	var broken := 0
	for r: float in ratings:
		sum += heat(r)
		broken += int(r >= BROKEN)
	return clampf(sum / ratings.size() + EACH_BROKEN * maxi(0, broken - 1), -1.0, HEAT_MOST)

## How much harder (or softer) hero p is hit for how the builds are doing
static func hit(p) -> float:
	var own := heat(p.rating)
	if own < 0.0:   # (behind: a strong friend doesn't make it worse)
		return 1.0 + HIT_LESS * own
	return 1.0 + HIT_MORE * maxf(0.0, own * HIT_OWN + maxf(0.0, team_heat) * (1.0 - HIT_OWN) * minf(1.0, 0.35 + own))

## A blow of this size on hero p, with that in it
static func struck(p, amount: float) -> float:
	amount *= DEPTH.hit()
	var k := hit(p)
	if k <= 1.0:
		return amount * k
	return maxf(amount, minf(amount * k, p.max_hp * HIT_ROOM / maxf(0.05, p.dmg_taken)))

static func count_scale() -> float:
	return 1.0 + (COUNT_MORE * team_heat if team_heat > 0.0 else 0.2 * team_heat)
static func pace_scale() -> float:
	return 1.0 / (1.0 + PACE_MORE * team_heat) if team_heat > 0.0 else 1.0 - 0.3 * team_heat
static func crowd_scale() -> float:
	return 1.0 + CROWD_MORE * team_heat if team_heat > 0.0 else 1.0 + 0.15 * team_heat

static func answer(strong: float) -> float:
	return clampf(pow(maxf(1.0, strong / normal_power(round_num)), HP_ANSWER), 1.0, HP_MOST)

## How much harder hero p is hit. Only their own toughness: a tank doesn't get their friends killed
static func bite(p) -> float:
	var x := sturdy(p)
	return maxf(1.0, x / lasts(x))

# Standing still in a crowd (2026-12-29). Small bites were nothing: armour halved them, each kept all the others off
# for a quarter second, and leech healed the rest. Whoever stays in one spot (player.gd rooted, 0..1) is bitten for a
# share of their full health now, by each of them, more the more there are. On the move nothing changes.
const MOB_R := 3.4
const MOB_R_AIR := 7.0           # (moths circle wider between their dives)
const MOB_BITE := 0.01          # one alone...
const MOB_FULL := 0.0125         # ...MOB_MANY of them or more
const MOB_MANY := 9.0
static func mob_bite(p) -> float:
	if p.rooted <= 0.0:
		return 0.0
	var near := 0
	for e in p.get_tree().get_nodes_in_group("enemies"):
		if not e.dead and e.global_position.distance_squared_to(p.global_position) < (MOB_R_AIR * MOB_R_AIR if e.flyer() else MOB_R * MOB_R):
			near += 1
	return p.max_hp * p.rooted * lerpf(MOB_BITE, MOB_FULL, clampf((near - 1) / (MOB_MANY - 1.0), 0.0, 1.0)) \
		* (clampf(0.3 + 0.15 * round_num, 0.45, 1.0) + 0.012 * maxi(0, round_num - 5)) / lasts(sturdy(p))

# No endless rounds (2027-01-01: seven minutes each past round 13, with a build that looked better on paper than it
# hit). What counts is how long it really takes: past LONG seconds every blow of a hero lands harder and harder, and
# after a round like that the next ones start out easier to cut through, until they go quickly again.
const LONG := 75.0               # an ordinary round...
const LONG_BOSS := 110.0         # ...one with a boss or mini boss
const RUSH_EVERY := 45.0         # so many seconds more: once more as hard
const RUSH_MOST := 7.0
const SLACK_LEAST := 0.25
static var rush := 1.0
static var slack := 1.0          # 1 = rounds go as they should
static func clock(secs: float, big: bool) -> void:   # (main.gd, while a round runs)
	rush = clampf(1.0 + maxf(0.0, secs - (LONG_BOSS if big else LONG)) / RUSH_EVERY, 1.0, RUSH_MOST)
static func cleared(secs: float, big: bool) -> void:
	var want := (LONG_BOSS if big else LONG) * 1.1
	slack = clampf(slack * pow(want / secs, 0.8) if secs > want else slack * (1.12 if secs < want * 0.7 else 1.0), SLACK_LEAST, 1.0)
	rush = 1.0
static func fresh() -> void:   # a new run
	rush = 1.0
	slack = 1.0

const HOUND_HANG := 0.6          # a hound's bite, on top, on someone who stays put

## ...and a boss or mini boss catches them square on
const SQUARE := 0.7
static func square(p) -> float:
	return 1.0 + SQUARE * p.rooted
const ONE_BLOW := 0.5            # no blow takes more than this share of full health

# No one-shots: the share of its health one blow can take from an enemy, from these rounds on. Bosses and mini
# bosses have their own (enemy.gd _armour); bugs and the small ones of a swarm are there to be swept away.
const BLOW_FROM := 4.0
const BLOW_FULL := 10.0
const BLOW := 0.42               # up to this share all of it counts, past that a fifth...
const BLOW_ELITE := 0.2
const BLOW_MOST := 1.45          # ...and never more than this many times that share
# Whoever never moves has no room to swing or aim (2026-12-30: a tank stood still and swept a whole swarm away before
# it could bite). Small ones only, the sturdier the more; on the move nothing changes.
const NO_ROOM := 0.38
const NO_ROOM_TANK := 0.24
static func blow(p, e, amount: float) -> float:
	amount *= p.lend * rush / slack
	if p.rooted > 0.0 and e.rank == 0 and not e.is_boss():
		amount *= 1.0 - p.rooted * (NO_ROOM + NO_ROOM_TANK * clampf(sturdy(p) - 1.0, 0.0, 1.5))
	if round_num < BLOW_FROM or e.rank == 2 or e.is_boss() or e.kind in ["bug", "lantern"] or e.variant == "swarm":
		return amount
	var share: float = (BLOW_ELITE if e.rank == 1 else BLOW) * lerpf(2.5, 1.0, clampf((round_num - BLOW_FROM) / (BLOW_FULL - BLOW_FROM), 0.0, 1.0))
	var room: float = share * e.max_hp
	if amount <= room:
		return amount
	return minf(room + (amount - room) * 0.2, room * BLOW_MOST)
