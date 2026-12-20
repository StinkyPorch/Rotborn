# Rotborn

Formerly "Dungeon Panic 3D". Old saves are copied over on first start (save_migrate.gd).

Godot 4 project (made with 4.8). Open it in the Godot editor and press F5.

This is the dungeon reskin of North Pole Panic 3D. Gameplay is unchanged: same rounds,
stats, upgrades, map layout rules and collision sizes. Only the look and the names changed.

## Look prototypes
Three looks are built in. Press T in game to switch (it restarts the run).
To pick the one the game starts in, change DEFAULT at the top of dungeon_theme.gd (0, 1 or 2).

0. Torchlit Crypt: grey flagstones, braziers, ghost-green altar. Knight vs skeletons,
   bone hounds, boss "The Bone Tyrant". Shots are golden bolts.
1. Fungal Caverns: cave rock with glowing moss, giant mushrooms, crystals. Delver with a
   headlamp vs shroomkin, cave crawlers, boss "The Spore Matriarch". Shots are crystal shards.
2. Molten Forge: obsidian slabs with lava cracks, embers, lava falls. Battlemage vs imps,
   cinder hounds, boss "The Ashen Warlord". Shots are fireballs.

Every color, name and enemy word lives in dungeon_theme.gd, so a look can be tuned there.

Controls: WASD move, arrow keys or mouse move the camera, Space jump (double jump),
Shift/Ctrl/C slide, M toggles music, F toggles heavy effects, T switches dungeon look,
E uses the altar or the sealed room's door, Esc frees the mouse, click recaptures it. Shots fire automatically.

## Spending coins
Coins drop from every kill (1 to 2 each, 10 from a boss, 10 from a treasure chest).
Press E to use them:

- Sealed room. The old building to the west is now a room with a rune-sealed door
  (Sealed Sanctum / Buried Temple / Smelter Vault). Unseal it once per run for 40 coins.
  Inside, a ward heals you 2 health per second. Enemies follow you in through the door.
  While you're inside, the walls drop to waist height so the camera can see you.
- Gate. Stand by the room's door and press E to drop the gate for 5 coins. Enemies can't get in;
  they claw at the bars until it breaks (100 health, +15 per round; enemies do a quarter of
  their normal damage to it). Your shots fly through the
  bars. E again raises it for free. Boss shots still go through walls, and the boss is too big
  for the door but can still reach you if you stand next to it.
- Altar shop at the centerpiece: healing draught (10 coins, heal 40), rush vial (8 coins),
  blessing (25 coins, +15 each time, pick 1 of 3 upgrades).
- Upgrade rerolls still cost 3.

All prices are guesses and live at the top of sanctum.gd (room, gate, ward) and main.gd (shop).

Rounds: every 5th round is a hound round (fast, fragile, drops a treasure chest: full heal + free upgrade).
Every 10th round is a boss (drops a relic: pick 1 of 3 mega upgrades).
Round numbers and boss health are tuned by the constants at the top of main.gd.

Files:
- dungeon_theme.gd  the three looks: colors, names, words used in the UI
- main.gd           arena, HUD, round system, upgrade menus and upgrade lists
- player.gd         movement, camera, auto-fire, stats, player model per look
- enemy.gd          grunt, hound and boss behavior, drops and models per look
- projectile.gd     player shots and boss shots
- pickup.gd         xp, coins, potion, rush vial, treasure chest, relic
- sanctum.gd        the coin-locked room: walls, seal, gate, ward, and enemy paths through its door
- scenery.gd        the map: lighting, fog, floor, walls, centerpiece, pillars, cover
- fx.gd             particle bursts, damage numbers, hit-stop
- shaders/          floor.gdshader (procedural floor for each look), vignette.gdshader
- gfx.gd            helpers that build shapes in code
- sfx.gd            sound player (autoload): Sfx.play("name")

Sound: sounds/ is not in this copy. The game runs silently without it (each missing sound
logs a warning). Sound names in code are unchanged (for example the chest still plays
"gift"), so the old sounds/ folder drops straight in. The old sounds are probably festive,
so they will want redoing via tools/make_sounds.py.

Graphics: needs the Forward+ renderer (the default) for glow, ambient occlusion and volumetric fog.
If it runs slowly, press F in game, or turn off FANCY_FX / FLOOR_SHADER at the top of scenery.gd.

## Merged build (2026-12-14)
This copy combines the three feature copies: title/pause/settings menus (menus.gd, settings.gd),
high scores (scores.gd) and the coin uses (sanctum.gd, altar shop). The title screen shows the best run.

## Performance changes (gameplay untouched)
- Static scenery is merged at load into a few meshes per 25 m square (Gfx.bake): about 500-580 separate
  mesh draws become 120-160, and each shadow cascade saves the same again. The sanctum is not merged
  because its walls and roof move.
- Each enemy's 12-22 parts are merged into one cached mesh with 3-5 surfaces per look and kind.
- Shots, xp orbs, coins and hit sparks share meshes instead of building new ones each time.
  Hit-spark particle nodes are reused. Shots, xp orbs, coins and sparks no longer cast shadows.
- Shots fetch the enemy list once per physics frame instead of once per shot, and compare squared distances.
- New settings: Shadows (High = original, Medium = 2 cascades, Off) and Anti-aliasing
  (MSAA 4x + FXAA = original, MSAA 2x, FXAA only, Off). Defaults match the old look.
- F still toggles glow, SSAO and volumetric fog.

## Priority-list additions (2026-12-14)
- Default look is now Fungal Caverns (dungeon_theme.gd DEFAULT = 1). T still cycles looks.
- Coin markers (coin_marker.gd): a glowing floor ring and floating price tag at the altar shop and the
  sanctum door. Gold and pulsing = you can afford it, grey with "need N more" = not yet. The door tag
  switches from "Unseal" to "Drop the gate" once you're inside.
- Player model in Fungal Caverns: KayKit Adventurers "Rogue_Hooded" (CC0, models/kaykit/) holding the
  1-handed crossbow, with Idle / Running / Jump / Dodge (slide) / Shoot / Death animations. Other looks keep
  the block figures. If the model file is missing the block figure is used.
- Sounds and music: tools/make_sounds.py synthesizes all 22 sounds/*.wav (cave-flavored) plus a 48 s
  looping cave ambience. Needs Python 3 + numpy. Re-run it after editing.
- Game feel: enemies flash white when hit, and topple and sink when they die instead of vanishing.
- Upgrades kept between runs (meta.gd): each run pays Spores (3 per round reached + 1 per 10 kills).
  Spend them on the title screen > Upgrades: Vitality, Power, Swiftness, Greed, Magnet, Haste.
- New enemies: Spitter (from round 3, stops 13 m away and spits spores) and Bloater (from round 6,
  slow and tough, bursts for 18 damage within 3.2 m when it reaches you or dies).
- Second boss every 20th round (The Crystal Warden in Caverns): rings of 10 shots every 4 s and
  summons 2 spitters every 9 s. Rounds 10, 30, 50 keep the first boss.
- All new numbers are constants at the top of main.gd, enemy.gd and meta.gd. See PLAYTEST.md.

## Overhaul (2026-12-15)
Done in five phases; a copy of the build after each phase is in dungeon-reskin/overhaul/.

1. Fixes. Price tags (altar, sealed room) now draw on top of models, so the mushroom cap can't hide
   them. The floor "puddles" were squashed spheres that stuck up through pillars and swallowed
   your feet; they are now Decals that paint only the floor. The shiny blue circles came from those
   spheres' bent normals, the mirror-smooth pool and a glowing disc that touched the edge of the big
   mushroom's cap; all three are fixed.
2. HUD (hud.gd). Built into the screen edges: corner brackets, hero plate bottom left (level
   badge, segmented health bar with a damage trail, buff chips), experience bar along the bottom
   edge, round and time top left, coins and kills top right, boss bar top centre, ability slot (Q)
   bottom right. Upgrade, chest, relic and altar menus are now cards: coloured header, icon, keys 1-3.
3. Map (cavern_flora.gd). Eight kinds of cavern "tree" mixed at random: stalagmites, giant umbrella
   mushrooms, mushroom clusters, dead trees with shelf fungus, twisted trees with glowing fronds,
   crystal spires, tube fungus, fungus-wrapped columns. Six glow colours (theme "palette"), two-tone
   moss on the floor, real boulder models for cover. Fog is unchanged. Models: Quaternius Stylized
   Nature MegaKit (CC0, models/nature/). Plain colours now share one vertex-colour material when
   merged (shaders/vcolor.gdshader), which keeps draw calls near the old count.
4. Heroes (heroes.gd, hero_model.gd). Six heroes, each with a weapon, passive and Q ability.
   Title > Heroes picks one, unlocks it, and has a model picker with a turning 3D preview.
   Unlocks use the Coin purse (coins you still hold when a run ends) or a task. See HEROES.md.
5b. Day and night (main.gd _update_day, scenery.gd set_daylight): light through the ceiling cracks by day;
   at night the fog thickens, glow rises, enemies come 25% faster, bugs double, enemies drop +1 coin.
5. Enemies (enemy_skins.gd). One standard model per enemy type (first entry in OPTIONS); no in-game picker.
   The grunt (fungal miner) and boss (fungal giant) are Meshy models, cut down to about 15k and 42k triangles
   and given a skeleton in code (meshy_rig.gd) with a procedural walk, attack and fall. If a model file is
   missing, or the game runs headless, they fall back to the Sporebound grunt and Mushroom King.
   Real models play their own run, attack and death clips; the classic shapes got a procedural run
   cycle per type (waddle, gallop, hop, wobble, stomp). New flying bug (spore moth): cruises
   overhead, then dives at you. Bugs mix into rounds from round 2; every 7th round is a swarm round.

Credits (all CC0, credit optional): KayKit by Kay Lousberg; Quaternius (quaternius.com) for the
Universal Base Characters, Modular Character Outfits, Universal Animation Library, Modular Weapons,
Ultimate Monsters, Animated Animals and Stylized Nature MegaKit. License notes are in each models/ folder.

- Fungal miner and fungal giant models made with Meshy (meshy.ai), CC BY 4.0. See models/meshy/LICENSE.txt.

## Polish pass (2026-12-16)
- Visibility: enemies get an orange outline (bosses red), the hero a cyan one (shaders/outline.gdshader, used as material_overlay). Toggle in Settings ("Outlines on enemies and hero"). Headlamp is twice as bright and wider, plus a soft light around the hero.
- No hitting through walls: shots stop on anything solid (projectile.gd raycast, layer 1). Auto-aim and melee ignore enemies you can't see (player._can_see). Shots still pass between the sanctum gate bars. Spitters only stop to shoot when they can see you.
- Collision added to the cavern wall bulges, the big boulders at the walls and the crystal clusters there.
- Enemy pathing: when blocked they slide along the obstacle, and if they barely moved for 0.6 s they switch sides and detour, backing off first when really wedged (enemy._check_stuck).
- Icy pool (caverns and crypt; the forge pool is still lava): shaders/ice.gdshader. On it you get about 1/11 of the normal grip and slides last twice as long (player.ICE_ACCEL, Scenery.ice).
- Title screen: slow orbiting camera around your hero, menu on the left over a dark gradient, letterbox bars, drifting spores, breathing logo glow, fade-in.
- Music: 5 CC0 tracks from OpenGameArt in music/ (credits in music/CREDITS.txt). Title track, a 3-track playlist during runs, a boss track. Crossfades between them (sfx.gd set_mood).
- (Replaced 2026-12-17 by the upper ring, see below.) Upper level (ledge.gd): a raised shelf in the north-east, 3.6 m high (too high to double jump), with a ramp. Pay 40 coins with E at the foot of the ramp, or it opens free at 150 kills. Standing on top gives +20% damage. Enemies go round to the ramp to reach you; flyers just fly up.
- Boss rounds (Cam's call, 2026-12-16): the sanctum shuts while the boss lives. It raises the gate, puts you outside the door, stops the healing ward and blocks the door, then reopens free when the boss dies (Sanctum.lock_for_boss). Unseal price stays 40.

## Roadmap batch (2026-12-17)
- Bigger crowds (merged from prototypes/crowd): enemies no longer collide with each other in the physics engine; a shared grid pushes them apart instead (enemy._separation). Alive cap 30 -> 80 (main.CROWD_CAP), growing 2 per round. 300 enemies went from about 46 ms to 13 ms a frame in the prototype test.
- Screen scaling: stretch mode canvas_items / expand is now set in project.godot too (it was only set at runtime before). The UI is laid out for 1280x720 and scales up with the window (2x at 1440p, 3x at 4K). Settings > Interface size (80% to 150%) on top of that.
- Controller: left stick or d-pad move, right stick camera, A jump, B or RB slide, X interact, Y or RT ability, Start pause, B back in menus, Back or Start restart after death. Menus and upgrade cards work with d-pad/stick and A. Controls screen lists both layouts.

## Ring, hills and Emily (2026-12-17)
- Upper ring (ledge.gd, rewritten): a 6.5 m high walkway all the way round the map, 14 m deep, so it's close to the ground floor in area. Four ramps, one per side. Pay 40 coins at any ramp foot (E / X), or it opens free at 150 kills. Until then a glowing veil blocks the ramp tops and an invisible rail stops jumps off the edge. Up there you get +20% damage and can look down on the floor, or jump off.
- Fall damage (player.gd): drops over 4 m hurt, 5 hp per metre past that. Jumping off the ring costs about 12 hp.
- Wall exploit: the outer walls are now solid 80 m blocks with nothing to climb in front of them. The boulders and crystals that used to sit against the wall are up on the ring, against the outer wall. Player position is also hard-clamped inside the map, with a reset if you ever fall under it.
- New wall look: the ground floor is ringed by a broken rock cliff (random columns of different widths and depths) with moss, shelf fungus and crystals growing out of it.
- Hills: 6 low mounds with a mushroom, crystal spire or rocks on top. Enemies walk over them.
- Floor clutter: the little colored boxes are gone.
- Heights: mushrooms and pillars now come in short (2-4 m), normal (4.5-8 m) and giant (11-18 m). Rocks vary from pebbles to 9 m boulders.
- Shading: lower ambient light, less saturation (0.92, was 1.25), more contrast and stronger ambient occlusion. Glowing models glow less.
- Prompts: "Press E to ..." now shows as a bar on screen under the crosshair (X on a controller) instead of floating 3D text. The rings on the floor stay.
- Delver bow flipped 180 degrees.
- New hero: Emily, the Starweaver (free). Basic attack: homing star bolts that curve in from the wand; every 4th one bursts into 3 little stars. Q / Y: Starfall, 7 shooting stars rain on the biggest crowd within 16 m (11 s cooldown). Moon ward: every 9 s a ring of moonlight slows everything within 6 m for 2.5 s and shoves non-bosses back (no damage). Slide becomes Blink: a 7 m teleport that stops short of walls with a moment of invulnerability. 90 hp, quick on her feet, low damage per bolt. Look: purple tinted, long hair, a bent witch hat with a gold band and a star on top, a star-tipped wand, a little star that circles her, and sparkles when she runs.
