extends RefCounted
## The cavern answers how strong you are (2026-12-24). Health of enemies follows what the team can really deal,
## and how hard they hit a hero follows how tough that one hero is, both against what a normal hero has by that
## round. A normal build never notices; a broken one meets enemies that grew with it. Loaded by path.
##
## Not all of it is taken back (HP_ANSWER, BITE_ANSWER): a good build still feels good, it just can't end the game.

const HP_ANSWER := 0.84          # 1 = enemies grow exactly as much as you are ahead, 0 = not at all
const BITE_ANSWER := 0.6         # the same for how hard they hit
const HP_MOST := 40.0
const BITE_MOST := 5.0

static var round_num := 1        # (main.gd _start_round)
static var hp_now := 1.0         # what this round's enemies got, for the Tab board (joined screens hear it)

## What a normal hero has by round r, times what they started with
static func normal_power(r: float) -> float:
	return 1.0 + 0.26 * r   # (from whole runs played by bots: about 3.5 at round 9, 5 at 14, 8 at 24)
static func normal_tough(r: float) -> float:
	return 1.0 + 0.04 * r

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
	# what comes on top of the weapon, in hits of the weapon
	var delay: float = p.fire_delay
	var more := 0.0
	more += p.aura_dmg * delay / 0.6 * 1.4
	more += 1.5 * 2.0 / p.chain_every if p.chain_every > 0 else 0.0
	more += 2.0 * 2.5 * delay / p.nova_every if p.nova_every > 0.0 else 0.0
	more += p.blossom_dmg * 0.6 if p.blossom else 0.0
	more += p.BLADE_DMG * p.blade_mult * p.blades * 0.35
	more += 0.25 * (1.0 / p.ability_cd_mult - 1.0)
	more += 0.35 if p.trades.has("w_hire") else 0.0
	return maxf(0.2, hit * pace * crit * (shots + more))

## How much hero p can take, times what the hero starts with
static func tough(p) -> float:
	if p.hero.is_empty():
		return 1.0
	var was := 0.85 if p.hero_id == "sellsword" else 1.0
	return maxf(0.2, p.max_hp / float(p.hero["hp"]) * was / p.dmg_taken * (1.0 + 0.04 * p.flat_armor) \
		* (1.0 + 0.04 * p.regen + 0.05 * p.heal_per_kill + 0.8 * p.lifesteal_chance))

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
	team_heat = team(all.map(func(a): return a[1] / normal_power(round_num)))
	for a in all:
		a[0].rating = a[1] / normal_power(round_num)
		a[0].lend = clampf(pow(hp_now / answer(a[1]), LEND), 1.0, LEND_MOST)
	return hp_now

# ---- How hard and how many (2026-12-27) ----
# The same words as on the Tab board (hero_card.gd build_word): BEHIND under 0.8 times normal, BROKEN from 3 times.
# Whoever runs away is hit harder and gets more enemies, faster; whoever is behind gets hit softer. More than one
# broken hero in a team adds to it, so three of them meet far worse than one does. Nothing changes in between.
const BROKEN := 3.0
const EACH_BROKEN := 0.3         # on top for every broken hero after the first
const HEAT_MOST := 2.6
const HIT_MORE := 0.45           # harder hits for each step of heat (a hero who is just BROKEN is at 1)...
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
	return clampf(pow(maxf(1.0, tough(p) / normal_tough(round_num)), BITE_ANSWER), 1.0, BITE_MOST)

# A swarm drags a tank down (2026-12-26). Sturdy heroes swept it up standing still: the small ones' bites hardly
# showed on them. Now a bite takes at least a share of a sturdy hero's full health, more with every small one that
# is close. Someone frail feels nothing new; the sturdier the hero, or the build, the more of it counts.
const MOB_R := 4.5
const MOB_BITE := 0.03           # share of full health for the bite of a lone one...
const MOB_EACH := 0.006          # ...and for each other one within MOB_R
const MOB_MOST := 0.09
const MOB_FRAIL := 105.0         # up to this much health (with armour, for this round) nothing changes...
const MOB_STURDY := 140.0        # ...from this on it counts in full
static func mob_bite(p) -> float:
	var sturdy: float = p.max_hp / p.dmg_taken * (1.0 + 0.04 * p.flat_armor) / normal_tough(round_num)
	var full := clampf((sturdy - MOB_FRAIL) / (MOB_STURDY - MOB_FRAIL), 0.0, 1.0)
	if full <= 0.0:
		return 0.0
	var near := 0
	for e in p.get_tree().get_nodes_in_group("enemies"):
		if e.variant == "swarm" and not e.dead and e.global_position.distance_squared_to(p.global_position) < MOB_R * MOB_R:
			near += 1
	return p.max_hp * full * minf(MOB_BITE + MOB_EACH * maxi(0, near - 1), MOB_MOST) * clampf(0.6 + 0.1 * (round_num - 4), 0.6, 1.0)

# No one-shots: the share of its health one blow can take from an enemy, from these rounds on. Bosses and mini
# bosses have their own (enemy.gd _armour); bugs and the small ones of a swarm are there to be swept away.
const BLOW_FROM := 4.0
const BLOW_FULL := 10.0
const BLOW := 0.42               # up to this share all of it counts, past that a fifth...
const BLOW_ELITE := 0.2
const BLOW_MOST := 1.45          # ...and never more than this many times that share
static func blow(p, e, amount: float) -> float:
	amount *= p.lend
	if round_num < BLOW_FROM or e.rank == 2 or e.is_boss() or e.kind in ["bug", "lantern"] or e.variant == "swarm":
		return amount
	var share: float = (BLOW_ELITE if e.rank == 1 else BLOW) * lerpf(2.5, 1.0, clampf((round_num - BLOW_FROM) / (BLOW_FULL - BLOW_FROM), 0.0, 1.0))
	var room: float = share * e.max_hp
	if amount <= room:
		return amount
	return minf(room + (amount - room) * 0.2, room * BLOW_MOST)
