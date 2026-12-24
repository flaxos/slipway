# Slipway & Spire — start here

Slipway & Spire is now a **harbour-builder adventure** (24 Dec 2026 pivot). See [CREATIVE_DIRECTION.md](docs/CREATIVE_DIRECTION.md) for the locked decisions and [CAMPAIGN_PLAN.md](docs/CAMPAIGN_PLAN.md) for the sprint roadmap. The previous pilot-adventure build (missions, job board, chapters) is archived at git tag `v-pilot-adventure-final`.

## Play

    ~/games/slipway-and-spire/play.sh
    ./play.sh --low             # Compatibility Low preset (OpenGL, skips Forward+ outlines/LUTs)
    ./play.sh -- --no-save      # disposable session: nothing is read from or written to your bay save

You start **on foot** on the rotten wharf of **First Light Bay**, a derelict cove south-west of Barnacle Jack's, with your battered Albatross moored at the T-head.

| Where | Keys |
|---|---|
| On foot | **W/S** walk (or climb), **Shift** sprint/fast-swim, **A/D** turn, **Space** jump/release, **F** climb ladder/net · carry crate · swing tool, **1/2/3/Q** Hammer/Hook/Lantern belt, **E** board Harbour Skiff or Albatross |
| Boat (`Harbour Skiff`) | **W/S** motor forward/back, **A/D** steer, **Shift** surge, **E** board Albatross / step ashore / swim |
| Flying | **W/S** throttle (it stays where you leave it), **↑/↓** pitch, **A/D** bank and turn |
| Afloat / On Carrier Deck | Taxi alongside a dock or beach (or land on **CSS Sovereign Dawn** deck), brake, then **E** to step ashore |
| Anywhere | **F1** controls, axes and Quality Preset (`High (Forward+ NPR)` / `Low (Compatibility)`) |

The compass always points home to First Light Bay. Barnacle Jack's, Wren's Grotto, Kiln Bay, Port Orlov, Far Lantern, Bellwater, the Living Slipway with *The Bent Prop* and the Blackwater cave are live scenery you can fly to; they become trade, recruit and blueprint hubs in sprint P7. Salvage, building, visitors, residents and raids arrive in sprints P1–P6.

Your bay saves to `user://slipway-bay-v1.json` when you board, step ashore, land, every few seconds and on a normal window close. If the file can't be read it is left untouched and that session doesn't save. Control preferences live separately in `user://slipway-controls-v1.json`.

## Tests

Always use an isolated user-data folder so your real bay save is never touched:

    export XDG_DATA_HOME=$(mktemp -d)
    ./play.sh --headless --script tests/flight_test.gd
    ./play.sh --headless --script tests/reusable_tech_test.gd
    ./play.sh --headless --script tests/bay_boot_test.gd
    ./play.sh --headless --script tests/npr_pipeline_test.gd
    ./play.sh --headless --script tests/g2_sea_sky_test.gd
    ./play.sh --headless --script tests/aviator_traversal_test.gd
    # Native 1280×720 runs with captures (Forward+ High & Compatibility Low), and the GPU benchmark:
    ./play.sh --audio-driver Dummy --resolution 1280x720 --script tests/bay_boot_test.gd -- --captures=docs/evidence/s0-pivot-first-light-bay
    ./play.sh --audio-driver Dummy --resolution 1280x720 --script tests/npr_pipeline_test.gd -- --captures=docs/evidence/g1-forward-plus-npr
    ./play.sh --low --audio-driver Dummy --resolution 1280x720 --script tests/npr_pipeline_test.gd -- --captures=docs/evidence/g1-forward-plus-npr
    ./play.sh --audio-driver Dummy --resolution 1280x720 --script tests/g2_sea_sky_test.gd -- --captures=docs/evidence/g2-sea-and-sky
    ./play.sh --audio-driver Dummy --resolution 1280x720 --script tests/aviator_traversal_test.gd -- --captures=docs/evidence/p1-aviator-on-foot
    ./play.sh --audio-driver Dummy --resolution 1280x720 --disable-vsync --script tests/bay_benchmark.gd -- --smoke

The [campaign ledger](docs/CAMPAIGN_LEDGER.md) records each sprint's files, results, native evidence and what still needs a human playtest. Imported and generated assets are listed in [ASSET_LICENCES.md](docs/ASSET_LICENCES.md).
