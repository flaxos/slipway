# Slipway & Spire · Cohesion checkpoint

The current reference journey is Jack’s → the Crown Relay → Wren’s → Lanterns in the Kettle → the lift courier. The crew, working harbour, physical salvage, named craft and persistent ferry berths are playable. The deliberately arcade flight model and the locked mint, apricot and blue-night palette remain the baseline. The original briefs describe a larger simulation and geography than this build. See [Creative direction](CREATIVE_DIRECTION.md) and the [campaign ledger](CAMPAIGN_LEDGER.md).

| GDD ambition | What this pass changed | Remaining gap |
| --- | --- | --- |
| A harbour worth returning to | Wren acknowledges the relay and signals the visiting tender with a lamp. The relay still changes a physical mast, and the next lift job uses the same logbook. | Character interactions are brief and tied to jobs. Town life beyond the working quays remains limited. |
| A tactile flying boat | Planing spray, speed-scaled wake width, touchdown burst, steam plume and a layered engine and water mix follow the existing flight states. | Water height remains a flat collision datum. Physical swells and a broader weather simulation are separate work. |
| A legible opening voyage | Wren’s jobs board briefs and accepts Lanterns through the same transition as the dock shortcut. Flight guidance gives active jobs precedence over optional bearings. | The larger fleet and contract network still uses contextual boards and multiple chart keys. |
| A distinctive archipelago | Far Lantern distinguishes its chart desk, working tender and freight deck. Ada’s works has a continuous service porch and focused window light. | The Swell, Wall and Crown still need stronger differences in everyday activity. Interiors, further regions and modular bases remain outside the consolidation. |

Use the normal launcher with `./play.sh -- --no-save` for a disposable fresh start. Open Wren’s jobs board with **J** after fitting the regulator. **Enter** or **F** accepts Lanterns. The automated flight uses `./play.sh --headless --script tests/cohesion_test.gd -- --no-save` with isolated user data. It intentionally misses a tide, recreates a saved tow, exercises tow recovery from that checkpoint and resumes the continuous opening route through one settlement and the first lift courier.

Kiln Bay now extends the working-pilot loop with a daylight shoulder, a night-capable western route, a commissioning chapter, independent air and water berths and localized industrial sound. Its barge decks and workshop shifts provide visible daily work between manifests. See [The Night Shift](KILN_BAY.md#the-night-shift) and its [campaign evidence](CAMPAIGN_LEDGER.md#kiln-expansion--the-night-shift-and-working-berths).
