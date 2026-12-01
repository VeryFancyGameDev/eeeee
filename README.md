# Ashen Hollow

A third-person souls-like for Android, desktop and gamepad, built in **Godot 4.4**. Native app, no HTML.

## What's in it
- **Combat:** light / heavy attacks with combos, rolling i-frames, stamina, blocking, lock-on, ash flasks, two weapons (longsword + shield, greatsword) swappable at any time, and weapon upgrades at the smith.
- **Enemies:** four skeleton types (minion, warrior, rogue, caster) with different AI and attack animations, plus the two-phase **Hollow Warden** boss.
- **Story and quests:** three NPCs with branching dialogue, a main quest (*The Dying Flame*) with a choice of endings, two side quests (*The Smith's Hammer*, *Rest for the Restless*), a quest log and tracker.
- **Souls-like systems:** bonfires (rest, level up, save), souls dropped as a recoverable stain on death, fog gate, autosave.
- **Controls:** keyboard + mouse, gamepad (Xbox layout), and Android touch controls. Prompts switch automatically.

## Controls
| Action | Keyboard / Mouse | Gamepad | Touch |
|---|---|---|---|
| Move / look | WASD / mouse | Left / right stick | Left side / drag right side |
| Light attack | J or LMB | RB | ATK |
| Heavy attack | K or RMB | RT | HVY |
| Roll | Space | B | ROLL |
| Block | Q or Shift | LB | BLK |
| Lock-on | Tab | R3 | LOCK |
| Ash flask | R | X | FLASK |
| Swap weapon | C | Y | SWAP |
| Interact | E | A | USE |
| Quest log / pause | L / Esc | Back / Start | II |

## Getting the APK
Every push to `main` runs `.github/workflows/build-apk.yml`, which smoke-tests the game headlessly, exports a debug-signed arm64 APK, and publishes it to the **`latest`** release. Open that release on your phone, download `AshenHollow.apk` and sideload it. You can also run the workflow by hand from the Actions tab.

To build locally: install Godot 4.4.1 with Android export templates, set up the Android SDK (Editor Settings -> Export -> Android), then **Project -> Export -> Android**.

## Screenshots
`xvfb-run -a godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility res://tests/shots.tscn` renders the key screens to `/tmp/claude-0/shots`.

## Tests
`godot --headless --path . res://tests/smoke.tscn` boots the game and plays through movement, combat, dialogue, quests, death/stain, bonfire, boss and endings.

## Credits (all CC0 unless noted)
- Characters, animations, dungeon pieces and weapons: **KayKit** by Kay Lousberg ([Adventurers](https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0), [Skeletons](https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Skeletons-1.0), [Dungeon Remastered](https://github.com/KayKit-Game-Assets/KayKit-Dungeon-Remastered-1.0)).
- Sound effects: **Kenney** Impact Sounds and RPG Audio.
- Fonts: **Cinzel** (titles) and **EB Garamond** (body), both SIL Open Font License, see `assets/licenses`.

The repository previously held an old Ultraviolet proxy fork; that code is still in the git history.

## Realistic character set (v2)

Player (Paladin), Hollow Knights, Hollow Skeletons/Stalkers, the Sorcerer and the boss (Warrok) are Mixamo-rigged
character models; sword-combat, locomotion and boss animations come from Mixamo/Synty-rig clips. They were collected
from public GitHub repos (Azr1ael/Untitled-SoulsBorne-Game, koenigmm/UnityThirdPersonSandbox, DouglasPotesta/RE6_CombatSystem,
Ivet1/Souls-like, WSSSDC/DungeonSouls, S-N-D-R/UnityMixamoLibrary) and retargeted onto each skeleton at build time with
`tools/retarget.gd` (output in `assets/real/lib`). **Mixamo assets are © Adobe and licensed for use in games, not
redistribution as standalone assets** — replace them before commercial release. Stone surfaces use ambientCG PBR
textures (CC0) triplanar-mapped over the KayKit dungeon geometry (CC0).

## v3: PC build, cutscenes and new mechanics

- **PC:** `AshenHollow-Windows.zip` / `AshenHollow-Linux.zip` in the Releases page (keyboard + mouse or any gamepad; F11 toggles fullscreen).
- **Cutscenes:** letterboxed camera sequences for the intro, the Warden's awakening, his defeat and the ending (hold E / A to skip).
- **Elden Ring-style:** FP + Ash of War leap (F / LT), critical hits on staggered foes, backstabs, poise-breaking.
- **Genshin-style:** gather herbs, mushrooms and peppers, collect drops, cook dishes at a bonfire with a timing mini-game (perfect = two servings), eat on the go with C / Y.
- **BotW / TotK-style:** Stasis (G / D-Pad Up) freezes a foe and stores your hits for a burst; Fuse materials onto your sword; Flurry Rush (perfect dodge) slows time for fast, free combos.
