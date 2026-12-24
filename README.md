![ToME Coach Log](docs/assets/banner.svg)

![Lua](https://img.shields.io/badge/Lua-5.1-2C2D72?style=for-the-badge&logo=lua&logoColor=white)
![LuaJIT](https://img.shields.io/badge/LuaJIT-2.1-2C2D72?style=for-the-badge)
![Python](https://img.shields.io/badge/Python-3-3776AB?style=for-the-badge&logo=python&logoColor=white)
![T-Engine](https://img.shields.io/badge/T--Engine-1.7.6-6B8E23?style=for-the-badge)

A tactical coaching addon in development for **Tales of Maj’Eyal (ToME) 1.7.6**.

Coach Log is designed to make challenging encounters easier to understand while preserving player control. Its planned in-game log will automatically highlight relevant threats and tactical opportunities, supporting informed decision-making and a better understanding of game mechanics.

> **Development status:** Early prototype. The game-state collector is implemented, but the coaching rules and in-game log interface are not yet available. This is not a playable release of the addon.

## Planned features

- **Threat awareness:** highlight dangerous enemy talents, remaining cooldowns, and relevant status effects.
- **Defensive guidance:** warn about crowd control, low health, missing defensive options, and unexplained incoming damage.
- **Tactical opportunities:** identify useful openings based on visible enemies and their observed state.
- **Configurable alerts:** choose alert categories, severity, enemy ranks, and detail levels.
- **Continuous updates:** refresh guidance as the situation changes without requiring a button or hotkey, while suppressing repeated warnings.

## Design principles

Coach Log is intended to be informational and read-only. It will use deterministic Lua rules rather than external AI services. It will not automate player actions, alter combat, modify saves, send game data over a network, or intentionally reveal hidden enemies. Provides information only in the scope of what the player can see. Anything this tool is able to do should be replicable by a player manually.

## Current implementation

The Lua collector returns an in-memory snapshot of player stats and resources, visible actors, talents and cooldowns, timed effects, visible hazards, and recent game log messages. The collector has a synthetic test fixture and a packaging script. Live-game compatibility, visibility behavior, and performance still need verification.

## Development setup

### Prerequisites

| Tool | Purpose |
| --- | --- |
| [Git](https://git-scm.com/) | Clone the repository and manage source control. |
| [LuaJIT](https://luajit.org/) 2.1 (recommended) | Run the Lua 5.1-compatible collector tests. A standard Lua 5.1 interpreter is also supported. |
| [Python](https://www.python.org/) 3.11 or newer (3.13 tested) | Build the addon archive and run the isolated Windows installation script. |
| [Tales of Maj'Eyal](https://te4.org/) 1.7.6 | A separate installation and user-data profile are required for live integration testing. |

No pip or LuaRocks packages are required. A code editor with Lua language support (such as VS Code with Lua Language Server) is recommended but optional.

Verify that the development tools are available:

```sh
git --version
luajit -v
python3 --version
```

On Windows, the Python launcher can be used instead: `py -3 --version`.

Clone the project:

```sh
git clone https://github.com/btruong178/ToME-Coach-Log.git
cd ToME-Coach-Log
```

Run the collector's synthetic test:

```sh
luajit tests/test_collector.lua
```

Build the addon archive:

```sh
python3 package_addon.py
```

On Windows, use `py -3 package_addon.py` if the Python launcher is available.

The generated `tome-coach-log.teaa` is a development artifact, not a working Coach Log UI. Do not install it on a character you care about. Unpublished addons may affect online validation; use a disposable offline test character.


### Recommended Isolated Development Workflow (Windows)

Use a dedicated copy of ToME 1.7.6 for addon development.
Both separate copy of the game and a profile.

#### 1. Create a dedicated game directory

Choose a writable directory outside the normal game installation

Recommended Directory Setup:

```text
ToME Development/
├── Game/                     # Dedicated game installation
└── Profile/                  # Test settings and saves
```

Either of these methods can provide the `Game` directory:

**Option A: Download the standalone game (recommended).**

1. Open the [official downloads page](https://te4.org/download).
2. Find Tales of Maj'Eyal 1.7.6 and select **Windows → no-music**.
3. Extract the ZIP and move or rename its inner `t-engine4-windows-1.7.6`
   directory to `ToME Development\Game`.
4. Confirm `t-engine.exe` and `game\addons` are directly inside that game directory. No Steam installation or compilation is needed.

**Option B: Copy an existing Steam installation.**

1. Close ToME. In Steam, right-click the game and choose
   **Manage → Browse local files**.
2. Confirm the installed game is version 1.7.6.
3. Copy the entire installation folder `\steamapps\common` to the dedicated development directory outside the Steam library, and rename the copy to `Game`.
4. Disable or remove unwanted third-party addons in the copied installation for clean development.

> Create an initially empty `Profile` directory for test data.

#### 2. Launch with an isolated profile

In PowerShell, set the example path to the development directory chosen above:

```powershell
$devRoot = Join-Path $HOME "Documents\ToME Development"
$gameDir = Join-Path $devRoot "Game"
$profileDir = Join-Path $devRoot "Profile"

New-Item -ItemType Directory -Path $profileDir -Force | Out-Null
Push-Location $gameDir
try {
    & ".\t-engine.exe" --home "$profileDir" --no-steam --flush-stdout
} finally {
    Pop-Location
}
```

- `--home` stores test settings and saves beneath `Profile\T-Engine\4.0`.
- `--no-steam` turns off Steam integration.
- `--flush-stdout` writes diagnostic output promptly to `Game\te4_log.txt`.

For subsequent launches, create a desktop shortcut to the copied executable.
In its Properties, set **Target** to the quoted absolute path to
`Game\t-engine.exe` followed by the same three arguments (use the absolute
path to `Profile` after `--home`). Set **Start in** to the absolute path to
the dedicated `Game` directory.

Once the game reaches the main menu, confirm the new
`Profile\T-Engine\4.0` directory exists. Enable **Developer Mode** in the
Options menu and turn on **Disable all connectivity** in the game options.
Fully exit and restart the test game using the same arguments. Remain signed
out and use only disposable test characters.

Developer Mode permanently invalidates any character loaded while it is
enabled. Never load a normal-play character in the development profile.
See the [debugging guide](https://te4.org/wiki/Debugging) and
[command-line argument reference](https://te4.org/wiki/Command_Line_Arguments).

#### 3. Register the separate installation

With the test game closed, run the following in PowerShell using the same
`$gameDir` from step 2. The marker explicitly authorizes installation into
the development copy, and the environment variable saves its location.

```powershell
Set-Content -LiteralPath (Join-Path $gameDir ".coach-log-dev-install") `
    -Value "ToME Coach Log development installation 1.7.6" -Encoding ASCII

[Environment]::SetEnvironmentVariable("TOME_DEV_INSTALL", $gameDir, "User")
$env:TOME_DEV_INSTALL = $gameDir
```

Never create that marker in the normal game installation. Restart an existing
editor or terminal if it has not picked up the saved environment variable.

#### 4. Build and install the addon

From the Coach Log repository root in PowerShell, with the test game closed:

```powershell
py -3 dev_install.py
```

The script builds the `.teaa` archive, checks its contents, and replaces only
`Game\game\addons\tome-coach-log.teaa`. It refuses unmarked directories
and installations without the 1.7.6 engine archive.

The directory can also be specified explicitly instead of setting an
environment variable:

```powershell
py -3 dev_install.py --game-dir "$gameDir"
```

Relaunch the dedicated game and start or load a disposable test character.
Repeat this build/install command after source changes, then restart the
test game so it loads the updated package. The game and profile can be
maintained independently, and the normal installation remains untouched.

The current package contains the collector foundation only; installing it
does not yet display a working Coach Log interface.

## Roadmap and contributions

See [development notes](docs/development.md) for the architecture and planned milestones. Bug reports and feature suggestions are welcome through GitHub Issues. Reports should include the game version, a description of the situation, and steps to reproduce the issue where applicable. Personal information and private save files should not be included.

Coach Log is an independent community project, not an official Tales of Maj’Eyal addon or product of the game's developers.
