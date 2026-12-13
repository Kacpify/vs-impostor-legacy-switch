# VS Impostor Legacy — Nintendo Switch Port

An unofficial Nintendo Switch homebrew port of **VS IMPOSTOR: LEGACY**. This repository contains the full game source and bundled content, with Switch platform support and port changes by **Kacpify**.

## Credit and license

The original VS IMPOSTOR: LEGACY game, code, art, music, videos, characters, and other original work belong to their respective creators, including the VS Impostor team and MotorFrogLLC. This is an independent community repository, not an official release. Original project: [MotorFrogLLC/impostorLegacyPublic](https://github.com/MotorFrogLLC/impostorLegacyPublic).

The upstream repository provides an Apache-2.0 `LICENSE`, preserved here. Keep the license and third-party notices with copies or modifications. Check any separate terms that apply to bundled third-party content; this port does not replace those terms.

## Nintendo Switch build

Builds require the Lime-NX / DevKitPro Switch toolchain and the project’s Switch-enabled Haxe libraries. Once configured, build with:

```sh
lime build switch -final -DHX_NX -D lime-funkin
```

The release `.nro` is generated under `export/switch/release/switch/bin/`. This is a homebrew build, not an installable Nintendo package.

See [UPSTREAM_README.md](UPSTREAM_README.md) for the original project information and its existing acknowledgements.
