# Playtest checklist

Play 3 or 4 full runs in Fungal Caverns and note the round you die on each time.

## Feel and looks
- Does the rogue model face the way you run, and do run, jump, slide and shoot animations look right?
  (These were checked by script only, nobody has watched them yet.)
- Is the player the right size next to enemies and pillars? Change MODEL_HEIGHT in player.gd if not.
- Are the coin rings and price tags easy to spot, and are they too bright or too big?
- Do the generated sounds fit? Any that are too loud, harsh or annoying when repeated (shoot, hit, xp)?
- Does the music loop without an obvious seam?

## Coins (main.gd and sanctum.gd)
- Round you could first afford to unseal the room (UNSEAL_COST 40). Too early or too late?
- Did you ever buy the gate (GATE_COST 5)? Did it hold long enough to matter?
- Which altar item did you buy most? Is the blessing (25, then +15 each time) worth it?

## Difficulty (main.gd and enemy.gd)
- Spitters from round 3: are their shots easy to see and dodge? (SPIT_EVERY, SPIT_DAMAGE)
- Bloaters from round 6: is the 18 damage burst fair? Can you tell when one is close?
- Boss on round 10, and the second boss on round 20 if you get there: too easy or too hard?

## Upgrades between runs (meta.gd)
- Spores after each run, and how many runs until the first upgrade.
- Did the upgrades make later runs feel noticeably better without trivializing them?

## Performance
- FPS with "Show FPS" on in Settings, in a busy round. Write down your PC's graphics card.
- If it dips: try Shadows Medium, then Anti-aliasing MSAA 2x, then F (heavy effects off).

## Overhaul (2026-12-15) - nobody has watched these yet
- Heroes screen: do the 8 model options load and turn in the preview? Which look do you like?
- Does each weapon sit right in the hand? (grip/roll in hero_model.gd if not)
- Melee heroes (Sellsword, Bulwark, Reaper): fun or too risky? Ranges are in heroes.gd.
- Q abilities: cooldowns too long or short?
- Enemies: do they face the way they run? (If a model runs backwards, tell me which.)
- Spore moths: can you see them coming, and is the dive fair? (BUG_* in enemy.gd and main.gd)
- FPS in a busy round. The Sporebound grunts are the heaviest model; tell me if it drops.
- New HUD and upgrade cards: readable at your resolution?
- Map: are the new colours too much or too little? Palette is in dungeon_theme.gd ("palette").

## Meshy grunt and boss (2026-12-16)
- Do the miner and giant walk forward, or backwards? (Facing is assumed, not seen.)
- Do arms and legs bend cleanly, or do they tear at the shoulders and hips? Joint spots are SPECS in meshy_rig.gd.
- FPS with 30 miners on screen.

## Day and night (2026-12-16)
- Cycle: 150 s day, 75 s night, 12 s fades (DAY_LEN etc. in main.gd). Is night too dark, or not dark enough?
- Night rules: enemies spawn 25% faster, twice the bugs, +1 coin per enemy. Worth the risk?
- Light amounts per phase are in scenery.gd set_daylight().

## Difficulty pass (2026-12-16)
- Base range and damage lowered for every hero (heroes.gd). Whetstone is now +20% damage, not +1.
- Enemies: +4% health, +3% damage, +1.5% speed per round (speed capped at +35%). Constants at the top of main.gd.
- The map stays the same for the whole run (2026-12-22).
- Levels 5, 10, 15...: milestone picks. Any that feel broken (Glass cannon + Death blossom)?

## Polish pass (2026-12-16) - nobody has played these yet
- Outlines: too thick or thin? Width is in enemy.gd outline_mat (0.045 enemies, 0.09 bosses, 0.06 hero).
- Do shots stopping at pillars feel fair, or does it feel like the weapon misfires?
- Ice: is 7.0 grip (player.ICE_ACCEL) fun or annoying? Lower = slipperier.
- Ledge: 40 coins and 150 kills are guesses. Is +20% damage up top worth it? Does the ramp become too easy a choke point?
- Music: I picked the tracks by name, length and a rough tempo check, without hearing them. Swap any file in music/ if one doesn't fit.
- Title camera: does it clip through anything near spawn?

## Ring, hills and Emily (2026-12-17) - nobody has seen these yet
- Emily: is she fun? Too strong or weak next to the Delver? Numbers in heroes.gd ("emily") and player.gd (STAR_DMG, WARD_EVERY, BLINK_DIST).
- Emily's hat: it's attached to the head bone with a computed angle. Check it sits on her head and isn't tilted or floating.
- Delver's bow: flipped by guesswork from the code. Check it points forward when shooting.
- Ring: is 40 coins / 150 kills still right now that it's a whole floor? Does fall damage (about 12 hp off the ring) feel fair?
- Ring: can you see the floor well enough from up there, or does the cliff edge block the view?
- Hills: any spot where you or enemies get stuck on the edge?
- Shading: better, or now too dark? Ambient and saturation are in dungeon_theme.gd (caverns).
- Prompts: is the bar under the crosshair in the way?

## Emily's robe (2026-12-16) - nobody has seen this in play yet
- Starweaver is back in the "<" / ">" model list (it was missing, so the hat was lost for good once you switched away).
- New starry robe. Check it while running, jumping, sliding and dying: a bit of leg showing through the front slit is expected; anything else poking through is not. Fit is ROBE_GAP / ROBE_FLARE / ROBE_LEG in hero_model.gd.

## Cobbles, ruins and spore pouches (2026-12-18) - nobody has played these yet
- Floor: wet river cobbles with moss in the gaps (floor.gdshader style 3; size is "tile" in dungeon_theme.gd caverns). Too busy at a distance? Puddles shine under lights on purpose.
- Walls, cliffs and boulders: banded sediment rock (shaders/sediment.gdshader). Band thickness is band_h; colors are in band_color().
- Look is a bit lighter and warmer (ambient and key light in dungeon_theme.gd caverns). Still dark enough?
- Altar: stepped dais with broken pillars and a lantern (scenery.gd _ruin_altar). You can walk up it; the shop works from the top. Does the fallen column get in the way in a fight?
- The Crystal Grotto is now the Buried Temple (sanctum.gd _build_temple): stone arch door, earth banked up the back and sides. Walls still squash down when you're inside.
- Spore pouches (spore_pouch.gd): 4% drop from any enemy, bosses always drop one. Press E next to one. Odds are in TABLE: coins 36%, heal 22%, three 30 s buffs 11-12% each, free upgrade 8%. They rot after 45 s. Too rare? Too strong (double damage stacks with everything)?

## Crystals, caves, bridge trees, weather and air dash (2026-12-18, later) - nobody has played these yet
- Crystals: new 7-8 sided shape with a faceted point, thicker, with a faint inner shimmer. Crystal spires grow from a low rock collar and a bed of shards instead of sitting on a boulder.
- Undergrowth: small mushrooms, ferns, plants and pebbles in patches over the ground floor (scenery.gd _build_undergrowth). Thinner on Low and Medium quality. Too busy? Too sparse?
- Caves: the free-standing caves are gone. Three grottos are cut into the cliffs under the ring each map (crystal, spring, fungus), and one mountain has a tunnel through its foot.
- Bridge trees: two giant trees with a platform at ring height and branch bridges to the ring on both sides of their corner. They open with the ring. Fun shortcut, or too safe a spot to stand?
- Weather: clouds under the ceiling, an aurora every night, plus one weather per day/night (mist, dripping rain, spore drift, glowfall). Shown next to the DAY/NIGHT timer. Odds are at the top of weather.gd.
- Air dash: Shift / Ctrl / C in mid air, once per jump, about 6 m. AIR_DASH_SPEED / AIR_DASH_TIME in player.gd.
- Map build time went from ~13 s to ~3 s (Gfx.bake no longer reads meshes back from the GPU for every merged part).

## Polish batch 1 (2026-12-19) - checked in recorded frames, not played by hand
- Hero silhouette behind mushrooms and trees: easy to spot without being distracting? (strength / margin in shaders/xray.gdshader)
- Does any faint cyan wash show on the hero's own body in close camera shots? If so, raise margin.
- Round banner in the upper third: too big, or in the way of enemies coming at you?
- Hit numbers are now x10 (8, 15, 32...). Feels better, or would you rather keep the small numbers?
- Outlines: a clean rim only, no lines across the body? Check the hero while shooting and sliding, and the boss.
- Where the hero and an enemy overlap, do both outlines still show?
- Refresh rate: does "Match monitor" show your monitor's real Hz? Mouse sensitivity: is 0.1x-3x a wide enough range?
- Ring rubble at the ramp tops: does it read as "blocked"? Does the crumble look right when you pay?
- Inner ring wall: in the way when you want to jump down, or fine? Enemies pass through it when they drop off: noticeable?
- Solo after the co-op groundwork: does everything still feel the same (enemies, pickups, sealed room, boss slow-mo)?
- With `-- --bots=1`: does the bot keep up and stay out of the way? Is 1.6x enemies / 1.3x health about right for two?
- With a bot, level up mid-fight: is 4 seconds of safety enough to read the cards? Does standing still while choosing feel fair?

## Online co-op (2026-12-19) - tested with two copies on one PC, not over a real network yet
- Host from the title screen, join from a second PC on the same network with the address the host's Play together screen shows. Does it connect? (Windows may ask to allow Godot through the firewall.)
- Moving your own hero when joined: as smooth as solo? Do the host's hero and enemies glide, or jitter?
- Joined: do your attacks show up promptly, and do hit numbers appear where you hit?
- Joined: level-up cards while the fight goes on; pick, reroll, altar purchases, the sanctum door, spore pouches, the ring gate. Do they all work?
- Does the Huntress dash feel right when joined?
- Join mid-run, leave mid-run, host quits: does everyone end up somewhere sensible?
- Game over: does each player get their own end screen, and does the host's Play again bring everyone into the next run?
- Over the internet (port 7000 UDP forwarded): playable?

## Model hitboxes and Emily's slide (2026-12-19) - checked headless, not played by hand
- Jump and dash onto mountains, hill mushrooms, crystal outcrops and boulders: you should stand on top of them now, never inside. Any spot left where you sink in?
- Do enemies still find their way round mountains and boulders, or do they snag on the new shapes?
- Can you still walk through the mountain tunnel, and under the big mushroom caps?
- Any slowdown in big caverns fights (the new shapes add physics work)?
- Emily: does the normal slide feel right for her, or do you miss the Blink?

## Co-op picks, spectating, bugs, ring pathing, free heroes (2026-12-19) - nobody has played these yet
- Co-op only: upgrade picks no longer open the full cards (the game can't pause, so you stood still taking hits). A strip appears at the bottom; keep fighting and press 1, 2 or 3 (4 rerolls). Controller: LB moves the highlight, LT takes it. The altar shop still opens the full cards (a waiting pick keeps its three choices).
- Co-op only: when you're down, the camera follows a teammate until the round is cleared. Space / A / click: next teammate.
- Flying bugs: slower (base 4.8, cap 6.8, was 5.5 / 8), dive 1.5x (was 1.7x), 4 damage (was 5), 2.0 s between dives (was 1.6).
- Ring pathing: enemies pick the ramp that gets them to you soonest, climb up the middle and step onto the ring at the landing. In a test 9 of 12 grunts reached a hero parked on the ring within 60 s (before: 0-4 in 30 s, mostly on the wrong side).
- All heroes are unlocked (heroes.gd ALL_FREE; set it to false to bring the unlock rules back).

## Underground tunnels, pouches on touch (2026-12-20) - nobody has played these yet
- Spore pouches burst when you walk into them (no more "press E"). Any hero, co-op too.
- Underground tunnels (tunnels.gd) replace the earth-mound "burrow" tunnels. One entrance hole near a side of the ground floor: a ramp down 5 m into a corridor that runs to a junction and splits into up to three branches, each coming back up its own exit hole by another side. Holes have a low rock rail round three sides (open where you walk in) and two big glowing mushrooms at the way in.
- Enemies follow you down: they walk to the best hole and along the corridors (in a test 8 of 8 grunts reached a hero deep in a branch within 40 s). Flying bugs take the same route and stay in the tunnels.
- No rain or spore drift falls into the tunnels. Things to check: camera in the 4 m corridors, is it too easy to hide down there, are the holes easy to find?

## Play solo screen (2026-12-20)
- The title's "Heroes" button is gone: "Play solo" opens the hero screen (abilities, stats, model options) and "Start run as ..." starts the run. Each hero shows your best run with them (heroes.gd best_run, saved when a run ends; earlier runs didn't record the hero, so everyone starts at "No runs yet").
- (later) Ice no longer reaches into the tunnels under a frozen pool (player.gd on_ice checks height). Tunnel walls are now curved, roughened rock vaults with root ribs arching over the straight runs (tunnels.gd _vault, _build_ribs). Do the ribs read, or do they need to be thicker / glow more?
- (later) Capes rebuilt (hero_model.gd _add_cape): skinned cloth fitted to each model's back, following the spine and a little of the thighs, trim on the hem. They used to be stiff boxes on the model root that floated, cut through the body and sat on the chest of models that face the other way. Check them while dashing, dying and in the ability animations.

## Solo start and fullscreen (2026-12-20)
- Starting a solo run from the hero screen no longer reloads the scene (main.gd swap_local_hero): no 3 s stutter.
- The window mode is applied once at launch (and when changed in Settings), not on every scene load, so restarts no longer pull you out of fullscreen. F11 toggles fullscreen and remembers it.

## HUD G1 (2026-12-20)
- Top: one tracker strip (round, enemies left or next-round countdown, run time, a day/night arc with the sun or moon moving across it, the day/night clock and weather, coins, kills). Left: party list of teammates (colour, name, hero, level, health; DOWN with the revive filling in; the one you watch while down is outlined; hidden alone). Bottom centre: your plate with the ability beside it. Boss bar moved under the strip. Check it over a real network game, and at 1080p+.

## Smoothness at high refresh rates (2026-12-20)
- Physics interpolation is on (project.godot) for heroes, enemies and shots, and the camera is placed every rendered frame from the hero's smoothed position and the current mouse angle (player.gd _update_cam). Before, everything moved 60 times a second, so at 240 Hz three frames in four repeated the last one: it read as lag. Check: does it feel smooth at 144/240 Hz now? Any streaks when enemies spawn or heroes teleport?

## Co-op XP, enemy swings, settings tabs (2026-12-21)
- Co-op XP: the killer's orbs are the biggest share; every other living hero gets 30% of that kill's XP straight away (enemy.gd XP_SHARE).
- Enemy melee: a swing starts a little closer in (90% of reach) and lands after a short windup (0.22 s, 0.4 s for big ones) only if you're still within 115% of reach. Step or dash out to dodge. Tune with SWING_* in enemy.gd.
- Settings are in tabs (Display, Graphics, Interface, Audio, Controls). New: HUD size (70-150%, in-game HUD only), next to the menu and text size.

## Knockback, walk-in altar, temple in the cliff, landmarks (2026-12-21)
- Hero hits knock enemies back from whoever hit them: claymore, hammer and scythe hard (about 1 m, and it breaks a swing that's winding up), orbs a little, shots a nudge; bosses barely move. KNOCK_* in enemy.gd.
- Stamina recovers a bit faster (38/s, was 32) and starts sooner (0.65 s, was 0.8).
- Capes are gone, and so is the hero model switcher: each hero always uses their own look (heroes.gd look()).
- The altar opens its offerings when you walk into its ring and closes them when you walk out (solo too, and the game keeps going). Put away with E inside, it stays shut until you leave; E opens it again.
- The sealed room (Buried Temple) is built into the west cliff: the rock is cut out round it and its front is flush with the cliff face (scenery.gd _add_sanctum, TEMPLE_ALONG).
- The corner hallways are gone (the tunnel through a mountain, the three cliff grottos). New landmarks on the floor instead: fallen giant mushrooms, ruined archways, crystal gardens and fairy rings (scenery.gd _build_points_of_interest).

## Breaks, merchant, elite affixes, more ruins (2026-12-21)
- Breaks between rounds are 30 s (main.gd BREAK_TIME); Enter starts the next round early (host / solo).
- From round 2 a travelling merchant's cart rolls in near the middle for each break (gold beam, MERCHANT sign). Walk up to shop on the strip: Relic of the deep (90), Heartwood draught +15 max health (40), Lucky spore (30), Spore pouch (20). It leaves when the round starts. Prices: MERCHANT_PRICES.
- Elites get an affix with a coloured ring and a name over their head: Fast, Shielded (a bubble soaks half its health), Volatile (bursts on death). They drop a little more (enemy.gd AFFIXES).
- More ruins on the floor: colonnades, rotundas, ruined walls with a window, obelisks, beside the archways (12 landmarks a map).
- (later) The altar is a ruined watchtower (scenery.gd _watchtower): 13 m stone tower with a beacon fire and a light beam you can see from anywhere, torches at its door, glowing stones leading to it from the start. Shop at its foot as before. Not climbable (it would be a safe perch).
- The ring: rounded rock terraces in two rows break up the cliff faces (each step taller than a double jump), and giant fungal shelves grow out from the ring's inner edge at ring height. Once the ring is open you can walk out onto them; they count as ring (ledge.bridges). Shelves keep away from the ramps.

## Tunnel gateways and overgrowth (2026-12-21)
- Tunnel holes: an arched stone gateway over the top of each ramp (keystone rune, hanging lantern), dressed-stone walls with capstones down both sides, sconces on the walls (tunnels.gd _gateway). The two big glowing mushrooms are gone.
- Overgrowth: vines along the whole ring edge (some with glowing bulbs) and down the outer walls, a few down the watchtower; shelf fungus clusters up the cliffs; 5-6 walkable fungal shelves per side (was 2-3). Vines are MultiMeshes (scenery.gd _flush_vines).
- Load time: couldn't measure cleanly (another copy of the game was running, and even the previous version took 38 s to build here). Check how long a map takes to load on your PC.
- (later) The high-ground damage bonus is gone (ledge.gd HIGH_GROUND_DMG = 1.0); the ring banner no longer mentions it.
- (later) The watchtower is fungus-claimed: a giant glowing mushroom grows out of its top, shelf fungus spirals up it, spore veins glow in the stone, spores drift off the cap, and a soft spore-coloured beam replaces the fire. Not climbable (no high-ground bonus any more).

## Batch (2026-12-21, later)
- Watchtower is climbable: 15 shelf-fungus steps spiral up (each a short jump) to the roof, then three giant mushrooms to the summit. Step tops are flush with what you stand on (no feet clipping). The path to its door is rounded flagstones lit by little glowing mushrooms.
- Merchant: a mossy wagon with a spotted mushroom-cap roof, vines, shelf fungus, crates and potions, hanging lanterns; the keeper is a mushroom man (red cap, mossy beard, satchel, lantern on a stick) who bobs and waves. The 4-card strip is centred (it overflowed to the right).
- Reroll: 3 coins, then +3 each time in a run (3, 6, 9, 12...).
- Knockback cut to under half (melee 3.2, was 7); enemies are only slowed while pushed, and a hit can break a swing at most every 1.6 s.
- Spitters: spit every 1.9 s (was 2.6), 11 damage (was 8), globs fly at 16 (was 10), always lead you a bit, walk faster.
- Underground: 5 m ceilings (floor at -6, was -5); roots hanging from the ceilings, crystal clusters, glowing spore pools, bones, giant mushrooms to the roof, mine rails along straight runs and one abandoned cart.
- New mobs: Burrower (round 7+): travels under the floor where it can't be hit, surfaces by you with a warning ring, erupts (14 damage), fights for 4.5 s, dives again. Spore Shaman (round 9+, 2 at most): hangs back ~11 m, every 5 s heals enemies within 8 m by 30%.
- Ground: 16 fallen logs (moss, shelf fungus, ferns, solid cover), the toppled giant mushroom is now a huge hollow log, grass tufts and moss clumps in patches.
- HUD is mossy green (every theme); menus too.
- Title: the hero stands in a glowing rune circle in a pillared hall under a grand arch with banners and braziers, three other heroes posed round it, spores drifting in a light shaft; the camera drifts in front.
- Known: the Meshy miner (grunt) and fungal giant (boss) models are broken in the files themselves (holes) - they need re-exporting.
- (later) Default grunt is now the Sporebound and default boss the Mushroom King; the broken Meshy miner and giant are last in the lists (enemy_skins.gd) and no longer prewarmed.

## Spore Matriarch overhaul (2026-12-21)
- 1.5x health (300 at round 10, was 200), walks at 3.4 (was 2.8) and 35% faster when you're 10 m+ away.
- Three phases (under 60% and 30% health): a roar, a shockwave and a banner; she gets faster each time and every cooldown shrinks (x0.75, then x0.55).
- Moves, each with a wind-up: aimed spore fan (5 globs, 7 in phase 3, leads you); slam when you're close (6 m ring shown first, 24 dmg); from phase 2 spore rain (circles under every hero, mortars land 1.15 s later for 16 dmg and leave a pool that hurts 8/s for 4 s), a charge when you're 9 m+ away (26 dmg on contact) and a brood (a bloater and grunts bud out of her).
- Test (round 10, hero standing still with no i-frames): about 100 damage per 14 s in phase 1, far more in phases 2-3. Moving should cut that a lot; tune M_* in enemy.gd if it's too much.

## Title backdrop fix and enemy pathing (2026-12-21)
- Title: the hall no longer has its own floor slab (it stood 6 cm proud and swallowed the hero's feet). Relit: warm key light, a soft pool of light from above, a pale backlight for the hero's edge, cool fill, a green glow deep in the hall; the cone of light (a hard green wedge on the floor) and the strong green rim are gone.
- Enemy pathing (nav_grid.gd): the ground floor is a 1 m grid probed against the real collision after each map is built (~0.2 s): logs, ruins, rocks, pillars, the tower, hole edges. Enemies walk straight when the way is clear, otherwise follow an A* path (jump point search) and cut corners when they can. The sanctum, tunnel and ring routing still choose the goal; the grid only handles the floor. Test: a U-shaped wall trap between a grunt and the hero, reached in ~6-7 s with the grid, never in 20 s without. Cost ~1 ms a frame with 80 enemies.

## Title and menus (2026-12-21, later)
- Feet: every hero model is lifted 5 cm (hero_model.gd FOOT_LIFT): the idle pose put the feet ~3 cm under the floor and the soles lower (it showed on the title close-up; in play too).
- The Dungeon picker is gone from the title: runs start in the Fungal Caverns and stay there.
- Controls: keys drawn as keycaps, in three groups (Moving, Fighting, Menus and other), keyboard and controller side by side. The same list is on the Controls screen and under the mouse slider in Settings > Controls (scrolls if short on room).
- Fungal title (fungal_ui.gd): the logo is drawn in code: moss-green word with a breathing glow, vines growing across it as it fades in, glowing mushrooms sprouting from the R, B and N, spores dripping. A vine runs down beside the buttons; the hovered/focused one gets a lit bulb and a little mushroom. Vines hang from the top bar and sway. Buttons are mossy bark panels with a moss edge.
- (later) Logo: the vines are off. Logo styles in fungal_ui.gd (logo_style): sprout, mycelium, plaque, amanita, and "toadstool" (in use): chunky red fly-agaric letters with cream spots, each tilted and bobbing; toad_variant "a" (in use) = the T is a whole mushroom, "b" = and both O's are caps seen from below (spotted rim, cream gills), "c" = the T mushroom with cream goo dripping off the letters.

- (2026-12-21) Altar watchtower: the spiral of shelf-fungus steps up its side is removed, so the tower and its roof mushrooms are no longer climbable (decoration only). The flagstone path and the small decorative shelf fungus stay.

- (2026-12-21) Co-op fairness: spore upgrades (Meta) only apply in solo runs. Online every hero starts at base stats; the host's hero (made on the title screen) has them taken off when the co-op run starts (Meta.remove in main.start_net). The Upgrades screen says so.
- (2026-12-21) Altar looks in scenery.gd (altar_look): "classic" (stone tower + three roof mushrooms), "rootbound" (glowing roots coil up the tower), "lantern" (in use: glowing cracks, one huge glowing cap roof with hanging glowing tendrils, ring of lantern mushrooms round the foot, breathing lights), "heart" (glowing bands, floor threads, a pulsing orb cradled in curled caps on the roof). The glow colour is rolled per map.

- (2026-12-21) Hero balance pass (measured in a test arena: one target 2.6 m away, 14 targets within 5 m, 3 targets 9-11 m away, and time survived under 16 damage/s). Delver 0.9 dmg / 0.62 s (was 0.75 / 0.7); Huntress 0.45 / 0.6 s, dash 6 s (was 0.6 / 0.55, 5 s); Emily 0.8 (was 0.7); Spore Witch 0.75 dmg, 95 hp (was 0.9, 90); Bulwark 1.5 dmg, Shield wall 18 s (was 1.9, 15 s); Reaper 1.6 / 1.1 s (was 1.5 / 1.2); Sellsword unchanged. Single-target damage now 1.25-2.4/s for everyone (was 1.1-3.35), crowd damage for melee 11.5-15.6/s (was 12.3-17.7).

- (2026-12-21) Testing tools are debug-only: release exports (itch.io / GitHub Releases) have no Testing tools button, no F1 / ` panel, and ignore --round/--god/--spores etc. Running from the editor or `godot --path .` still has them.

- (2026-12-21) Intro: the first title of each launch fades in from black on the cover shot (heroes under the archway, big toadstool logo), holds ~3.6 s with a slow push in, then glides to the usual title drift while the menu fades in (any key/click skips). menus.gd _begin_intro/_intro_tick.
- (2026-12-21) Minimap (minimap.gd, top-right of the HUD): turns with the camera; you (arrow), teammates (hero colours), enemies (red; elites orange; bosses big purple, kept on the rim), altar (gold diamond) and merchant ($) pinned to the rim when far. Range 38 m.

- (2026-12-21) Spores (Spore drift weather and the ground vents) are 2.6x bigger by day and swell to 4.8x through dusk into night, and there are 3x as many (660 weather spores, 36 per vent) (weather.gd SPORE_DAY_SCALE / SPORE_NIGHT_SCALE).
- (2026-12-21) Air spores: an always-on layer of 1400 spores drifting every which way through a 52 x 14 x 52 m box round you (65% of them by day, all at night), on top of the weather and vents. Off in the tunnels. weather.gd _particles_air / AIR_AMOUNT.
- (2026-12-21) Glowing floor fungus (scenery.gd _build_glow_floor, caverns): 110 spots of tall glowing mushroom clusters (18 with a soft light), glowing puffball mounds, coral fungus fingers, fairy rings of tiny glowing caps, and glowing mycelium threads, in the map palette. Walk-through (no collision); merged into the map chunks.
- (2026-12-22) Menus: one highlighted button at a time. Moving the mouse onto a button picks it (focus) and the arrow keys / controller carry on from there; a resting mouse no longer lights a second one (menus.gd _one_pick; every menu button, plus the vine marker on the title).
- (2026-12-22) Co-op lobby redone (lobby_ui.gd): four spots with each player's hero on a toadstool, vines and mushrooms growing on a card when that player is ready, mycelium threads joining them, one address with a Copy button. Port numbers and UPnP details are gone from all on-screen messages (they're in README.md). Check with real friends: does the address shown let them in?
- (2026-12-22) Meshy miner and giant remade in Blender (models/meshy/*_v2.glb): closed bodies instead of loose scraps, glow, moss, mushrooms. The miner is now the standard zombie and the giant is the Spore Matriarch (first entries in enemy_skins.gd). About 40 zombies: 27.5 ms a frame, was 44 with the old model. Check on a weaker PC, and in co-op.

## New hero and enemy models (2026-12-22)
All seven heroes and six enemies (hound, spitter, bloater, moth, grub, shaman) were remade in Blender.
- Do any clothes or gear poke through each other on Q abilities? (Standing, running, attacking, jumping and sliding were checked in still pictures.)
- Can you tell the enemies apart quickly in a crowd, at night and in mist?
- Do the Witch's cap, the Huntress's antlers or the Reaper's horns get in the way of the camera?
- Does co-op run as smoothly as before with four heroes on screen?

## Character light, merchant and shop (2026-12-22)
- Heroes and enemies now get a soft light from the camera (char_light.gd ENERGY). Too bright, too dark, or right?
- The merchant opens the full card screen. Alone it pauses the break; in co-op the clock keeps running. Is 30 s enough there?
- One of each ware per visit, and your price goes up each time (MERCHANT_STEP in main.gd). Still worth saving for a relic?
- The merchant opens by itself when you walk up. Handy, or does it ever open when you were only passing?

## Team board and the new merchant (2026-12-22)
The merchant notes further up are out of date: he now comes every 5th round with a random 4 of 10 new wares.
- Hold Tab with friends: can you read everyone's upgrades? Is giving coins easy to find?
- Do 4 wares every 5 rounds feel worth saving for? Which ones do you never buy?
- Go through the tunnels under the altar, the merchant and the sealed room: nothing should open.
- Is it bright enough at night without the old night vision spores?
