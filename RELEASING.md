# Releasing Rotborn

Players install Rotborn once through the **itch.io app** and get every new version
automatically. You never send zips around: you tag a version, GitHub builds it.

```
you tag v0.2.0  ->  GitHub Actions builds Windows + Linux  ->  GitHub Release (zips)
                                                         ->  itch.io (the itch app updates players)
```

## One-time setup (about 10 minutes)

1. **itch.io page.** Sign in at itch.io, then Dashboard > Create new project.
   - Title: Rotborn. Kind of project: Downloadable.
   - Leave the upload empty: the build uploads itself.
   - Visibility: **Restricted** (only people you invite can see it) or **Draft** while testing.
     Save. The page's address is `https://YOURNAME.itch.io/rotborn`, so the game id is
     `YOURNAME/rotborn`.
2. **API key.** itch.io > Settings > API keys > Generate new API key. Copy it.
3. **Give GitHub the key** (the repo on GitHub > Settings > Secrets and variables > Actions):
   - Secrets tab > New repository secret: name `BUTLER_API_KEY`, value: the key.
   - Variables tab > New repository variable: name `ITCH_GAME`, value: `YOURNAME/rotborn`.
4. **Invite testers** (Restricted pages): the page's Edit > Access > add their itch usernames,
   or make a download key under Distribute > Download keys.

## Releasing a version

```bash
git tag v0.2.0
git push origin v0.2.0
```

Watch it on GitHub > Actions > Release (about 5 to 10 minutes). When it's green:
- GitHub > Releases has `Rotborn-0.2.0-windows.zip` and `-linux.zip`.
- itch.io has the new build on the `windows` and `linux` channels, and the itch app updates
  everyone who installed it.
- The title screen shows the version in the bottom-right corner (a build from the editor shows
  "dev build").

Tag numbers only go up: v0.1.0, v0.1.1, v0.2.0 ... A test build without releasing: Actions >
Release > Run workflow (the zips appear under the run's Artifacts).

## For players

1. Install the itch app: https://itch.io/app
2. Open the Rotborn page link you were sent (sign in with the account that was invited) and
   press Install in the app.
3. Play from the app. New versions install by themselves when the app is open.

Windows may say "Windows protected your PC" the first time (the game isn't code-signed):
More info > Run anyway. For online co-op, allow Rotborn through the firewall when asked.

## Building by hand

Needs Godot 4.8 and its export templates (Editor > Manage Export Templates > Download).

```bash
godot --headless --path . --export-release "Windows Desktop" build/windows/Rotborn.exe
godot --headless --path . --export-release "Linux" build/linux/Rotborn.x86_64
```
