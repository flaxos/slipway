# Slipway & Spire — The Crown Run and Lanterns in the Kettle

Play the first cargo-and-salvage chapter:

    ~/games/slipway-and-spire/play.sh

At Barnacle Jack’s, **F** loads the cargo. Hold **W** to add throttle and **S** to reduce it; throttle stays where you leave it. **↑/↓** pitches, **A/D** turns and **Space** runs the steam boost. **C** switches to a wide postcard camera. **R** calls a tow to Jack’s with stowed cargo intact. A pod on the line stays afloat where you left it. Cliffs and major harbour structures stop the hull or a wingtip on contact. A light scrape keeps some forward motion. After a hard strike, turn clear or press **R**.

1. **Crown Relay:** steer by the waypoint and let the heavier Albatross build speed before pitching up. Fly past the relay at **8–58 m** on the altimeter and use **F** when offered. The relay pays and gives you a lift regulator.
2. **Wren’s Grotto:** turn towards the Grotto, ease off the throttle, splash down and coast below about **43 km/h**. **F** fits the regulator. Open **J** for Wren’s peaceful salvage briefing and press **Enter** to accept. **F** at the slip also accepts. Depart early or press **T** while nearly stopped at Wren’s to wait for the opening.
3. **Boiling Kettle:** follow the amber buoy, land and slow below **43 km/h** within **18 m** of the pod. **F** attaches the grapple. Press **F** again to reel in, **E** to stow once reeled and below **22 km/h**, or **G** to release. You can tow the pod home on the water or take off with it stowed. A missed tide opens again, and a dropped pod stays afloat. Use **F** at Wren’s to unload, light the mast and call in a visitor. **B** lets the mechanic catch your line at the slip.
4. **Courier:** dispatch one lot from the Grotto. The repaired lift handles the uphill leg. The courier continues on the game clock while you fly.
5. **Lampwick charters:** at the repaired Grotto, choose **1** for sheltered mail (260 kg, up to 65 scrip, land in the inlet) or **2** for crane pumps (610 kg, up to 130, stronger crosswind above the shelf). Late freight earns less, but you can still bring it in. New offers are available 20 seconds after settlement. Bank a westward correction when the HUD shows an eastward drift.

To try Lanterns from the restored lift or jump to the Lampwick choices with a disposable session:

    ./play.sh -- --lanterns-preview
    ./play.sh -- --lampwick-preview

Both previews start at the Grotto and leave your normal logbook untouched.

Your logbook saves the track, cargo and chapter on actions, periodically, and on a normal window close. Time stops when the game exits. Use `./play.sh -- --no-save` for a clean practice run that leaves the existing logbook untouched.

## Verified and still open

    godot --headless --path . --script tests/flight_test.gd
    godot --headless --path . --script tests/career_test.gd
    godot --headless --path . --script tests/charter_test.gd
    ./play.sh --headless --script tests/sky_clock_test.gd
    ./play.sh --headless --script tests/lanterns_test.gd -- --lanterns-preview
    godot --path . --script tests/render_smoke.gd

The flight test covers unloaded/loaded takeoff, splashdown and steam. The career test flies a loaded Crown approach with the same flight model, then drives the other port interactions through exact approach fixtures. It cold-reloads several times and checks that a missed tide, pod custody, repairs and courier payment are preserved. Those fixtures do not substitute for a full hands-on flight or landing at each port.

[ART_DIRECTION.md](docs/ART_DIRECTION.md) records the locked palette. [GDD_CHECKPOINT.md](docs/GDD_CHECKPOINT.md) compares this build with the original design briefs.
The broader airship, grapple, salvage and combat sequence is in [ADVENTURE_ROADMAP.md](docs/ADVENTURE_ROADMAP.md). Try `./play.sh -- --dusk-preview` or `./play.sh -- --night-preview` for isolated lighting previews.

Campaign decisions and execution: [CREATIVE_DIRECTION.md](docs/CREATIVE_DIRECTION.md), [CAMPAIGN_PLAN.md](docs/CAMPAIGN_PLAN.md).

[Harbours and fleet](docs/HARBOURS_AND_FLEET.md) maps named craft, dock and hangar parking, and the volcanic and floating settlements.

The [campaign ledger](docs/CAMPAIGN_LEDGER.md) records the Lanterns replay, native capture and remaining evidence.

[Starter archipelago chart notes](docs/STARTER_ARCHIPELAGO.md) describe the marked water lanes and Needlehaven public slip. Set down between the markers, slow below **29 km/h**, and press **H** to top up steam and make Needlehaven your tow destination.

## Fly north to Bellwater

`./play.sh -- --basin-preview` starts on the basin approach in a disposable session. In a normal game, finish the Kettle salvage and head north from Lampwick. **N** shows the Bellwater bearing and **V** picks up the packet from Lampwick’s water desk. Use **V** again at Bellwater and at Lampwick to finish the round trip. The [Bellwater chart](docs/BELLWATER_BASIN.md) lists the approach and the public slip.

## Night Watch at Wren’s

`./play.sh -- --rescue-preview` starts at Wren’s after Lanterns. Stop afloat and press **J** for the shared job board. Choose **3** for the sheltered lee or **4** for the exposed reach. After bringing Iona home, use **B** at her lit slip for service and **K** there to switch between Albatross and Moth. See [Night Watch](docs/NIGHT_WATCH.md) for route and parking controls.

## Crown Passage in Cormorant

`./play.sh -- --airship-preview` starts on the Crown’s trapeze approach in an isolated session. After Night Watch in normal play, use **O** to chart the carrier and **Y** to catch the rig from astern. **U** casts off or makes fast, **M** changes the mast bearing, and **L** launches your flying boat once the carrier is steady and underway. At Wren’s mast, **B** lowers the boat to Iona’s slip. [Crown Passage controls](docs/CROWN_PASSAGE.md) cover the full sequence.

## Last Light Escort

`./play.sh -- --escort-preview` starts at Iona’s slip with Cormorant moored and the offer waiting. Open **J**, read **6**, then pick **3** for the north lee or **4** for the open reach. Board with **Y**, cast off with **U**, and rally Plover with **F** at the amber lamp. **P** sounds the reserve whistle and **X** breaks off to Wren’s. [Last Light Escort](docs/LAST_LIGHT_ESCORT.md) covers the crossing and debrief.

## Far Lantern and the outer chart

`./play.sh -- --survey-preview` starts at Wren’s with the peaceful outer survey offer. Open **J**, then **7**, and choose **3** for Iona’s lee lamps or **4** for Plover’s pilot launch. **Z** exchanges the folio at the raft quay and logs the return at Iona’s slip. After the first chart, the same board offers repeat surveys and drift-gauge salvage. See [Far Lantern](docs/FAR_LANTERN.md).

## Kiln Bay and Brindle’s engine

`./play.sh -- --kiln-preview` offers a disposable start at Wren’s after the outer chart. Open **J**, then **8** for Ada’s briefing and **8** again to accept. Fly east to the sheltered caldera, grapple the floating engine with **F**, and tow it to Ada’s quay. [Kiln Bay controls and approach](docs/KILN_BAY.md).

## Send a boat to Kiln Bay

`./play.sh -- --fleet-preview` starts at Wren’s with Moth ready to ferry and Kiln Bay restored. Open **K** at Iona’s slip and press **3** to send Moth with Nell. Fly the east pilot lights in Albatross and look for Moth at the guest cradle. At Ada’s public slip, **K**, then **1** swaps boats. [Crew ferry controls and logbook behavior](docs/KILN_FLEET_TRANSFER.md).

## Send a boat back to Wren’s

`./play.sh -- --return-ferry-preview` starts at Kiln Bay with Moth tied up. Open **K** at Ada’s public slip. Press **3** for Wren’s water cradle or **4** for the cliff hangar. Follow the westbound chart in Albatross and land well east of Wren’s before taxiing to Iona. [Return ferry controls](docs/KILN_FLEET_TRANSFER.md#send-a-boat-back-to-wrens).

## Kiln Bay · The Night Shift

Run `./play.sh -- --fleet-preview` for a disposable start at Iona’s slip after Brindle’s restoration. Open **J → 8 → 1** in Albatross. Follow the west pilot lights to Ada’s quay, hand off with **F**, then reopen **J → 8** to choose Mara’s sheltered or exposed recovery. Return her signed folio to Iona to open the covered slip, repeat freight and tow work, Moth’s gauge dispatch and Cormorant’s bulk run to the high mast. [Night Shift routes, controls and benchmark](docs/KILN_BAY.md#the-night-shift).
