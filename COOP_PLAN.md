# Online co-op plan

Written 2026-12-19. This is a plan only: nothing in the game has been changed for multiplayer yet.

## Goal

2 to 4 players in the same run, over the internet or a home network, using Godot's built-in
multiplayer (no new engine). One player hosts and the others join. Everyone fights the same
rounds on the same map; the run ends when the whole team is down.

## Decisions to make before starting

These change how much work it is. A suggested answer is given for each.

| Question | Options | Suggested |
|---|---|---|
| How do friends join? | Type the host's IP address / Steam friends invite / a relay service | **IP first.** It's free and built in. Note the host may have to open a port on their router (UDP 7000). Steam can come later through the GodotSteam add-on. |
| Max players | 2 / 4 | **4**, but test with 2 first. |
| What does a level-up or shop do to the others? | Pause everyone / don't pause, just the picker's screen | **Don't pause.** The picker gets 3 seconds of invulnerability and the cards open on their screen only. Pausing a 4-player game every level-up would be miserable. |
| Coins | Shared team purse / each player their own | **Each their own.** Every pickup goes to whoever grabs it. Unlocks (upper ring, sealed room) are paid by whoever presses E. |
| XP and levels | Shared / each their own | **Each their own**, but kills give XP to everyone within 25 m so a support player isn't left behind. |
| When a player dies | Out until the next round / teammates revive them / out for good | **Revive.** A teammate stands on the downed player for 3 seconds. Anyone still down when a round clears gets back up at half health. |
| Enemy count and health | Same as solo / scaled by player count | **Scaled.** About x1.6 enemies and x1.3 health with 2 players, x2.6 and x1.6 with 4. Numbers to tune in playtest. |
| Meta progress (spores, heroes, high scores) | Earned by everyone / host only | **Everyone** earns into their own save, as now. High scores get a separate co-op table. |

## How it will work

- **The host's game is the real one.** The host's computer runs the enemies, rounds, drops,
  damage and day/night. The other players' games show what the host sends them.
- **Each player moves their own hero.** Movement, camera and jumping run on that player's own
  computer, so it feels instant. Their position is sent to everyone else a few times a second
  and smoothed out on arrival.
- **Attacks are already automatic.** Heroes shoot at the nearest enemy on their own, so the only
  combat inputs to send are "use ability" and "slide/dash". Shots are fired on the host and shown
  everywhere.
- **The map is the same for everyone.** The host picks a random number (a seed) and sends it.
  Every computer builds the map from that same number, so the map itself never has to be sent.

## What has to change in the code

The game is about 11,600 lines of GDScript. Almost every part assumes exactly one player.

### Step 1: from "the player" to "the players" (the biggest step) — DONE 2026-12-19

Done, with no networking. What changed:

- `main.gd` keeps `players` (every hero) next to `player` (yours: camera, HUD, prompts, shop).
  `_add_hero` makes a hero; `_on_hero_down` ends the run only when every hero is down; anyone
  down gets back up at half health when the round is cleared. Enemy count and health scale with
  the number of heroes (`TEAM_COUNT`, `TEAM_GAP`, `TEAM_DMG`: more enemies, faster spawns, harder hits; not more health). The ring's free unlock counts the whole team's kills.
- `player.gd`: `is_local`, and the input fields `move_input`, `want_jump`, `want_slide`,
  `want_ability`. Your hero fills them from the keyboard/mouse/controller; another hero is
  driven by whoever fills them (a test bot now, the network in step 3). Only your hero owns
  the camera; teammates' personal sounds are left out and the rest is quieter. `revive()`,
  and helpers `Player.all_heroes / living / nearest_living / hero_rids`.
- Heroes are on their own physics layer (`Player.HERO_LAYER`, layer 5): teammates pass through
  each other and don't block each other's shots or camera; enemies still collide with them.
- `enemy.gd`: chases the nearest living hero (looks again every 2 s or when its target goes down);
  the kill, its on-kill upgrades and its drop luck go to whoever landed the last hit
  (`last_hit_by`); bloater bursts hurt every hero close enough.
- `projectile.gd`: enemy shots hit any hero they reach. `pickup.gd`: drops fly to the nearest
  living hero; soul orbs also count for teammates within 25 m. `sanctum.gd`: the room shelters
  and heals every hero inside, and a boss round puts every hero out. `fx.gd`: no slow-motion
  hit-stop when there's more than one hero.
- (Updated by step 2.) Teammates' level-ups and chests are picked at random for now (`_auto_pick`); step 2 shows them
  the cards instead. Your own menus still pause the game (step 2 changes that).

**Testing it:** start the game with test bots (1 to 3), computer-controlled teammates
(`player_bot.gd`) that follow you, back away from enemies, jump when stuck and use their ability
on crowds. From a terminal:

    & "C:\path\to\Godot_v4.8-stable_win64.exe" --path "C:\path\to\rotborn" -- --bots=1

or in the editor: Project > Project Settings > Editor > Run > Main Run Args: `-- --bots=1`.
Without `--bots` the game plays exactly as before.

The original plan for this step:

- `main.gd` has a single `player` variable, used about 130 times. It needs a list of players,
  plus a "local player" for the camera, HUD and prompts.
- Enemies (`enemy.gd`) have one `target` set at spawn. Each enemy should pick the nearest
  living player and switch now and then (every 2 seconds, or when its target goes down).
- Kill credit (`Enemy.die`): kills, bosses and `on_kill` effects go to whoever landed the last hit
  instead of the one target. Damage needs to remember who dealt it (`take_damage` gets an attacker).
- Pickups (`pickup.gd`) fly to and are collected by the nearest player in range, not a fixed one.
- Enemy shots (`projectile.gd`) check hits against every player, not `player_ref` or the first
  node in the "player" group.
- The sealed room (`sanctum.gd`): "is the player inside" becomes "is anyone inside", the healing
  ward heals everyone inside, and the doors charge whoever pays.
- The upper ring (`ledge.gd`) and enemy pathing up the ramps: the "player is up on the ring"
  check becomes per-target.
- Weather (`weather.gd`) and the HUD (`hud.gd`) follow the local player only.
- Hound-round chests spawn in front of whoever got the last kill (or the middle of the team).
- `Fx.hitstop` slows the whole engine (`Engine.time_scale`). It must stay off in co-op, or become
  a camera-only effect for the local player.

### Step 2: pausing and menus — DONE 2026-12-19

Done. What changed:

- `main.can_pause()`: alone (one hero) menus pause the game exactly as before. With teammates
  nothing pauses: level-up, milestone, chest, relic, spore-pouch and altar cards and the pause
  menu (`menus.gd open_pause`) open over a running game. The cards say "The fight goes on while
  you choose!" and the pause menu says the game keeps going.
- While any menu is open in co-op your hero stands still (`Player.input_blocked`, so keys like
  Space and 1-3 only go to the menu) but keeps auto-attacking. An upgrade pick keeps you safe for
  its first 4 seconds (`MENU_GRACE`; not the shop or the pause menu).
- Upgrade lists are built per hero (`_upgrade_pool(p)`, `_milestone_pool(p)`, `_epic_pool(p)`;
  every upgrade function takes the hero). Picks go by name: `_roll_names(kind, p)` gives three
  names, `_apply_pick(p, kind, name)` applies one. That's all the network needs to carry in step
  3: the host rolls three names for a player, sends them, and applies the name that comes back.
  Bots use the same path (`_auto_pick`). The old trick of swapping `player` for a bot's pick is gone.
- E (interact) does nothing while the pause menu is open.

The original plan for this step:

- Pausing the game (`get_tree().paused`) must not happen in co-op. The pause menu becomes a
  menu over a running game.
- Level-up, milestone, chest, relic and shop cards (`_show_menu` in `main.gd`) open for that
  player only, without pausing, with a short invulnerability window.
- Upgrade choices are rolled on the host and sent to the picker; the pick is sent back, and the
  host applies it to that player's hero.

### Step 3: the network layer — DONE 2026-12-19

Built differently from the first idea: no `MultiplayerSpawner` / `MultiplayerSynchronizer`.
The host sends one packed snapshot of the run instead, which keeps the 80-enemy crowd cheap and
every message in two files.

- `net.gd` (autoload `Net`): host, join by address, port 7000 (UDP). Carries snapshots, events
  (host to players) and requests (player to host). Command line: `-- --host` (add
  `--bind=127.0.0.1` to stay off the network) and `-- --join=ADDRESS`; `--port=N` changes the port.
- `net_world.gd` (one per run under main.gd): what the messages mean.
- Same map everywhere: the host sends its map seed when someone joins; `main._build_map()` seeds
  the dice before building the map (and each new map adds its number). Checked: both sides build
  identical maps, also after a map change.
- Heroes: each player moves their own hero (no input lag) and sends its position 20 times a
  second. The host runs every hero's attacks, abilities, upgrades, health, coins and XP. The
  ability key on a joined screen asks the host (the Huntress dash also moves you at once).
  Fall damage is reported to the host.
- Snapshots, host to everyone, 15 a second: round, clock, day/night, the sanctum and ring state,
  every hero (position, pose, attack count, stats), every enemy (position, facing, health, attack
  count), every drop and spore pouch. Joined screens show copies that glide between updates.
- Events: banners, sounds (the owner hears their own hero's personal sounds), bursts, damage
  numbers, slashes, shots (copies that hurt nothing), enemy deaths (the corpse falls), music
  mood, weather, the ring opening, the next map, camera shake, game over, and "you're down".
- Cards: the host offers a joined player's level-up / chest / relic / pouch pick on their screen;
  they choose and the name comes back (`_apply_pick`). Their hero is safe for 4 s, as yours is.
  Rerolls and altar purchases are sent to the host, which takes the coins.
- E (interact) on a joined screen goes to the host, which does it for that hero (sanctum door,
  spore pouch, ring gate). The altar shop opens on the joined screen; only purchases are sent.
- Join mid-run: allowed. Leaving: their hero is removed. If the host leaves, everyone goes back
  to the title with a message. The host going back to the title stops hosting.
- Game over: each player gets their own end screen and keeps their own scores and spores. The
  host starts the next run (Play again) and everyone still connected loads into it.
- Title screen: "Play together (online)" with Host a game, an address box and Join.

Not done yet (step 4/5): a lobby to wait in before the run starts, names over heroes, a
teammate list on the HUD, and tuning over a real internet connection. Snapshots with many
enemies and drops are over one network packet (Godot warns once); fine on a home network,
worth trimming for internet play.

### Step 4: lobby and screens

- Title screen: "Host game" and "Join game" next to "Play". Join asks for an address.
- A lobby: who is connected, which hero each player picked, the host picks the map look and
  presses Start.
- In-game: teammates' names and health bars on the HUD, a marker over teammates who are off
  screen or down, and the revive prompt.
- End-of-run screen shows each player's kills, level and damage.

### Step 5: balance and testing

- Enemy count and health scaling by player count (see the table above).
- Test with two copies of the game on one PC first (Godot can launch several instances from the
  editor: Debug > Customize Run Instances), then two PCs on the same network, then over the internet.
- Check that a joining player with slower hardware still keeps up (the map build takes a few seconds).

## Rough size

| Step | Size |
|---|---|
| 1. Several players in one game | Large. Touches most game scripts. **Done.** |
| 2. No pausing; per-player menus | Medium. **Done.** |
| 3. Network layer and syncing | Large |
| 4. Lobby and co-op screens | Medium |
| 5. Balance and testing | Medium, ongoing |

Step 1 is worth doing even before deciding on online play: it also makes couch co-op (two
players on one screen, split view) possible, and it shakes out most of the single-player
assumptions.

## Risks

- **Enemy count.** 80 enemies plus projectiles is a lot to send. If it stutters, send enemy
  positions less often and only for enemies near each player.
- **Meshy enemy models and animations** are heavy; every client already loads them, so this is
  about memory, not the network.
- **Home router setup.** Joining by IP needs the host to forward a port. If that turns out to be
  a wall for your friends, Steam networking (GodotSteam) or a relay service avoids it.
- **Saves.** Each player's spores, hero unlocks and high scores stay on their own computer. That
  means a player could edit their save to cheat; fine for co-op with friends, not for public matchmaking.
