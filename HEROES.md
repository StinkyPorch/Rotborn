# Heroes

All numbers are first guesses for a playtest. They live in heroes.gd (ROSTER).
Upgrades work for every hero. "+1 shot" upgrades add arrows/knife fans for ranged heroes,
an extra orb for the Spore Witch, and 12% wider swings for melee heroes.

| Hero | Unlock | Weapon (auto) | Range | Health / speed | Passive | Q ability (cooldown) |
|---|---|---|---|---|---|---|
| Delver | Free | Longbow: arrows at the nearest enemy | 30 m | 100 / 8.0 | +5% crit | Volley: ring of 16 piercing arrows (12 s) |
| Huntress | Kill 300 enemies in total | Throwing knives: fans of 3 that pierce one enemy | 18 m | 85 / 9.2 | Faster runner | Shadow dash: 9 m dash, can't be hurt for 0.5 s (5 s) |
| Sellsword | 150 coins | Claymore: 150 degree cleave in front | 4.3 m | 140 / 7.6 | Takes 15% less damage | Whirlwind: 2.5 s spin around you (10 s) |
| Spore Witch | Reach round 10 | 3 spore orbs circle you and hurt what they touch | 3.3 m orbit | 90 / 8.0 | Heals 1 hp per second | Bloom: 6 damage within 7 m, heal 20 (14 s) |
| Bulwark | 300 coins | Quake hammer: ground slam that pushes enemies back | 3.9 m | 170 / 7.0 | Shield blocks one hit every 8 s | Shield wall: can't be hurt for 3 s, moves slower (15 s) |
| Reaper | Defeat a boss | Scythe: full-circle sweep | 3.6 m | 80 / 8.4 | Heals 1 hp per kill | Death mark: 6 s of double damage, 30% faster swings (18 s) |

Coin purse: coins you still carry when a run ends are banked for hero unlocks. Lifetime kills,
best round and bosses beaten are tracked in user://heroes.cfg.

## Model options (Heroes screen, "<" and ">")
Saved per hero, so any hero can wear any of these:
- Ranger (male / female), Militia (male / female), Bodysuit (male / female): Quaternius Universal
  Base Characters with Modular Character Outfits. Realistic adult proportions, about 1.85 m.
- Starweaver: Emily's own look. Long hair, the pointed star hat, and a starry robe (purple fading
  to night blue, twinkling stars, gold trim, open at the front) that is skinned to the legs so it
  swings when she runs. Robe settings are ROBE_* in hero_model.gd, its look is shaders/starweave.gdshader.
- Emily wears her star hat with every option except the KayKit rogue (set by "hat" in heroes.gd).
- Faceless mannequin: the animation library's mannequin in dark slate with glowing joints.
- KayKit rogue: the old cartoony model, kept so you can compare.

Weapons sit in the hand using the hand bones (index and pinky knuckles), not hand-placed. If one
looks off in game, change "grip" (slides it along the handle) or "roll" in hero_model.gd WEAPONS.
