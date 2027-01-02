# Rotborn
\nFormerly "Dungeon Panic 3D". Old saves are copied over on first start (save_migrate.gd).

Godot 4 project (made with 4.8). Open it in the Godot editor and press F5.

This is the dungeon reskin of North Pole Panic 3D. Gameplay is unchanged: same rounds,
stats, upgrades, map layout rules and collision sizes. Only the look and the names changed.

## The map
One map, the Fungal Caverns: river cobbles and moss, giant mushrooms, crystals. A delver with a
headlamp vs shroomkin, cave crawlers, boss "The Spore Matriarch". Shots are crystal shards.
(2026-12-22: the Torchlit Crypt and the Molten Forge were taken out.)

Every color, name and enemy word lives in dungeon_theme.gd, so the look can be tuned there.

Controls: WASD move, arrow keys or mouse move the camera, Space jump (double jump), hold Tab for the team board,
Shift and Ctrl (or C) the hero's two moves, M toggles music,
E uses the altar, Esc frees the mouse, click recaptures it. Shots fire automatically.

## Spending coins
Coins drop from every kill (1 to 2 each, 10 from a boss, 10 from a treasure chest).
Press E to use them:

- Altar shop at the centerpiece: healing draught (10 coins, heal 40), rush vial (8 coins),
  blessing (25 coins, +15 each time, pick 1 of 3 upgrades).
- Upgrade rerolls still cost 3.

All prices are guesses and live at the top of main.gd (shop).

Rounds: every 5th round is a big one, in a fixed order (main.gd BIG_ORDER): 5 Pack Leader, 10 Spore Matron, 15 Deep Maw,
20 Lantern Keeper, 25 Spore Matriarch, 30 Crystal Warden, 35 Rot King, then from the start again, every 3rd round (BIG_LATE).
Mini bosses lead a hound round (fast, fragile, drops a treasure chest: full heal + free upgrade). Bosses drop a relic: pick 1 of 3 mega upgrades.
Round numbers and boss health are tuned by the constants at the top of main.gd.

Files:
- dungeon_theme.gd  the look: colors, names, words used in the UI
- main.gd           arena, HUD, round system, upgrade menus and upgrade lists
- player.gd         movement, camera, auto-fire, stats, player model per look
- enemy.gd          grunt, hound and boss behavior, drops and models per look
- projectile.gd     player shots and boss shots
- pickup.gd         xp, coins, potion, rush vial, treasure chest, relic
- ledge.gd          ledges, mushroom caps and springs (see "High and low" at the end)
- playthings.gd     bounce caps, cannon flowers, boom shrooms, snapjaws, shroomlings, shy shrooms (models: `tools/blender/cavern_toys.py` makes `toys.glb`)
- scenery.gd        the map: lighting, fog, floor, walls, centerpiece, pillars, cover
- fx.gd             particle bursts, damage numbers, hit-stop
- shaders/          floor.gdshader (procedural floor for each look), vignette.gdshader
- gfx.gd            helpers that build shapes in code
- sfx.gd            sound player (autoload): Sfx.play("name")

Sound: the files are in sounds/, mixed from CC0 recordings by tools/blender/make_sounds2.py (sounds/CREDITS.txt).

Graphics: needs the Forward+ renderer (the default) for glow, ambient occlusion and volumetric fog.
If it runs slowly, turn off Heavy effects in Settings > Graphics, or FANCY_FX / FLOOR_SHADER at the top of scenery.gd.

## Merged build (2026-12-14)
This copy combines the three feature copies: title/pause/settings menus (menus.gd, settings.gd),
high scores (scores.gd) and the coin uses (altar shop). The title screen shows the best run.

## Performance changes (gameplay untouched)
- Static scenery is merged at load into a few meshes per 25 m square (Gfx.bake): about 500-580 separate
  mesh draws become 120-160, and each shadow cascade saves the same again.
- Each enemy's 12-22 parts are merged into one cached mesh with 3-5 surfaces per look and kind.
- Shots, xp orbs, coins and hit sparks share meshes instead of building new ones each time.
  Hit-spark particle nodes are reused. Shots, xp orbs, coins and sparks no longer cast shadows.
- Shots fetch the enemy list once per physics frame instead of once per shot, and compare squared distances.
- New settings: Shadows (High = original, Medium = 2 cascades, Off) and Anti-aliasing
  (MSAA 4x + FXAA = original, MSAA 2x, FXAA only, Off). Defaults match the old look.
- Settings > Graphics > Heavy effects switches glow, SSAO and volumetric fog.

## Priority-list additions (2026-12-14)
- Default look is now Fungal Caverns (dungeon_theme.gd DEFAULT = 1).
- Coin markers (coin_marker.gd): a glowing floor ring and floating price tag at the altar shop.
  Gold and pulsing = you can afford it, grey with "need N more" = not yet.
- Player model in Fungal Caverns: KayKit Adventurers "Rogue_Hooded" (CC0, models/kaykit/) holding the
  1-handed crossbow, with Idle / Running / Jump / Dodge (slide) / Shoot / Death animations. Other looks keep
  the block figures. If the model file is missing the block figure is used.
- Sounds: takes of the same sound are name_1.ogg, name_2.ogg...; sfx.gd ROUTES says what the older names play.
- Game feel: enemies flash white when hit, and topple and sink when they die instead of vanishing.
- Upgrades kept between runs (meta.gd): each run pays Spores (3 per round reached + 1 per 10 kills).
  Spend them on the title screen > Upgrades: three on offer at a time, a new three after you take one.
- New enemies: Spitter (from round 3, stops 13 m away and spits spores) and Bloater (from round 6,
  slow and tough, bursts for 18 damage within 3.2 m when it reaches you or dies).
- Second boss (The Crystal Warden): rings of 10 shots every 4 s and summons 2 spitters every 9 s.
  (Which boss comes when: see "The end of a run".)
- All new numbers are constants at the top of main.gd, enemy.gd and meta.gd. See PLAYTEST.md.

## Overhaul (2026-12-15)
Done in five phases; a copy of the build after each phase is in dungeon-reskin/overhaul/.

1. Fixes. Price tags (altar) now draw on top of models, so the mushroom cap can't hide
   them. The floor "puddles" were squashed spheres that stuck up through pillars and swallowed
   your feet; they are now Decals that paint only the floor. The shiny blue circles came from those
   spheres' bent normals, the mirror-smooth pool and a glowing disc that touched the edge of the big
   mushroom's cap; all three are fixed.
2. HUD (hud.gd; mush_ui.gd has the shared mushroom look). One plaque top centre (hud_top.gd): the round in a
   medal whose ring fills up, coins, kills, how many are left and the clock; under it the boss bar with its
   stance bar under it (hud_boss.gd), your hero bottom centre with level, health and experience
   (hud_plate.gd), abilities over it, and a minimap drawn from the walking grid (minimap.gd).
   Upgrade, chest, relic and altar menus are cards: a mushroom with an icon, keys 1-3.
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
- Round intro lettering: Titan One by Rodrigo Fuenzalida, SIL Open Font License 1.1. See fonts/TitanOne-OFL.txt.

## Polish pass (2026-12-16)
- Visibility: enemies get an orange outline (bosses red), the hero a cyan one (shaders/outline.gdshader, used as material_overlay). Toggle in Settings ("Outlines on enemies and hero"). Headlamp is twice as bright and wider, plus a soft light around the hero.
- No hitting through walls: shots stop on anything solid (projectile.gd raycast, layer 1). Auto-aim and melee ignore enemies you can't see (player._can_see). Spitters only stop to shoot when they can see you.
- Collision added to the cavern wall bulges, the big boulders at the walls and the crystal clusters there.
- Enemy pathing: when blocked they slide along the obstacle, and if they barely moved for 0.6 s they switch sides and detour, backing off first when really wedged (enemy._check_stuck).
- Mushroom fountain: fountain.gd, shaders/fountain.gdshader; `tools/blender/cavern_fountain.py` makes `fountain.glb`. Its caps are solid, its pool is normal ground.
- Title screen: your hero up close with the cavern out of focus behind, menu on the left over a dark gradient (mush_button.gd). The logo is drawn live by rot_logo.gd (also the loading screen and the intro; `intro` picks one of three).
- Music: nine arcade tunes written for the game and played by small synths (tools/blender/make_tunes.py): title, a playlist for runs (another from round 9 on), boss, Rot King, end screen. Crossfades between them (sfx.gd set_mood).

## Roadmap batch (2026-12-17)
- Bigger crowds (merged from prototypes/crowd): enemies no longer collide with each other in the physics engine; a shared grid pushes them apart instead (enemy._separation). Alive cap 30 -> 80 (main.CROWD_CAP), growing 2 per round. 300 enemies went from about 46 ms to 13 ms a frame in the prototype test.
- Screen scaling: stretch mode canvas_items / expand is now set in project.godot too (it was only set at runtime before). The UI is laid out for 1280x720 and scales up with the window (2x at 1440p, 3x at 4K). Settings > Interface size (80% to 150%) on top of that.
- Controller: left stick or d-pad move, right stick camera, A jump, B and RB the hero's two moves, X interact, Y or RT ability, Start pause, B back in menus, Back or Start restart after death. Menus and upgrade cards work with d-pad/stick and A. Controls screen lists both layouts.

## Polish batch 1 (2026-12-19)
- Hero silhouette: when scenery (mushrooms, trees, ferns: decor with no collision, so the camera
  doesn't dodge it) hides the hero, a faint cyan silhouette shows through (shaders/xray.gdshader,
  chained after the outline in Player.apply_outline; on even with outlines off). Opacity and the
  self-overlap margin are uniforms at the top of the shader.
- Floating motes and title-screen spores are soft round dots (Gfx.dot_texture) instead of hard squares.
- Banners (round start, bosses, night falls...) moved from dead centre (on top of the hero) to the
  upper third: big headline, smaller line under it, quick punch-in and fade-out (GameHud.show_banner).
- Before round 1 the top left reads "GET READY / first round in N" instead of "ROUND 0"; between
  rounds it counts down "next round in N".
- Damage you deal is shown x10 (Fx.DMG_SHOWN) so hit numbers are whole ("8", not "0.8"). Hero
  stats and the Bloom / Starfall descriptions use the same scale. Display only: no balance change.
- Outlines only draw outside the silhouette now. The inverted-hull rim used to leak across the
  model as stray lines wherever an arm, leg or the bow crossed the body. A stencil mask pass
  (shaders/outline_mask.gdshader) marks the model's pixels first and the outline skips them
  (Enemy.outline_mat returns mask -> outline). Hero mark 2, enemies 1, so where the hero and an
  enemy overlap both outlines still show. The outline is now drawn in the transparent pass.
- Settings > Display: "Refresh rate (frame cap)" replaces "FPS limit". Default "Match monitor (N Hz)"
  caps the frame rate at the monitor's refresh rate; 30-360 Hz or No limit can be picked. A saved FPS
  limit carries over. (Godot can't switch the monitor's own refresh rate; that's the OS display settings.)
- Settings > Controls: Mouse sensitivity slider, 0.1x to 3x (1x = the old speed, 0.003 rad per pixel).
- Known asset problem (not fixed): the Meshy fungal miner and fungal giant models have holes all
  over them; the floor shows through. It's in the .glb files themselves (the reduction from
  1.8M / 6M triangles tore the mesh), not in the rig or the outline. The orange specks still
  seen on miners are the outline showing through those holes.

## Co-op groundwork (2026-12-19)

Step 1 of COOP_PLAN.md: the game can now run several heroes at once (no networking yet).
`main.player` is still your own hero; `main.players` is everyone. Enemies chase the nearest
hero, kills go to whoever landed the last hit, the run ends when every hero is down, and a downed
hero gets back up when the round is cleared. Solo play is unchanged. Try it with test bots:
run with `-- --bots=1` (up to 3; see COOP_PLAN.md). Heroes are now on physics layer 5
(`Player.HERO_LAYER`) instead of layer 1. Backup of every script from before this change:
`../scripts_backup_2026-12-19_before_coop/` (next to this folder).

Step 2: with teammates the game no longer pauses for menus (level-up cards, chests, relics, the
altar, the pause menu). Your hero stands still while a menu is open and is safe for the first 4
seconds of an upgrade pick. Solo still pauses as before. Upgrade picks now go by name
(`_roll_names` / `_apply_pick` in main.gd), and every upgrade function takes the hero it applies
to. Backup from before step 2: `../scripts_backup_2026-12-19_before_coop_step2/`.

Step 3: online co-op works. On the title screen pick "Play together (online)": one player
hosts, the others type the host's address and join (port 7000, UDP). Over the internet the
host's game asks their router to open the port itself (UPnP) and shows the address friends should
type, on screen and in the pause menu; if the router won't, it says so, and the port has to be
forwarded by hand (or use Tailscale / playit.gg). `-- --no-upnp` skips it. Up to 4 players, joining mid-run is fine. The host's
game runs the fights; each player moves their own hero. New files: `net.gd` (autoload `Net`,
connections and messages) and `net_world.gd` (what the messages do). For testing on one PC run
one copy with `-- --host --bind=127.0.0.1` and another with `-- --join=127.0.0.1`. Details in
COOP_PLAN.md. Also fixed: the sanctum's price tag checked the old room once during a map change
(an error in the log). Backup from before step 3: `../scripts_backup_2026-12-19_before_coop_step3/`.

Co-op lobby (2026-12-20): "Host a game" now opens a lobby instead of starting the run. Friends
who join show up in a list with their name and hero; each can change hero and presses Ready, and
the host presses Start once everyone is ready (the host can also start alone). Everyone then loads
the host's map together. Your name (typed on the Play together screen or in the lobby) is saved in
`user://player.cfg`, and in the run it floats over your hero with the hero's name on everyone
else's screen, and is used in "joined", "is down" and revive messages. Leaving the lobby (button or
Esc) stops hosting or leaves the host. Joining a run that has already started still drops you
straight in, and `-- --host` on the command line still skips the lobby.

## Model hitboxes and Emily's slide (2026-12-19)

- Map models now have hitboxes that follow the models themselves (scenery.gd `_solidify`). The
  old boxes and cylinders under them were smaller than the models, so you could jump into the
  top of a mountain rock, a hill's mushroom or a crystal outcrop and stand hidden inside it (on
  a caverns mountain the box stopped 4.4 m below the rock's top). Now you land on the surface.
  Covers mountains, the tunnel mound, boulders and crystal outcrops, hill tops, and the rocks
  and crystals at the walls. Rocks and crystals get a simplified wrap (cheap); mushrooms
  get an exact copy of their surface, so you can stand on a cap and still walk under it. Wall
  fungus shelves stay walk-through so they can't be climbed like a ladder. The old shapes stay.
  Pebbles, small mushrooms and shards (under 0.7 m) stay walk-through.
- Emily's slide key is a normal slide now (and the air dash in mid air), like the other heroes,
  instead of Blink. `_blink()` is still in player.gd, unused.
## Hills and Emily (2026-12-17)
- Fall damage (player.gd): drops over 6 m hurt, 2 hp per metre past that, at most 40% of max health (2026-12-20; was 4 m / 3 hp). A double jump or air dash in mid air breaks the fall (the drop restarts from there), and pressing slide just before landing rolls: 30% damage up to 0.4 s early, none within 0.15 s before or 0.12 s after landing.
- Stamina (player.gd, 2026-12-20): 100, jump 8, double jump 12, slide / air dash 16, back at 45/s after 0.5 s. Thin gold bar under the health bar while it isn't full; it flashes red when a move is refused.
- Wall exploit: the outer walls are now solid 80 m blocks with nothing to climb in front of them. Player position is also hard-clamped inside the map, with a reset if you ever fall under it.
- New wall look: the ground floor is ringed by a broken rock cliff (random columns of different widths and depths) with moss, shelf fungus and crystals growing out of it.
- Hills: 6 low mounds with a mushroom, crystal spire or rocks on top. Enemies walk over them.
- Floor clutter: the little colored boxes are gone.
- Heights: mushrooms and pillars now come in short (2-4 m), normal (4.5-8 m) and giant (11-18 m). Rocks vary from pebbles to 9 m boulders.
- Shading: lower ambient light, less saturation (0.92, was 1.25), more contrast and stronger ambient occlusion. Glowing models glow less.
- Prompts: "Press E to ..." now shows as a bar on screen under the crosshair (X on a controller) instead of floating 3D text. The rings on the floor stay.
- Delver bow flipped 180 degrees.
- New hero: Emily, the Starweaver (free). Basic attack: homing star bolts that curve in from the wand; every 4th one bursts into 3 little stars. Q / Y: Starfall, 7 shooting stars rain on the biggest crowd within 16 m (11 s cooldown). Moon ward: every 9 s a ring of moonlight slows everything within 6 m for 2.5 s and shoves non-bosses back (no damage). Slide became Blink, a 7 m teleport (back to a normal slide since 2026-12-19). 90 hp, quick on her feet, low damage per bolt. Look: purple tinted, long hair, a bent witch hat with a gold band and a star on top, a star-tipped wand, a little star that circles her, and sparkles when she runs.

## Testing tools (dev_tools.gd)
F1 or ` (the key left of 1) opens a testing panel in a run; the title screen has a "Testing tools"
button too. It never shows unless you open it. Solo, the game pauses while it's open (untick to watch).
- This run: jump to round N (the next round started is N, on the map tier round N is on, so enemies
  scale as if you got there), skip the round (enemies vanish, no loot), kill all (with loot), force
  the next round's kind (normal, hounds, swarm, boss, boss2), spawn any enemy or boss (grunt, spitter,
  bloater, bug, hound, boss, boss2) N at a time.
- Hero: set level (random picks, or every pick opens for you), +100 coins, +100 spores, full heal, god mode.
- World: day or night, add a test bot.
- Test run setup: start round, level, time, first round's kind, coins, bots, god mode. Used at every
  run start (R restarts too) until "Clear setup".

Launch arguments (after Godot's own and a `--`) fill in the setup and skip the title screen:
`Godot --path . -- --round=20 --level=10 --god --night`
Also `--day`, `--coins=N`, `--spores=N` (once), `--next=boss|boss2|hounds|swarm|normal` (first round),
`--dev` (open the panel), `--title` (show the title anyway), and the existing `--bots=N`.
Online co-op: host only (joined players get a "host only" note). Adding bots and
restarting into a test run are offline only, since they'd put joined players out of step.

Update 2026-12-20 (later):
- Stamina is a bit less generous: jump 10, double jump 15, dash/slide 22, refills at 32 a second
  after 0.8 s (player.gd).
- Bigger rounds: 4 + 2 enemies a round (was 3 + 1.5), more alive at once and a shorter spawn gap.
  Co-op scales harder with the number of heroes: count x1.9 / 2.7 / 3.4 and damage x1.25 / 1.45 /
  1.65 for 2 / 3 / 4 heroes (main.gd TEAM_*).
- Omens: rare events (15% of rounds from round 3, never on boss rounds) that last 1 or 2 rounds:
  Blood moon, Frenzied rot, Iron spores (enemies faster / stronger), Spore bloom, Hunter's wind
  (heroes faster / stronger), Leaden air, Withering (heroes slowed / weaker). Banner when one starts,
  shown next to the clock while it runs (main.gd OMENS).
- Hero gear: every hero has a signature piece in their colour so you can tell them apart: Delver a
  teal-trimmed cape, Huntress a glowing circlet, Sellsword steel shoulder plates, Spore Witch a
  mushroom cap, Bulwark a blue cape and plates, Reaper horns and a black cape (heroes.gd "gear",
  built in hero_model.gd).
- Underground tunnels (2026-12-20, replaced the earthen burrow mounds): an entrance hole near one
  side of the ground floor ramps down into a corridor that splits into branches, each coming back
  up its own exit hole. Lit by glowing mushrooms, spore sacs and coloured lights in the map's spore
  colours. Enemies and bugs follow you down (tunnels.gd waypoint).
- Spore pouches burst when you walk into them (no more pressing E).
- The "Hosting on port 7000..." banner at the start of a hosted run is gone (the address is still
  in the lobby and the pause menu).

## Checkup (2026-12-22)
- Saves (safe_cfg.gd): written to a .tmp file first, the last one kept as .bak, a damaged one set
  aside as .broken and the backup used.
- Shader patterns use a whole-number hash (floor.gdshader hash21): the old one cut stones in half.
- Bosses and brutes have their own, roomier copy of the path grid (nav_grid.gd).
- Extra features (prototypes.gd, all on, co-op too; the slow motion is solo only): Rot Hearts, Cursed shrine, Evolutions, boss entrance, last-kill slow motion, Deep glow lighting. F1 panel > Extra features, or -- --proto=heart,look1 for just those (--proto=none for none).
- Arrows pierce 1 enemy and knives 2 from the start; Bloom and Starfall grow with half your damage; ability cooldown cuts stop at 60%.
- 60% of spawns come in ahead of a running hero (main.SPAWN_AHEAD).
- Quitting a run asks first and pays its spores and coins (main.quit_payout). Co-op: rejoin with the same name and hero to get your level, upgrades and coins back (net_world.gd _kept).
- New settings: master volume, screen shake, controller look speed, invert look.
- Co-op 0.2.2: joined players see spitters wind up, get enemy shots reliably and see Emily's stars curve; the second boss keeps at most 8 spitters up.

## Rounds (2026-12-22)
- rounds_extra.gd (main.rounds): swarms (a horn, a banner that says from where, then 20 to 90 small ones; every 4th round is a swarm round), the rules of the omens, warning circles (`zone`) and floor rings you jump over (`wave`) that any attack can use, enemies running down whoever revives a teammate.
- The map never changes during a run: you stay on the one you started on.
- mini_moves.gd: 8 mini bosses (5 new: Bramble King, Bilemother, Deep Maw, Pale Prophet, Dusk Moth), and what bosses do with more heroes: a volley at each hero, more helpers, extra patterns, anger when the fight drags. Health per team size: main.gd BOSS_TEAM_HP / MINI_TEAM_HP.
- Everything that makes a round different is announced on one card with a countdown and only then begins (round_warn.gd, main.warn: `coming`, `next`), then stays listed under the minimap.
- Boss entrance (boss_intro.gd, main.entrance): the host stops the game on every screen, the camera goes to the boss, and all go on together. One a round; jump skips it when everyone has pressed.
- Omens stack (main.gd OMENS, STACK_FROM) and are listed under the minimap; the Cursed shrine puts curses in the same list. Rot Hearts fight back and grow back when nobody holds the circle.
- Whatever comes on top of the round's count (swarm packs, helpers, heart guards, the risen, extra mini bosses) has `pays = false`: no loot, no experience. The ones a swarm round counts pay like any others (main.gd _set_loot).
- Enemies in snapshots are 17 bytes each, in parts that fit a packet (net_world.gd _pack_enemies); in crowds of 60+ the far ones think every 2nd or 3rd tick (enemy.gd _glide).

## No end, and enemies that grow with you (2026-12-24)
- There is no win: rounds go on without end. The Rot King comes last in main.gd BIG_ORDER (rounds 35, 70...); `king_fell` pays meta.gd KING_SPORES the first time in a run.
- threat.gd is the answer to strong builds. `power` and `tough` sum up what a hero has gained, `normal_power` and `normal_tough` say what is usual by that round (from whole bot runs, tools/balance). Enemy health follows the team average (`hp_scale`), damage taken follows the hero's own toughness (`bite`), heroes behind the team hit harder (`lend`), and `blow` caps what one hit can take from an ordinary enemy or elite. A new upgrade that adds damage or toughness must be counted in there.
- How hard and how many (2026-12-27): `heat` turns a rating (power next to normal) into a step, 0 normal, 1 broken; `team` sums a team up and adds EACH_BROKEN for every broken hero after the first. `struck` (damage), `count_scale`, `pace_scale` and `crowd_scale` (main.gd) follow it, and ease off below 0.8.
- Ids: the Matriarch ("boss"), the Warden ("boss2"), the Lantern Keeper ("boss3").
- boss_tricks.gd is the brain of the Keeper and the King. At two points of their health they hide (enemy.gd `veiled`, sent to co-op friends as a bit) and nothing hurts them until their lanterns (soul_lantern.gd) are broken; then they are stunned.
- boss_arts.gd: the heavy attacks of all four (sweep, lances, cross, leap, combo) and the stance break. The host decides; beams (boss_beam.gd) and poses (meshy_rig.gd POSES) are "rounds" events that every screen plays itself.
- enemy.gd `_armour`: only so much of a boss's health can go in a second (PACE), more while it is spent or on its knees. Bodies: tools/blender/boss_bodies.py, walked by meshy_rig.gd.
- Calmer screen: numbers only for critical and big hits (enemy.gd BIG_HIT), two omens at most (STACK_FROM), a quarter of the enemies with a buff at most (BUFFED_MAX), 20 upgrades instead of 26.
- New between runs (meta.gd, main.gd `_start_gifts`): Heirloom, Little friend, Stubborn heart, Packed bag, Loaded dice, Old customer. Solo only, like the rest.

## Ready up, combos, harder fights (2026-12-26)
- Between rounds R or Enter (controller: hold the right stick in) says you're ready (main.gd `press_ready`, `ready_for`, `_check_ready`; Player.ready_up is in the snapshots). Everyone ready: the round starts, after a count of 3 in co-op.
- Card texts are "big line\nsmall line" (hud.gd draws the first one large). combo_look.gd marks combos: the ribbon on a card that finishes one, the hint on one that starts one, and the "you need" row.
- The sporeling (wares.gd `w_hire`) is an upgrade card with a small chance of its own (main.gd `_three`, FRIEND_CHANCE). meta.gd GONE pays back upgrades that were taken out.
- Altar prices: main.gd SHOP_PRICES, counted per hero (Player.draughts, vials).
- The Starcap is the hero with the id "emily" (the name changed, the id stays for saves and co-op).
- threat.gd `mob_bite`: a swarm's bite takes at least a share of a sturdy hero's health, more with every small one within 4.5 m.
- round_events.gd: Rising rot and Rockfall from round 7, GAP 3. The rot reaches the ground after about 7 s. Rockfall: DROP_EVERY, four rocks a volley for each hero in the open, aimed at where the hero will be when they land (ROCK_WARN); ROCK_AGAIN keeps two from hitting at once. map_finds.gd `scatter` picks the stepping stones (PADS) for one rot; the host sends their places. ledge.gd STEPS and CHAIN are the caps up to a ledge: rises stay under 2.6 m, gaps under about 6 m, or the Bulwark cannot make them.
- mini_moves.gd and enemy.gd: a hero who stays within 3 m of one spot is hit there. Swarm numbers: rounds_extra.gd SWARM_*. Pouches: spore_pouch.gd. tools/balance/stand.gd measures what each boss does to a hero who only stands there.
- shaders/xray_seen.gdshader marks where the hero is in plain sight, so the silhouette behind scenery (xray.gdshader) never shows through the hero's own body.
- scenery.gd: solid models have a second collision made from their own surface that only heroes touch; walls fade into the live sky colour (shaders/sky_veil.gdshader).
- settings.gd HUD_UNIT: the HUD's old 80% is its 100% now. The Tab board is not scaled with it.

## Bosses, bodies and Steam groundwork (2026-12-26)
- Spore Matriarch and Rot King: made by tools/blender/boss_matriarch.py and boss_king.py with boss_flesh.py; skeleton, walk, springs and clips in boss_rig.gd, their own moves in boss_motion_matriarch.gd and boss_motion_king.gd. shaders/boss_skin.gdshader draws skin, cracked crust, metal and cloth; `wrath` (from health) opens the cracks and breaks the armour. Its materials: 0 skin, 1 crust, 2 metal, 3 cloth, 4 brood sac, 5 gill veil; `lava_a` and `lava_b` set each boss's glow. In enemy_skins.gd they are "@boss:" models.
- Crystal Warden and Lantern Keeper: tools/blender/boss_warden.py, boss_keeper.py (boss_carve.py, boss_bits.py); boss_motion.gd with boss_motion_warden.gd and boss_motion_keeper.gd; crystal_fx.gd draws their effects.
- What each boss does and when: boss_arts.gd and boss_tricks.gd.
- Pack Leader (variant "alpha"): pack_leader.gd (his fight), beast_rig.gd (how he moves), tools/blender/pack_leader.py. The other mini bosses' bodies: mini_bodies.py.
- Enemies with a skeleton and clips of their own are "@rig:" models in enemy_skins.gd.
- binds.gd owns every input action; write prompts with `BINDS.label("action")`. osk.gd is the keyboard on screen, first_tips.gd the first-run tips, credits.gd the credits: anything new from someone else needs a line there.
- New warning shaders take their colour from the global `warn_hot` (Settings > Comfort).
- `player.hurt(amount, from, who)`: give `who` when no enemy is passed, for the end screen's "what got you".
- mesh_store.gd keeps the model shapes the map building needs in a file (`user://mesh_store.bin`, and `mesh_store.bin` that the release build makes with tools/mesh_store.gd): asking the graphics card for them was a third of the loading time. New meshes made in code: `Gfx.STORE.made(surface_tool)` or `know(mesh, arrays)`. Arrays it hands out are shared: duplicate them before changing one.
- early.gd starts reading files before the game's code is loaded (save_migrate.gd calls it). quality_watch.gd lowers the quality in the first rounds when the graphics card can't keep up.
- cavern_cards.gd: the cavern upgrades and their combos. rotling.gd: what a downed hero plays in co-op. feats.gd, feats_page.gd: feats; spare_cards.gd: the cards they open; depth.gd: harder runs after the Rot King.
- loading.gd draws the loading screen (the logo's mushroom filling up) while main.gd `_ready` builds the cave, straight to the screen without nodes. scenery.gd `build` tells it how far it is.
- crowd.gd BUDGET limits how much enemy animation runs in one frame; the rest go first in the next. minimap.gd: draw dots with `_dot()`, not `draw_circle`. Keep see-through materials in a static variable, or their shader is compiled again.
- tools/balance/run.gd: `LEVEL=36 FROM=30 TO=30` starts the bots ahead.
- net_world.gd `_owes`: the host writes down every pick it offers a joined player until the choice arrives, and offers the open ones again after a reconnect.

## Scoreboard and the dervish (2026-12-24)
- The Tab board is a scoreboard: tab_board.gd sorts the heroes and hands out places, grades and titles (`_judge`, `_titles`), hero_card.gd draws one hero. The numbers live in player.gd ("How they're doing"): the host counts them and sends them with the hero (net_world.gd FAST). Hits by a hero go through `Player.deal`, which counts only health really taken.
- In co-op the end screen has a SCOREBOARD button (run_end.gd `to_board`, tab_board.gd `pin`).
- dervish_moves.gd builds and moves the Spore dervish from five parts (tools/blender/c_items.py); its whirl starts from `_play_attack`, so joined screens see it too.

## Team board, merchant and heights (2026-12-22)
- Hold Tab (controller: Back) for the team board (tab_board.gd): everyone's hero, level, kills, coins, main numbers and every upgrade taken. Give a teammate 10, 50 or all your coins: click, or R picks who and 1 / 2 / 3 gives (controller: RB, then A / X / Y). The host checks every gift (main.give_for).
- The merchant comes only after boss and mini boss rounds (every 5th) and sells no healing: 4 of the 10 wares in wares.gd per visit, the same four for everyone, each with a limit per run. The hired sporeling is hireling.gd.
- Shops, doors, gates, circles, chests and relics ask that you stand on their level (main.same_level, pickup.gd _reaches), so the tunnels underneath no longer set them off.
- The Gloweye spores are gone; nights are a little brighter instead (prototypes.gd NIGHT_AMB, NIGHT_KEY).

## Heroes: Shift and Ctrl moves, Emily's wand (2026-12-22)
- Shift (B) and Ctrl or C (RB) are two different moves per hero (they replaced the slide and the air dash): names, texts and cooldowns in heroes.gd ROSTER, the rest in hero_moves.gd, list in HEROES.md. Real cooldowns (5-8 s and 9-12 s, Swift boots at most -35%), no stamina; Q, Shift and Ctrl have the same kind of HUD slot (ability_slot.gd: icon, countdown, flash when ready, shake when pressed too early). The hero's own screen moves it; damage, shoves and "can't be hurt" run on the host.
- Emily's arm points her wand at the target (arm_aim.gd) and her bolts, Starfall and Moon ward leave from its tip, on every screen. The first bolt waits about a tenth of a second for the arm.

## Map models: altar tower and tunnels (2026-12-22)
`map_kit.gd` puts Blender models (`models/altar`) over the shapes the map code makes. The old boxes and cylinders are still built first: they set the collision and use the shared random numbers, so co-op maps stay the same. A missing model leaves the old shape. To change a model edit `tools/blender/b_altar.py` and run `blender -b -P tools/blender/b_altar.py`, then import. Keep LODs off in the `.import` file (merging would shave the bevels off).
- `tools/blender/b_tunnel.py` makes `models/tunnel/Tunnel.glb` (2026-12-22): pit props, rubble, stalactites and roots in the tunnels. No collision, placed by a hash of the cell, never the map dice.

## Enemies (2026-12-22)
- Every ground enemy, bosses too, climbs to a hero standing on something (climb.gd): up the wall, over the lip, or a leap when there is nothing to climb, and slides down after you. They also go over things when the way round is much longer.
- Ranged kinds (enemy_ranged.gd; first round, share and most at once: main.gd RANGED): thorn marksman, spore mortar, spore dervish, spit moth. Shamans throw a slow homing curse and put a rot circle under you.
- Modifiers show as a glow on the body (enemy.gd AFFIXES, shaders/mod_glow.gdshader) and any enemy can carry one from round 4 (main.gd MOD_*): fast, shielded, volatile, regenerating, vampiric, splitting, frost. Elites start at round 9 and always have one.

## Fungal Caverns models (2026-12-22)
- Models: tools/blender/cavern_kit.py -> models/caverns/*.glb, picked by name in cavern_kit.gd ("_a", "_b" variants
  by where they stand, never by the map's dice). Vertex colours, no textures; UV = glow and tint (shaders/fungus.gdshader).
- Ground and rock: tools/blender/cavern_ground.py, then to_webp.gd -> textures/caverns. shaders/cavern_floor.gdshader lays
  cobbles, soil and old paving; sediment.gdshader uses the broken rock on the walls.
- Four areas (cavern_regions.gd and cavern_regions.gdshaderinc, keep both alike): Old Ruins, Ember Grove, Crystal Garden,
  Glow Marsh, each with its colours and a landmark high on its wall. Looks only.
- Tinted fungi and crystals share one material once merged (Gfx.pack_info: the tint sits in UV2).
- Ledges, caps, springs, puff caps, job marks, ore, vents and the healing pool: `tools/blender/cavern_ring.py` makes `ring.glb`, `ring_models.gd` puts them in (called from `ring_looks.gd`). The caps' tops lie on their collision.
- `rock_skin.gd` draws one soft face over all the cliff pieces round the map; their collision is unchanged.
- Missing files fall back to the old shapes.

## Look of the small things (2026-12-22)
Drops, shots, orbiting blades and orbs, the Rot Heart, the cursed shrine, the ranged enemies' gear and the spore dervish are Blender models: `tools/blender/c_items.py` makes `models/items/Items.glb`, `item_kit.gd` puts them in (one material, `shaders/item.gdshader`; a missing model falls back to the old shapes). Whatever can hurt you has a hot red-orange rim: enemy shots and every warning circle (`shaders/zone.gdshader`). A dashed ring in its own colour is a place to stand in. Heavy effects off also halves sparks and drops the drips behind enemy shots.

## Balance (2026-12-22)

Damage and attack speed upgrades add up instead of multiplying (`player.gd` `add_damage`, `add_rate`), with limits on attack speed, crit, damage reduction, speed and healing from fighting (`RATE_MAX`, `CRIT_MAX`, `TAKEN_MIN`, `SPEED_MAX`, `LEECH_RATE`). Enemy numbers for 1 to 4 heroes are the `TEAM_*`, `BOSS_TEAM_HP` and `MINI_TEAM_HP` tables in `main.gd`; difficulty is one smooth climb per round (`_difficulty`). Loot and experience are paid per round and hero, not per enemy (`_set_loot`). Numbers pass of 2026-12-23: bosses and enemies hit softer, bosses take about 1 to 1.5 minutes, every hero gets 20% health back when a round is cleared (`REST_HEAL`), and Shift and Ctrl also come back slowly under Hollow lungs. The test harness is in `tools/balance`: `many.sh` plays whole runs with bots, `upg.sh` measures every upgrade; both take the project folder as their first argument. Set GODOT and ROTBORN_TMP first. GOON=1 goes on after a wipe (to see late rounds), CURSE=0.5 takes half the cursed shrines, HURT=1 with godot -d lists what hurt the heroes, and a file `balance/stop` in ROTBORN_TMP ends all runs.

## High and low (2026-12-23)
- `ledge.gd`: one ledge a side, 13 m up. Ways up: mushroom steps in each corner, a spring under each ledge. `area_rules.gd`: what the ground does in each of the four areas. `map_finds.gd`: puff caps, ore, blooms. Looks: `ring_looks.gd`.
- `round_events.gd`: rising rot (go up) and rockfall (go down), in turn: round 7, then the next ordinary round five or more later. Warning on the shared card (3.5 s and 9 s). F7 in a testing build starts one. `--seed=N` gives the same map every time.
- `healing_pool.gd`: in the Glow Marsh, 3 health a second for everyone in it, from a store of 50 + 3 a round for each hero that refills every round. It replaced the sealed room and its ward.
- Title screen (2026-12-27): title_stage.gd is what the hero stands on and in (rune stone, mushroom ring, spores, lights); `hop` and `cheer` are its reactions.
- Hero outfits: after `tools/blender/hero_<name>.py`, run `hero_attach.py -- <name>` (trims swing with their cloth) and turn the new PNGs in textures/heroes into .webp: the game takes the .webp first. One hero at a time.
- Loading (2026-12-27): `Gfx.spread` shares map work over all cores (same map as before, seed for seed), warmup.gd starts reading files while the engine starts. `ROTBORN_DEBUG_MAP=1` prints the time of every step.

Signs over things in the world (shrine, hearts, pool, ledge jobs, merchant, friends) are `world_sign.gd` nodes; `sign_layer.gd` draws them on the HUD in the style of `mush_ui.gd`. `hud_prompt.gd` is the "press this here" plate.
The map's crystals: `tools/blender/cavern_crystals.py` makes `models/caverns/crystals.glb` (its mesh colours carry height, distance to the face's edge and a number per face), `shaders/crystal.gdshader` does the rest without a texture. Keep LODs off in its import settings.

`map_rides.gd`: updraft vents and spinning caps, models from `tools/blender/cavern_moves.py`. The host decides when a vent blows ("toy" event "vent"); each screen moves its own heroes.
