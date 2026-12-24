# Hexbound

Witches. Warlocks. One very bad night. A 3D action game for Android phones.

[![Download Hexbound for Android](docs/download-button.svg)](https://github.com/eqtitan/hexbound/raw/download/Hexbound.apk)

![The Hexbound title screen: a witch with a crystal staff, and the Hollow Warlock behind her](docs/title.jpg)

## How to install

1. Open this page **on your Android phone** and tap the button above.
2. When the download finishes, tap **Hexbound.apk** in the notification, or find
   it in your Downloads folder.
3. If Android says your browser isn't allowed to install apps, tap **Settings**,
   turn on **Allow from this source**, and go back.
4. Tap **Install**, then **Open**.

Android may warn you because the game doesn't come from the Play Store. Only
install it if you downloaded it from this page.

**To update**, tap the button again and install the new version over the old one.
Don't uninstall first, because that erases your saved game.

**You need** a 64-bit phone with Android 7 or newer and about 200 MB free. A
recent phone is best. It doesn't run on iPhones.

This is an early test version, so expect rough edges.

The people whose work is in the game are thanked in [CREDITS.md](CREDITS.md).

---

# About the code

Built in **Godot 4.8**. Art direction: **Neon Arcane** (scanned materials, glowing
runes, deep violet night). Signing keys are never stored in this repo.

## Step 1: the 1-hour build (playable sandbox)

- Third-person witch: run, jump, dodge roll (brief invulnerability)
- Follow camera with collision (mouse or right-side touch drag)
- Firebolt spell with mana cost, mana regen and mobile-friendly auto-aim
- Training dummies with HP, damage numbers, knockdown and respawn
- Touch controls (floating joystick, Cast / Jump / Dodge) for Android
- Placeholder art made from primitives in the Neon Arcane palette

## 5-hour build: the first real fight

- Imps that chase the witch and claw her up close. They swell and their eyes
  flash before each strike, so you can dodge.
- The witch can be hurt, fall, and try again from a game-over screen
- Frost Nova (R key or Nova button): hurts and slows every imp around you,
  5 second cooldown shown on the button
- Endless waves that grow bigger and faster, with a wave counter and score
  (10 per imp, 50 bonus per cleared wave)
- Imps sometimes drop pink health orbs
- Pause menu (Esc or P, or the II button on phones): Resume, Restart, Quit
- Simple sound effects generated in code (no audio files yet)

## 10-hour build (v0.2.0): Moonfall Hollow

- Stylized toon-shaded models built in code: the witch (hat, robe, staff),
  winged imps, stone brutes and the Hollow Warlock, with outlines, glow and
  simple procedural animation (run, cast, wing flaps, slams)
- One full level in three areas, walled by trees and crystals:
  1. **The Glade**: two waves of imps
  2. **The Broken Circle**: imps plus **Brutes** (slow, tough, a red warning
     circle shows where their ground slam lands)
  3. **The Hollow**: boss fight with the **Hollow Warlock** (3 phases: orb
     volleys, then summoned imps, then erupting rune circles; he blinks away
     if you get close)
- Glowing barriers block the path north until an area is cleared
- Checkpoints: falling sends you back to the last cleared area, not the start
- **Hex Chain** (T or C key, Chain button): lightning that jumps between up to
  4 enemies, 8 second cooldown; it keeps your mana if nothing is in range
- HUD: objective line, boss health bar with phase, cooldown pies on Nova and
  Chain, victory screen with score, time and best time

## 100-hour build, part 1 (v0.3.0): foundation

- Title screen: Continue (shows your witch level and where you are),
  New game (asks before erasing a save), Settings, Quit
- Save file (`user://save.json`): checkpoint, witch level, XP, spell ranks,
  best time and settings. Saves at checkpoints, level ups, menu changes and
  when the phone sends the app to the background
- XP from every kill. Each level: +10 max HP, +5 max mana, full heal and a
  skill point
- Spellbook (pause menu): spend points on Firebolt, Frost Nova and Hex Chain,
  up to rank 5 each
- Settings: master and effects volume, camera speed, touch button size,
  graphics quality (Low / Medium / High)
- Android back button closes panels, pauses, and quits from the title

## 100-hour build, part 2 (v0.4.0): loot and gear

- Four gear slots: hat (mana), robe (health), staff (spell power), charm (any)
- Four rarities: Common, Magic (cyan), Rare (pink), Legendary (orange); more
  stats the rarer it is, bigger numbers at higher item levels
- Stats: spell power, max health, max mana, mana regen, cooldowns (capped at
  -40%), move speed (capped at +35%)
- Enemies drop gold and sometimes gear (imps 12%, brutes 45%); the boss always
  drops a rare-or-better piece plus a second roll. Rare drops have light pillars
- Drops pop out, float, and drift to the witch when she is close
- Gear screen (pause menu): wearing / 24-slot bag / details with a comparison,
  Equip, Take off, Salvage for gold, Salvage weaker items
- Worn gear tints the witch's staff gem, hat band and robe trim

## 100-hour build, part 3 (v0.5.0): Hexhaven and two new regions

- **Hexhaven**, the village hub (Continue and New game start here): fountain,
  cottages, training dummies, Mirelle's shop and three region portals
- Walk up to the shop or a portal and tap the button that appears (G or Enter
  on desktop)
- **Mirelle's Curios**: 6 items for sale; restocks after every boss win, or pay
  to restock; sell gear with Salvage on the Gear screen
- **Regions** unlock in order: Moonfall Hollow -> Ember Marsh -> Frostspire.
  Each has its own look, layout, enemy colours, area names and boss, keeps its
  own checkpoint, and gets tougher (more health and damage, more XP and gold,
  higher item levels)
- **Ember Marsh**: dead trees and embers; fire wisps (new ranged enemy that
  keeps its distance); boss: the Bog Hag (green fire, more rune pools, summons
  wisps)
- **Frostspire**: snowy pines; ice wisps and frost golems whose hits chill the
  witch (40% slower); boss: the Frost Warlock (chilling orbs and runes,
  summons a golem)
- Death: Try again (checkpoint) or Return to village. Victory: Return to village

## 100-hour build, part 4 (v0.6.0): quests and NPCs

- Hexhaven has three people to talk to. A `!` over someone means a new quest; a `?` means one is ready to hand in.
  - **Elder Morwen** (by the portals) runs the story: one quest per region boss, ending with the Frost Warlock.
  - **Pip** the apprentice gives kill quests (imps, brutes, wisps, wear a Rare item), then endless village bounties.
  - **Mirelle** (at her stall) wants Moonpetals and pays in healing tonics. Talk to her, then "Browse wares" for the shop.
- **Moonpetals**: six glowing flowers grow in every region and regrow each visit.
- **Healing tonics**: heal 45% HP. Touch button "Tonic", or H / 1 on a keyboard. They refill in Hexhaven.
- Quest tracker under the objective, toasts as kills count up, and a **Quests** page in the pause menu.
- 171 automated checks.

## 100-hour build, part 5 (v0.7.0): music and polish

- A soundtrack: title, Hexhaven, one theme per region and a boss theme, with crossfades. Made in code (`tools/musicgen.py`) and saved as OGG in `music/`.
- Fades between scenes, button click sounds, phone vibration when hit (Settings > Vibration), a Music volume slider.
- New Neon Arcane app icon and boot splash (`art/`, drawn by `tools/make_icons.py`).
- 185 automated checks.

## Run it

1. Godot 4.8 is in `..\Godot\Godot_v4.8-stable_win64.exe` (or get it from https://godotengine.org/download)
2. Open Godot, click **Import**, pick this folder's `project.godot`.
3. Press **F5** (Run).

Desktop controls: WASD move, click to capture the mouse then move it to look,
left click or F to cast, R for Frost Nova, T or C for Hex Chain, Space to jump, Shift to dodge,
Esc or P to pause.

To try the phone controls on PC: run with the `--touch-ui` user argument
(Project > Project Settings > Editor > Run > Main Run Args: `-- --touch-ui`),
and turn on *Emulate Touch From Mouse* under Input Devices > Pointing.

## Tests

    godot --headless --path . -s res://tests/smoke_test.gd

## Layout

- `main.tscn` / `scripts/main.gd`: builds the world, input map and HUD
- `scripts/player.gd`: witch movement, camera, spells
- `scripts/firebolt.gd`: projectile
- `scripts/models.gd`: code-built toon models (witch, imp, brute, warlock)
- `scripts/enemy.gd`: imp enemy AI (base class for other enemies)
- `scripts/brute.gd`: brute enemy with ground slam
- `scripts/warlock.gd`: the Hollow Warlock boss
- `scripts/enemy_bolt.gd`, `scripts/rune_circle.gd`: boss attacks
- `title.tscn` / `scripts/title.gd`: title screen (the main scene)
- `scripts/game_state.gd`: save file, XP, levels, spell ranks, settings (autoload `GameState`)
- `scripts/ui.gd`: shared menu widgets
- `scripts/loot.gd`: item generation, names, stats (class `Loot`)
- `scripts/loot_drop.gd`: gold and gear pickups (class `LootDrop`)
- `scripts/gear_menu.gd`: the gear screen
- `scripts/regions.gd`: region data (class `Regions`)
- `village.tscn` / `scripts/village.gd`: Hexhaven hub
- `scripts/shop_menu.gd`: Mirelle's shop
- `scripts/caster.gd`: wisp (ranged enemy)
- `scripts/settings_menu.gd`, `scripts/spellbook.gd`: menu panels
- `scripts/health_orb.gd`: health pickup
- `scripts/sfx.gd`: procedural sound effects (autoload `Sfx`)
- `scripts/dummy.gd`: training dummy (not used in the level now)
- `scripts/quests.gd`: NPCs and quest definitions (class `Quests`)
- `scripts/dialog_box.gd`, `scripts/quest_log.gd`: talking and the quest log
- `scripts/petal.gd`: Moonpetal pickup
- `scripts/music.gd`, `scripts/fade.gd`: music player and scene fades (autoloads `Music`, `Fade`)
- `scripts/hud.gd`: bars, objective, boss bar, menus and touch controls

## v0.8.0: the high-end look

- New animated models: the witch, imps, stone golems and the Hollow Warlock,
  with skeletons and motion clips instead of code-moved primitives
- Scanned materials (leather, metal, cloth, stone, bark, moss, snow) on
  everything, a new sky with a large moon, back-lit night lighting and fog
- Spells rebuilt: summoning circles, ice spikes, branching lightning, impact
  light, camera shake and a short hit pause on kills
- Forest, hills, cliffs, ruins, braziers and crystals in all three regions,
  a new Hexhaven and a new title scene
- `scripts/kit.gd` holds the materials, `world.gd` the outdoors, `fx.gd` the
  effects, `witch_rig.gd` and `creatures.gd` the characters
- Where every outside asset comes from is in `CREDITS.md`. The Sintel credit
  (also in Settings) must stay in the game.

## v0.8.1: camera, beta menu, stonework fix

- `scripts/camera_rig.gd`: five cameras (Smart, Lock-on, Follow, Overhead, Free), picked with the View button or in Settings > Camera. The Lock button holds one enemy in view. The witch, enemies and camera are drawn at the screen's own rate (`glide.gd`).
- `scripts/beta_menu.gd`: admin menu with cheats, opened with the BETA button (F1 on a PC). It exists only in builds with the `beta` export feature (see `beta.gd`). Export the **Android** preset for testers, also for a closed test on Play, and **Android Play Store** for the public: that preset leaves the menu out of the app.
- `World.column` built its walls inside out, so the fountain basin, pillars, lanterns and braziers were see-through from the front. Fixed, and the village gem now grows out of a rock mound.

## v0.9.0: sounds, menus and villagers

- About 95 new sound effects mixed from recordings (tools/make_sfx.py), placed
  in 3D, with several takes of each common sound and a bed of ambience per place
- Elder Morwen, Pip and Mirelle each have a face, hair, clothes and gestures of
  their own (villager_rig.gd). They blink, look at the witch and move their lips
- Talking cuts to a close-up of the villager
- Every menu and the HUD redrawn: ui.gd and ornate_bar.gd, pictures in ui/,
  painted by tools/ui_art, gear icons rendered by tools/render_icons.gd

## v0.9.1: sliders follow fingers

- Every slider in Settings (volumes, button size, camera distance, drag speed)
  ignored touch, because Godot's slider only follows a mouse and the game keeps
  the two apart. `UI.slider` now handles fingers itself. New sliders must be
  made with it
- `tests/touch_settings.gd` works every setting by touch (needs a window, see
  the top of the file)
