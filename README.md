# Witch

[![Witch APK](https://github.com/maccam912/witch/actions/workflows/android.yml/badge.svg)](https://github.com/maccam912/witch/actions/workflows/android.yml)

![Witch beneath the moonlit town](docs/title.png)

The town fell asleep when its bells went silent. Fly down through seven shifting caverns, wake the bells and confront the Moon Queen. Bring two wands and a flask of water. You can always dig your own way through.

Witch is a landscape Android roguelite built with Godot 4.7.2. The game runs offline. A descent is designed for about 20–40 minutes, with automatic checkpoints for shorter sessions.

## Install on Android

Open the [latest release](https://github.com/maccam912/witch/releases/latest), download the `Witch-<build>.apk` file, and open it on an ARM Android device. Each release includes `SHA256SUMS.txt` for verification. To find a specific build, browse [all releases](https://github.com/maccam912/witch/releases).

![Mossworks with the two thumb controls](docs/run.png)

## Your first descent

- Drag anywhere on the left to move. Push up to fly. Land or swim to refill lift.
- Hold on the right for automatic targeting. Drag to aim. Switch to Molewood to drill through rock with Burrow.
- Follow the small gold star to a bell. Stay inside its glow for three waves. Dawn bells offer healing lights, Cinder bells ignite marked ground and Rain bells release water. Step outside to pause the bell timer.
- Tap the cavern name for the map. Blue squares mark treasure. Spend gold here on healing and new runes. After ringing three bells, head to the red gate.
- Pour water to put yourself out. An empty flask refills on contact with water or acid. Freeze water into a bridge, set oil alight, or electrify a flooded passage. Remember where you’re standing.

![Wand editor and satchel](docs/craft.png)

Tap **Wands**, then tap any two slots to swap them. Read each wand left to right. A star modifies the next spell, even across the end of the row. Try **Trident → Dowsing → Cinder** for three guided fireballs. Both wands recover mana while you play. Free Burrow fits in any empty wand slot.

A gift after each cavern lasts for that run. Stars survive death, retirement and victory. Spend them in **Mastery** for permanent improvements to health, flight, spell damage or mana recovery. You earn a star per bell, one every twelve kills, one per passage into a new cavern and twelve for victory.

![Lady Belladonna guards the gate in the Bloom](docs/boss.png)

## Development

Install Git LFS before cloning. The repository contains the complete pixel art, fonts and audio.

```sh
git lfs install
git clone https://github.com/maccam912/witch.git
cd witch
git lfs pull
export GODOT_BIN=godot
python3 tools/check.py
"$GODOT_BIN" --path .
```

Use WASD or the arrow keys to move, left mouse to aim and cast, F to auto-cast, Q to swap, R to pour, E to edit wands, M for the map, and Escape to pause or go back.

The test runner imports the project, starts the game and runs the combat, terrain and campaign suites. To replay three seeded routes at accelerated speed, use the commands below. The automated player mines directly toward the next goal, fires automatically and chooses rewards instantly. The second route seeks an extra cache before each bell. Both report simulation time with menus excluded.

```sh
"$GODOT_BIN" --headless --script res://tools/playtest.gd
"$GODOT_BIN" --headless --script res://tools/playtest.gd -- --explore 92 6553 78621
```

### Android builds

Install the matching Godot export templates and configure the Android SDK and Java paths in Godot. For a local debug build, run the following from a fresh checkout after importing.

```sh
mkdir -p build
"$GODOT_BIN" --headless --export-debug Android build/Witch-debug.apk
```

[Android CI](.github/workflows/android.yml) builds every commit introduced by a push to `main`. Each job checks LFS, imports, tests, signs and verifies its APK. A manual dispatch rebuilds the selected `main` revision. Signing uses the repository secrets `ANDROID_KEYSTORE_BASE64` and `ANDROID_KEY_PASSWORD` with the alias `witch`. Keys stay outside the project.

Each successful build gets a GitHub release tagged `build-<number>`. The build number matches the Android version code and equals the workflow run number times 1000 plus the commit's one-based position in the push. For example, two commits in run 2 produce builds 2001 and 2002. The highest published build stays **Latest** even if an older run finishes later. Rerunning a job preserves existing releases.

### Art and sound

- The original character animation, backgrounds and icon are drawn by [tools/paint.py](tools/paint.py) using Pillow and NumPy. [Terrain](scripts/terrain.gd) generates the world and simulates its materials at runtime.
- The fourteen sound effects and ambience loops were generated with ElevenLabs. [tools/sound.py](tools/sound.py) contains the prompts. It only requests missing cues and reads `ELEVENLABS_API_KEY` locally. No key is needed to play or build.
- [Almendra](https://fonts.google.com/specimen/Almendra) by Ana Sanfelippo and [Atkinson Hyperlegible](https://fonts.google.com/specimen/Atkinson+Hyperlegible) by Braille Institute of America are bundled under their [respective](assets/fonts/almendra-OFL.txt) [font licenses](assets/fonts/atkinsonhyperlegible-OFL.txt).
- Made with [Godot Engine](https://godotengine.org). See the [engine license](assets/Godot.txt).
