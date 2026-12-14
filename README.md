# VS IMPOSTOR: LEGACY Nintendo Switch Port


![VS IMPOSTOR: LEGACY promo artwork](https://files.gamebanana.com/img/ss/mods/69ecfeb268eec.jpg)

https://kaacper43.github.io/vs-impostor-legacy-switch/

An unofficial Nintendo Switch homebrew port of **VS IMPOSTOR: LEGACY**, based on the public project by [MotorFrogLLC and the VS Impostor team](https://github.com/MotorFrogLLC/impostorLegacyPublic). This repository contains the game source and bundled content, plus community Switch support and optimizations by **Kacpify**. It is not an official release.

![NightmareVision engine artwork](assets/legacy/images/branding/UpdogBlack.png)

## What’s here

- Nintendo Switch homebrew build targeting 1280 × 720 at 60 FPS, packed into a single ~308 MiB `.nro` (Security DLC included).
- Works on real Switch hardware (Atmosphère / Homebrew Menu via Title Takeover) as well as Switch emulators like Ryujinx, Eden, and Sudachi.
- Story Mode, Freeplay, cutscenes, and a rewritten local **VS Mode** with a proper lobby, 2P Human or VS CPU toggle, Highest Score / Highest Accuracy win rules, P2/CPU on the left & P1 on the right, live split score HUD, tug-of-war health bar, and a full results screen (Rematch, Change Song, Lobby).
- Expanded **Switch** options menu: load-time CPU boost, streamed OGG audio, HUD refresh rate, note spawn window, audio sync tolerance, analog stick deadzone & stick-as-notes, separate gameplay/menu touchscreen toggles, off-thread HD rumble settings, draggable or compact FPS overlay, live battery % badge, auto-pause on suspend, debug **Skip Song** (`ZL + ZR + X`, off by default), and **Unlock All Levels**.
- Re-encoded audio, video, and textures to keep the `.nro` small and loading fast.

## Images

The promo image above is from the original project’s README. The engine artwork is included in the original game assets and credited to NightmareVision. Neither image is new Switch gameplay capture.

## Installing

This project produces a homebrew `.nro`, not an installable `.nsp` package.

1. Download the `.7z` archive from the [Releases](https://github.com/kaacper43/vs-impostor-legacy-switch/releases) page and extract `ImpostorLegacy.nro`.
2. On a modded Switch, copy `ImpostorLegacy.nro` to `sdmc:/switch/` and launch it through the Homebrew Menu using Title Takeover (hold R while launching a title so it gets full RAM).
3. On emulators (Ryujinx, Eden, Sudachi), open `ImpostorLegacy.nro` directly.

On first launch, the game creates `sdmc:/switch/ImpostorLegacy/content/`; user saves and logs are stored under `sdmc:/switch/ImpostorLegacy/`.

## Building

A Switch build requires DevKitPro/DevKitA64, the Lime-NX toolchain, and the project’s Switch-enabled Haxe, OpenFL, Flixel, and HXCPP libraries. Follow the [Lime-NX setup guide](https://github.com/Slushi-Github/lime-nx), then run:

```sh
lime build switch -final -DHX_NX -D lime-funkin
```

The release output is written to `export/switch/release/switch/bin/ImpostorLegacy.nro`.

## Fixed in v0.0.2

- Fixed note-hit frame drops and dense-note slowdowns so songs hold 60 FPS.
- Fixed pause/unpause lag and the bug where notes pointed left.
- Cut song loading down with OGG streaming and faster asset caching.
- Compressed the full build from ~958 MiB down to ~308 MiB.
- Fixed ARMv8.0 / emulator compatibility for Ryujinx, Eden, and Sudachi.
- Rewrote VS Mode, cleaned up menu/options UI alignment, and added new Switch settings.

## Known issues

- **Ejected stage placeholder art:** Ejected can show repeated Flixel logos where its speedlines should appear (`stages/mira/ejected/speedlines.png` is missing upstream).
- **Cutscene playback:** Video frame pacing can still vary slightly depending on the emulator or Switch clock profile.

## Credit and licensing

The original game, code, art, music, videos, characters, and other original work belong to their respective creators, including the VS Impostor team and MotorFrogLLC/https://vsimpostor.com/. This is a community port. The upstream repository’s Apache-2.0 `LICENSE` is preserved here; keep it and any third-party notices with copies or modifications. Separate terms may apply to bundled third-party content.

The original project’s information and acknowledgements are preserved in [UPSTREAM_README.md](UPSTREAM_README.md).
