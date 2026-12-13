# strata-flake

A Nix flake that packages [Strata](https://github.com/Niko1221/Strata), a CLI and GUI for local LLM inference.

[![CI](https://github.com/Magiclovekorean/strata-flake/actions/workflows/ci.yml/badge.svg?branch=main&event=push)](https://github.com/Magiclovekorean/strata-flake/actions/workflows/ci.yml)

## Packages

| Package      | Description                          | Systems                                         |
| ------------ | ------------------------------------ | ----------------------------------------------- |
| `strata-cli` | Strata command line tool (`strata`)  | `x86_64-linux`, `aarch64-linux`, `aarch64-darwin` |
| `strata-gui` | Strata desktop app (AppImage)        | `x86_64-linux`                                  |
| `default`    | CLI + GUI on `x86_64-linux`, CLI elsewhere | all of the above                          |

Current versions: CLI 0.1.79 (0.1.77 on `aarch64-darwin`), GUI 0.2.29.

## Usage

Run without installing:

```sh
nix run github:Magiclovekorean/strata-flake#strata-cli
```

Install into your profile:

```sh
nix profile install github:Magiclovekorean/strata-flake
```

Use as a flake input:

```nix
{
  inputs.strata.url = "github:Magiclovekorean/strata-flake";
  inputs.strata.inputs.nixpkgs.follows = "nixpkgs";

  # then, e.g. in your system packages:
  # environment.systemPackages = [ inputs.strata.packages.${system}.default ];
}
```

## Layout

- `flake.nix`: version, platform and hash pins, and package outputs
- `packages/strata-cli.nix`: CLI derivation
- `packages/strata-gui.nix`: GUI derivation (AppImage)
- `packages/versions.json`: version and hash pins for CLI (per-platform) and GUI
- `scripts/update_versions.py`: automated updater script
- `.github/workflows/update.yml`: hourly GitHub Actions workflow

## Updating

Versions are updated automatically via GitHub Actions:

- **Hourly scheduled runs** check for new stable releases
- **Manual trigger** via Actions → "Update Strata Versions" → "Run workflow"
- On new release: updates `packages/versions.json`, refreshes `flake.lock`, validates, builds, and opens a PR

To update manually without the workflow:

```sh
python3 scripts/update_versions.py
nix flake update
nix flake check
```

The CLI and GUI are pre-built upstream binaries downloaded from the Strata GitHub releases.
