# ToME Coach Log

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

Coach Log is intended to be informational and read-only. It will use deterministic Lua rules rather than external AI services. It will not automate player actions, alter combat, modify saves, send game data over a network, or intentionally reveal hidden enemies. Information such as a ready cooldown is not a guarantee that a talent can be used.

## Current implementation

The Lua collector returns an in-memory snapshot of player stats and resources, visible actors, talents and cooldowns, timed effects, visible hazards, and recent game log messages. The collector has a synthetic test fixture and a packaging script. Live-game compatibility, visibility behavior, and performance still need verification.

## Development setup

Requirements:

- Lua 5.1-compatible interpreter or LuaJIT
- Python 3 (standard library only)
- Tales of Maj’Eyal 1.7.6 for future integration testing

Clone the project:

```sh
git clone https://github.com/btruong178/ToME-Coach-Log.git
cd ToME-Coach-Log
```

Run the collector's synthetic test:

```sh
lua tests/test_collector.lua
```

Build the addon archive:

```sh
python3 package_addon.py
```

The generated `tome-coach-log.teaa` is a development artifact, not a working Coach Log UI. Do not install it on a character you care about. Unpublished addons may affect online validation; use a disposable offline test character and never bypass the game's validation mechanisms.

## Roadmap and contributions

See [development notes](docs/development.md) for the architecture and planned milestones. Bug reports and feature suggestions are welcome through GitHub Issues. Reports should include the game version, a description of the situation, and steps to reproduce the issue where applicable. Personal information and private save files should not be included.

Coach Log is an independent community project, not an official Tales of Maj’Eyal addon or product of the game's developers.
