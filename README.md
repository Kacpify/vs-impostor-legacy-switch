# VS IMPOSTOR: LEGACY — Nintendo Switch Port

![VS IMPOSTOR: LEGACY promo artwork](https://files.gamebanana.com/img/ss/mods/69ecfeb268eec.jpg)

An unofficial Nintendo Switch homebrew port of **VS IMPOSTOR: LEGACY**, based on the public project by [MotorFrogLLC and the VS Impostor team](https://github.com/MotorFrogLLC/impostorLegacyPublic). This repository contains the complete game source and bundled content, plus community Switch support and changes by **Kacpify**. It is not an official release.

![NightmareVision engine artwork](assets/legacy/images/branding/UpdogBlack.png)

## What’s here

- Nintendo Switch homebrew build targeting a 1280 × 720 display.
- Story Mode, Freeplay, cutscenes, and local two-player VS Mode.
- Switch controller and touchscreen support, with Switch-specific settings.
- Optional performance overlay with frame graph and 1% low display.
- Debug **Skip Song** control, disabled by default. Enable **Skip Song (Debug)** in Switch settings; press **ZL + ZR + X** to skip, including during cutscenes.
- Re-encoded music and videos included in the game data.

## Images

The promo image above is from the original project’s README. The engine artwork is included in the original game assets and credited to NightmareVision. Neither image is new Switch gameplay capture.

## Installing

This project produces a homebrew `.nro`, not an installable `.nsp` package. Copy `ImpostorLegacy.nro` to the Switch SD card’s `switch` folder and launch it with your homebrew menu. On first launch, the game creates `sdmc:/switch/ImpostorLegacy/content/`; user saves and logs are stored under `sdmc:/switch/ImpostorLegacy/`.

When a build is attached to a GitHub release, download its `.nro` asset from the Releases page. Otherwise, build it from source using the steps below.

## Building

A Switch build requires DevKitPro/DevKitA64, the Lime-NX toolchain, and the project’s Switch-enabled Haxe, OpenFL, Flixel, and HXCPP libraries. Follow the [Lime-NX setup guide](https://github.com/Slushi-Github/lime-nx), then run:

```sh
lime build switch -final -DHX_NX -D lime-funkin
```

The release output is written to `export/switch/release/switch/bin/ImpostorLegacy.nro`.

## Known issues

These are observed or reported issues; fixes are not confirmed yet:

- **Ejected stage placeholder art:** Ejected can show repeated Flixel logos where its speedlines should appear. The supplied run log reported `stages/mira/ejected/speedlines.png` missing, which triggers the fallback logo.
- **Note-hit stutters:** Frame-time spikes have been reported while pressing notes. Earlier timing logs also showed occasional long input, note, and modchart updates; more Switch testing is needed to isolate the cause.
- **Long song loading:** Starting a song can leave a black screen for several seconds while audio is decoded. Streaming music remains disabled for this port.
- **Cutscene performance:** Video frame rate can be low or uneven on Switch and has not been confirmed across all cutscenes.

## Credit and licensing

The original game, code, art, music, videos, characters, and other original work belong to their respective creators, including the VS Impostor team and MotorFrogLLC/https://vsimpostor.com/. This is a community port. The upstream repository’s Apache-2.0 `LICENSE` is preserved here; keep it and any third-party notices with copies or modifications. Separate terms may apply to bundled third-party content.

The original project’s information and acknowledgements are preserved in [UPSTREAM_README.md](UPSTREAM_README.md).
