# Heroes

The numbers live in heroes.gd (ROSTER) and change with balance passes; this table was checked
against the game on 2026-12-22. Damage is shown x10 in game (a 0.9 hit pops up as "9").
Every hero is free to play for now (`ALL_FREE` in heroes.gd). Set it to false and the unlock
column counts again.

| Hero | Unlock (off) | Weapon (auto) | Hit / every | Range | Health / speed | Passive | Q ability (cooldown) |
|---|---|---|---|---|---|---|---|
| Delver | Free | Longbow: arrows at the nearest enemy | 9 / 0.62 s | 18 m | 100 / 8.0 | +5% crit (10% in all) | Volley: ring of 16 arrows at 1.5x damage that pierce 2 (12 s) |
| Huntress | Kill 300 enemies in total | Throwing knives: fans of 3 that pierce one enemy | 4.5 each / 0.6 s | 12 m | 85 / 9.2 | Faster runner | Shadow dash: about 6 m, can't be hurt for 0.5 s (6 s) |
| Sellsword | 150 coins | Claymore: 150 degree cleave in front | 22 / 1.0 s | 3.6 m | 140 / 7.6 | Takes 15% less damage | Whirlwind: 2.5 s spin, 60% damage 4 times a second within 4.5 m (10 s) |
| Spore Witch | Reach round 10 | 3 spore orbs circle you and hurt what they touch | 7.5 / 0.5 s per enemy | 2.8 m orbit | 95 / 8.0 | Heals 1 hp per second | Bloom: 60 damage within 7 m, heal 20, orbs swing wider for 3 s (14 s) |
| Bulwark | 300 coins | Quake hammer: ground slam that pushes enemies back | 15 / 1.4 s | 3.3 m | 170 / 7.0 | Shield blocks one hit every 8 s | Shield wall: can't be hurt for 3 s, moves at 60% speed (18 s) |
| Starcap | Free | Star bolts: homing, every 4th bursts into 3 little stars | 8 / 0.62 s | 14 m | 90 / 8.4 | Moon ward: every 9 s slows and pushes back everything within 6 m | Starfall: 7 stars on the biggest crowd within 16 m, 30 damage each in 2.6 m (11 s) |
| Reaper | Defeat a boss | Scythe: full-circle sweep | 16 / 1.1 s | 3.0 m | 80 / 8.4 | Heals 1 hp per kill | Death mark: 6 s of double damage, 30% faster swings (18 s) |

## Movement moves (2026-12-22)
Shift (controller B) and Ctrl or C (RB): abilities you wait for, each with a slot and countdown
beside Q. No stamina. They work in mid air and break a fall; pressed just before a hard landing
they roll (free). Damage is in normal hits. Swift boots makes them come back at most 35% faster in
all. hero_moves.gd runs them.

| Hero | Shift | Ctrl |
|---|---|---|
| Delver | Combat roll: 6.5 m, untouchable 0.4 s (5 s) | Grapple hook: flies to what you look at, up to 26 m, and onto tops up to 7 m above you, untouchable 0.6 s (10 s) |
| Huntress | Quickstep: a 7 m blur, untouchable 0.25 s (5 s) | Wall kick: long leap with a ring of 10 knives, higher and farther off a wall (9 s) |
| Sellsword | Charge: 12 m, rams enemies aside for 1 hit (7 s) | Battle leap: slam for 2 hits within 4.5 m (11 s) |
| Spore Witch | Mist step: 11 m, untouchable 0.8 s (7 s) | Spore glide: 3.5 s, spores hit for 0.5 every 0.6 s and slow within 4 m below (12 s) |
| Bulwark | Shield rush: 11 m, carries enemies along for 0.7 hits, 65% less damage taken (8 s) | Braced hop: landing hits 1.2 within 5.5 m, shoves and slows (12 s) |
| Starcap | Star blink: 10 m teleport, untouchable 0.4 s, slows who was near (6 s) | Star float: hovers 3.5 s, 30% less time between bolts (12 s) |
| Reaper | Shadow step: behind the nearest enemy in sight within 15 m, 1.5 hits there, untouchable 0.6 s (7 s) | Scythe vault: flip, 1.5 hits within 4 m at take-off (9 s) |

Bloom and Starfall do a fixed amount of damage: damage upgrades don't raise them (crits and
"damage to bosses / weakened enemies" do). The other damage abilities (Volley, Whirlwind, Death mark) grow with them.

## Upgrades by weapon
Nearly every upgrade works for every hero. What differs (main.gd `_shots_desc`, `_shoots`):
- "+1 shot" cards add an arrow (Delver), a star bolt (Emily), a fan of 3 knives (Huntress), an orb
  (Spore Witch), or 12% wider swings (Sellsword, Bulwark, Reaper).
- "Shots pass through more enemies" (Barbed tips, Hydra fangs) is only offered to heroes who shoot.
- Attack speed makes the Spore Witch's orbs circle faster and hit the same enemy again sooner.
  Chain spark counts one attack per orb hit time, like a swing.

Coin purse: coins you still carry when a run ends are banked for hero unlocks. Lifetime kills,
best round and bosses beaten are tracked in user://heroes.cfg.

## Models
Each hero has one look of their own (2026-12-22, made in Blender; hero_model.gd LOOKS, files in
models/heroes/rot). The old model picker is gone; its options (Quaternius outfits, mannequin, the
KayKit rogue) are still in LOOKS. Emily's robe settings are ROBE_* in hero_model.gd, its look is
shaders/starweave.gdshader.

Weapons sit in the hand using the hand bones (index and pinky knuckles), not hand-placed. If one
looks off in game, change "grip" (slides it along the handle) or "roll" in hero_model.gd WEAPONS.
