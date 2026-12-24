# Development notes

## Architecture

Coach Log follows a modular architecture with defined responsibilities:

| Component | Responsibility | Status |
|---|---|---|
| Collector | Read relevant game state into a plain Lua snapshot. | Prototype |
| Rules | Evaluate snapshots and return evidence-based tactical alerts. | Planned |
| Deduplication | Emit new or changed alerts and reset state across runs and zones. | Planned |
| Log interface | Present an automatically updating separate in-game log. | Planned |
| Settings | Let players select categories, severity, enemy rank, and detail. | Planned |

The collector lives in `tome-coach-log/data/collector.lua`. It uses rendered field of view and existing visibility information rather than making new perception checks. Its visibility handling still requires verification against the live game. Dynamic talent getters must also be checked to ensure they do not change game state.

## Milestones

1. Validate the collector in ToME 1.7.6 using disposable offline characters. Cover rendered field of view, blindness, invisibility, stealth, talent information, and turn transitions.
2. Implement pure Lua rules and synthetic fixtures for crowd control and emergency defense. Each alert should include a stable ID, severity, message, and supporting evidence. Distinguish observed facts from recommendations; a ready cooldown does not prove actual usability.
3. Implement change-based deduplication and run/zone resets. Test warnings about unexplained incoming damage without identifying a hidden attacker.
4. Build a separate log panel using supported T-Engine interface APIs. Refresh on relevant state changes and minimize frame overhead while preserving normal game behavior. Add user-configurable alert filters.
5. Verify performance, visibility, save integrity, and compatibility on disposable characters. Publish through the official addon system and confirm online validation before recommending it for valued characters.

## Testing guidelines

Run the complete test suite from the repository root using the [development commands](../README.md#development-commands). The runner automatically discovers standalone `test_*.lua` files in `tests/` and its subdirectories. Add new test files using that convention. The collector fixture exercises synthetic player and enemy data, resource projections, cooldowns, effects, visible hazards and log messages. Passing a synthetic test does not establish live-game compatibility. The current addon has no gameplay hook or user interface.

Rule development prioritizes incremental tests against plain Lua snapshots to minimize reliance on live gameplay. Integration testing requires isolated, disposable saves. No automated player actions, save edits, network calls, hidden creature scanning, or validation bypasses should be introduced.
