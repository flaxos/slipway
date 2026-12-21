# Slipway & Spire campaign runway

See the [campaign ledger](CAMPAIGN_LEDGER.md) for implemented phases, test results and native evidence.

## Approved addendum: collect ships and inhabit harbours

Apply [Harbours and fleet](HARBOURS_AND_FLEET.md) alongside the sprint cards. S1 stays Lanterns first and makes the mast a visible future berth. S2 adds the first persistent named-boat collection and dock/hangar switch. S3 adds compatible airship moorings. S5 makes a raft collective or volcanic port a genuinely different trip. Treat named craft IDs, unique occupied berths and save/reload as feature gates; movable modular bases are later expansion.

## First build and verified baseline

Save this plan as `docs/CAMPAIGN_PLAN.md` in the implementation turn and begin S1 in the existing project folder. The first runnable goal is **Lanterns in the Kettle**. After restoring Wren’s lift in the Crown Run, a pilot can accept a peaceful dusk salvage job, fly the Albatross to the Kettle, grapple and tow one real pod home, and relight the mast. The beacon and the mechanic’s slipway service must work after a cold reload.

- **Verified in this checkout.** Godot 4.4.1 Compatibility. All four headless suites passed. Flight covered loaded and unloaded takeoff, splashdown and steam. Career passed 36 checks, including a simulated loaded Crown approach, then exact approach fixtures for lift, tide, pod and courier. Charter passed 16 checks, including the simulated heavy pump approach and legacy restore. The sky suite passed eight shared-clock and weather checks.
- **Implemented with proof still open.** The playable lagoon has a moving lift, postcard camera, dawn/dusk/night lighting, mist, wind and a decorative Crown airship. Current Kettle pickup switches a career leg and adds cargo mass. The Plan-mode terminal did not expose a graphical display. Separately, the 1280×720 night and Lampwick graphics smoke tests rendered on a local desktop. Full direct-control routes and audible cues remain unverified.
- **Planned.** Real grapple and custody, powered mast and crew service, shared job board, rescue, airship handling, opt-in escort and campaign close.
- **Parked.** Engine migration, asset packs, full rope and wave simulation, real-scale geography, harbour raids, faction simulation, multiplayer and a separate simulation backend.

## Dependency map and mission matrix

**S1 playable presentation baseline → S1 Lanterns → S2 board and rescue → S3 airship → S4 contested escort → S5 campaign close and recurring work.** Each sprint leaves the earlier routes runnable. Reuse the current-scale archipelago and original visuals. The source briefs inform the aircraft rigging, pre-Surge salvage and neutral harbour rules. The approved creative direction sets the chapter order and tone.

| Chapter or work | Player role and verb | Conditions and opt-in danger | Failure and recovery | Return payoff |
|---|---|---|---|---|
| Crown Run | Supply pilot delivers to the relay and fits its regulator at Wren’s | Loaded climb and slow water arrival. Peaceful | Re-approach or use the existing tow assist with custody intact | Working lift creates the courier route |
| Lanterns in the Kettle | Salvage pilot grapples and tows or stows the archive pod | Evening tide and local mist. Peaceful | Wait for the next opening, recover a dropped pod or return and resume | Powered mast guides arrivals. Mechanic offers slipway service |
| Lampwick free work | Mail pilot lands in the lee, or freight pilot climbs to the crane | Sheltered mail is intentionally quiet. Exposed pumps have crosswind. Both peaceful | Retry the approach. Late loads retain reduced fares | Scrip and recurring offers without a story prerequisite beyond existing unlocks |
| Wren’s rescue | Rescue pilot locates a drifting crewmate, lands and brings them back | Blue-night haze with forecast and lamp bearings. Peaceful | Missed approach or abort leaves a retryable rescue | New crewmate opens the sheltered slipway berth and night work |
| Crown airship passage | Rigging pilot moors, then captains one airship and launches and recovers the Albatross | Relative motion above the steam layer. Peaceful | Wave off, rematch speed or divert to a friendly berth | Wren’s mast receives the airship and opens the outer route |
| Contested Kettle escort | Escort pilot spots a Corsair, covers a salvage courier and chooses when to disengage | Kettle mist and marked truce buoys. Explicit hostile opt-in on board and map | Retreat to neutral water, repair and retry. A lost escort attempt records a debrief and can be retried | Safe arrival closes the escort story and keeps Wren’s crew working |
| Outer archipelago finale | Working pilot chooses one crew assignment and delivers a survey handoff to an outer inlet | Forecast ridge wind or a sheltered route. Peaceful | Divert or retry while preserving custody | Final crew beat at Wren’s, repeatable work and free flight |

## Terrain language before map expansion

Wren’s and the Kettle establish the close-to-distant scale before new sectors are added. Use detailed tiered headlands, layered ridgelines, coherent island groups and detached stacks. Distinguish atolls by the shallow mint shelf, deep lagoon and open approach. Reuse terrain scenes and materials with replaceable model anchors. Hold existing waypoints and water lanes stable. Every new region should show one safe approach, one readable cluster or reef silhouette, and native frame and geometry counts. See [Art direction](ART_DIRECTION.md) and the [terrain evidence](CAMPAIGN_LEDGER.md#terrain-pass--wrens-headland-and-kettle-reef).

## Starter archipelago working circuit

The [starter archipelago notes](STARTER_ARCHIPELAGO.md) record the usable water lanes, contact and recovery, local points of interest and specific connections into the next campaign regions. Future missions inherit the solid shoreline, independent cargo authority and test coverage for both strikes and clear approaches.

## Bellwater Basin beyond Lampwick

[Bellwater](BELLWATER_BASIN.md) is the first larger port on the northern route. Its marked entrance, west-bank town, industrial east shore and one packet round trip are flyable. Keep the existing starter scale for local work, and use Bellwater’s longer approaches and separated waterfront districts as the reference for larger ports. Build town interiors or a playable cliff walk only with a chapter that uses them.

## Working harbour and first fleet proof

[S2 Night Watch](NIGHT_WATCH.md) adds Wren’s shared board, both approaches to Iona Vale’s night rescue, the staffed slip and the first named craft exchange. Albatross and Moth share one active slot and one occupied physical berth. Preserve that ownership rule when the next chapter adds airship moorings.

## Crown passage and high berths

[S3 Crown Passage](CROWN_PASSAGE.md) earns Cormorant by rendezvous, gives Crown and Wren’s dedicated high berths, and allows a moving launch and catch with the existing flying boat. The carrier, the selected aircraft, and the other named boat in the harbour retain one location each. Both carrier states and rig occupancy live in the same career logbook.

## Last Light and Wren’s truce

[S4 Last Light Escort](LAST_LIGHT_ESCORT.md) uses Cormorant’s existing helm and Wren’s high berth. The shared board discloses the encounter before accepting either crossing. The Kettle signaller and crew pressure are local to the accepted job, and Iona’s debrief resolves arrival, withdrawal or a lost crossing in the existing logbook. Plover and the night stores are the completion payoff at Wren’s.

## Far Lantern and the outer chart

[S5 Far Lantern](FAR_LANTERN.md) connects the first raft collective west of the Kettle to Wren’s. Iona lights the sheltered approach or Plover’s crew stations a pilot launch in the open reach. The same career clock advances that work and the concurrent lift courier. The signed chart comes home to Iona’s slip and opens recurring survey, gauge salvage and escort offers.

## First post-campaign sprint · Kiln Bay

[Kiln Bay](KILN_BAY.md) is the volcanic port after Far Lantern. Fly through the west mouth below the rim thermals, grapple the original engine cradle and tow it to Ada’s workshop. The fitting runs on the shared clock after the one-time settlement. Brindle resumes its local harbour run, and the workshop opens a real steam and tow service. Fleet transfer and modular bases remain expansion work.

## Post-campaign fleet sprint · Crew ferry

[The Kiln crew ferry](KILN_FLEET_TRANSFER.md) lets Nell take Moth or Albatross from Wren’s while the player keeps the active aircraft. One reserved guest berth receives the named boat on the shared career clock. Local pickup changes which boat is active without freeing or duplicating the other hull. Timed arrival and the occupied berth use the existing logbook.

## Post-campaign fleet sprint · Return ferry

[The return ferry](KILN_FLEET_TRANSFER.md#send-a-boat-back-to-wrens) lets the Kiln fleet board reserve Wren’s water cradle or cliff hangar before Nell departs. It uses the same clock, hull identity and save reader as the eastbound route. The westbound chart guides the player to Iona’s slip for a local exchange, and the logbook restores either the reservation in transit or the occupied berth after arrival.

## Active priority runway · Feel, Clarity & Loop (pause new ports)

Following the 21 December 2026 playtest review, further map expansion is paused until the existing archipelago feels unmistakable, tactile and rewarding from the first minute at Barnacle Jack’s through Kiln Bay. All earlier working chapters, logbook compatibility and test suites remain protected gates.

| Sprint & prerequisite | Player outcome, work and boundary | Fixtures, native path and handoff |
|---|---|---|
| **P1 · Cockpit HUD, unified `F` & clickable board** · current build | Make the first 60 seconds and every harbour effortless to read. Unify in-world handoffs, packets, surveys and idle slip service under contextual **F** while keeping legacy keys (`V`/`Z`/`H`/`B`/`Y`/`U`/`1–8`) intact. Replace the top-left text dump with a compact mission header, top-center compass tape, bottom-right aviation instrument cluster (speed + ON STEP arc, altitude, throttle, steam), bottom-center glowing context action pill + approach coach, subtle in-world water/air target ring, quieter distance-faded harbour signs, and a mouse-clickable + arrow-navigable harbour/fleet board. | Keep all 22 existing headless runs green. Add `tests/ux_clarity_test.gd` exercising unified `F` (cargo, packet, survey, public/assisted slip), live approach coaching, clickable/navigable board selection, target ring visibility and 1280×720 layout bounds. Capture native 1280×720 opening, board, tow and Kiln frames on a disposable save. |
| **P2 · Tactile flight, water, hero aircraft & soundscape** · P1 | Make flying between ports genuinely joyful: real banking/roll-to-turn momentum, expressive ON STEP spray/pitch settle, gentle visual/physical swells, landing quality feedback, Blender hero `.glb` models for Albatross and Moth, cleaned-up water shader (removing repeating dot-glints), warmer cel lighting, and layered wind/water/harbour/engine ambience. | Preserve flight/career/shore/Kiln clearance and automated replay contracts (retuning replay curves only if flight handling shifts intentionally, documented in ledger). Native flight captures and mixer recording. |
| **P3 · Scrip loop, workshop outfitting & stakes** · P2 | Make scrip matter from Act I onward. Add an Outfit/Workshop tab at Jack’s and Wren’s where scrip buys 3–4 mechanical Pre-Surge Relics & fittings (Piezo Boiler Core, Cavitating Step-Foils, Heavy Cargo Rack, Livery) plus light landing-quality bonus / hull-scrape repair stakes persisted in v2 logbooks. | Test purchase, persistence across cold reload, mechanical effect in `flight.gd`, idempotent debit and legacy save migration. |
| **P4 · Living harbours, character cards & Mara’s ferry** · P3 | Replace disappearing 4.5 s toasts with styled radio/dock character cards (Jack, Wren, Iona, Ada, Mara, Nell) and tangible harbour wake-up beats. Give Kiln Bay an authored evening: Mara’s ferry held outside the caldera while the recovery slip is cold, Moth ridge vs Albatross pilot-light paths, winch/lights/walkway arrival, and ferry crew waiting on return visits. | End-to-end replay across both craft approaches, reload persistence of crew/ferry presence, and native evening captures. |

## Shared runtime and proof contracts

- **Authority.** `career.gd` owns job instances, objective transitions, cargo custody, unlocks and settlement. Use stable mission definitions for objective order, locations, forecasts, risk labels and rewards, with mutable state stored by mission and attempt ID. `flight.gd` owns piloted movement and consumes resolved load and weather. `lagoon.gd` routes input and presents those states. Start with one active piloted job and the existing concurrent courier. Later, give craft stable IDs and one player-controlled craft at a time. Automated dispatch updates the same craft and cargo records, including when a craft returns to active control.
- **Clock and cargo.** Drive forecasts, tide, lighting, flight weather, deadlines and dispatch from `career.clock`. Harbour waiting advances that clock through the same update path. Each load has one ID and one custodian or world position. Delivery commits custody, credit and unlock together, keyed by job instance. Scene updates and reloading can reconstruct the payoff without awarding it again.
- **Logbooks.** Keep `user://first-light-career.json`, its flight snapshot, charter data and pending-file replacement. Add a versioned reader that accepts v1 with or without charter data. Pre-lift saves continue the Crown Run. Legacy `BLINK_RUN` resumes with a recoverable pod and its existing tide phase. `RETURN_RELIC` maps to the same pod already aboard with payment pending. `COMPLETE` maps to settled salvage with the mast and service unlocked, preserving balance, dispatch and charter state. Validate before replacing a file. Keep invalid or unsupported saves protected. Previews bypass normal save reads and writes. Save tests use throwaway paths and separate user data.
- **Look and sound gate.** Capture dawn at Jack’s from dock or takeoff height, dusk at the Kettle with the line under load, and a night approach to the powered Grotto. Use playable states in the Compatibility renderer at 1280×720, with chase/HUD evidence and matching postcard frames. Read the cream twin-hull against mint water, Wren’s rounded cove and timber lift against basalt, and apricot lights and buoy against blue haze. Layer one soft cloud bank behind the working silhouette. Keep target, speed, tide countdown and loose/attached/loaded cues legible without relying on colour or audio alone. Tie lazy prop start, splash, valve hiss, winch clicks and tension to gameplay transitions. Start with original procedural meshes and lightweight original or synthesized sound. Track asset ID, source or generator, author, licence, import path and placeholder status. Replace any development stand-in that obscures a landmark, control cue or sound transition before its sprint gate.
- **Sprint evidence.** Use a fixed-step input replay through the gameplay control dispatcher plus a native Godot run from a disposable save. Record commands, fixture, results, captures and remaining gaps in the campaign ledger. Use an available desktop or virtual display for native capture. Run focused checks while building and rerun relevant prior suites before closing each phase. Human playtest feedback is optional and never recorded as passed from automated evidence.

## Sprint cards

| ID and prerequisite | Player outcome, work and boundary | Fixtures, native path and handoff |
|---|---|---|
| **S1 · Lanterns** · current build | Preserve Crown delivery and the working lift. Add a compact Grotto briefing, shared objective state, real grapple, timed recovery, mast lights and a mechanic who offers an assisted slipway berth on slow approach. Establish the art and sound gate in the playable lagoon. Defer the general board, rescue, airships and threats. | Start with the four green baseline suites and native dawn capture. Add fresh, missed-window, attached, dropped, stowed, settled and v1 migration fixtures. In `./play.sh -- --lanterns-preview`, fly from the restored lift through grapple, tow, unload and night return. Prove the same payoff on a fresh campaign and after cold reload. Hand off the mission and custody interfaces, three shots, control trace and cue recording. |
| **S2 · A working harbour** · S1 settlement and mission interfaces | Let the pilot choose story rescue, quiet mail or pump work from one Grotto board. Add forecast and route briefings, the night rescue and a staffed sheltered berth. Preserve current charter prices, deadlines and approach rules. Defer fleet dispatch and combat. | Fixtures cover active and settled legacy charters, board eligibility, rescue abort/retry and berth persistence. From Wren’s, accept and complete the night rescue, berth on return, then select quiet mail. Capture the board, rescue pickup and usable berth. Hand off reusable board entries and crew unlocks. |
| **S3 · Crown passage** · S2 berth and S1 custody | Give the pilot relative-motion cues and a repeatable moor/undock approach. Then pilot one slow airship, launch the Albatross below the steam boundary and recover it to one trapeze. Keep one active pilot and shared custody. Defer ship classes, combat and autonomous formation flight. | Exercise too-fast and misaligned approaches, wave-off, attached/detached reload, hull handoff and cargo continuity. Fly the Crown approach, transit, launch, recover and berth at Wren’s. Capture relative-motion feedback and one complete launch/recovery with audio. Hand off the attachment and craft authority states. |
| **S4 · Contested escort** · S3 and the peaceful Kettle replay | Add one disclosed Corsair encounter on the existing route. Give the pilot spotting cues, cover, an assisted escape route and neutral-port repair. Spawn and pursuit require a persisted active opt-in. Truce boundaries suppress attacks and end pursuit. Defer open-world hostiles and raids. | Test decline, peaceful routes, opt-in reload, escort success, loss, retreat and port immunity. Fly one successful escort and one disengagement to the repair berth. Capture the risk briefing, warning and debrief. Hand off a bounded encounter that quiet jobs can bypass entirely. |
| **S5 · Campaign close** · S4 and earlier chapter replays | Add one outer inlet and survey handoff, a crew assignment using existing clock and custody, and a final return beat at Wren’s. Leave recurring mail, charter, survey, salvage and opt-in escort on the board. Defer additional regions and simulated economies. | Exercise fresh and migrated careers, concurrent dispatch, interrupted return, repeat offers and one-time finale settlement. Replay the campaign from Jack’s to Wren’s and accept quiet work after the ending. Hand off the complete campaign, run ledger and reusable content definitions. |

## S1 acceptance details

- Restore the lift through the existing Crown Run. At Wren’s, offer one short character line and a briefing with the exposure countdown, expected mist, peaceful risk and recovery. For fresh Lanterns jobs, anchor the first opening to the next dusk on `career.clock`, then reuse the existing 135-second tide period and 70-second exposure. Preserve legacy active tide timing. Let the safely berthed pilot wait to the opening through the shared clock.
- Keep existing flight keys. Use contextual **F** to attach and reel, **E** to stow a reeled pod at low water speed, and **G** to release the line. Attach only to the exposed pod, within 18 m, afloat and at or below 12 m/s. A bounded arcade tether makes a trailing pod slow and pull on the Albatross. Reeling shortens the actual line. Stowing adds the pod’s 310 kg to the flight load. A missed shot has no custody effect. Releasing or exceeding the tension limit leaves one floating pod. An untouched pod waits for the next exposure. **R** detaches a tow before relocating the plane and preserves a stowed load.
- Unload only the correct pod at Wren’s on a valid water approach. Preserve the 135-scrip salvage award and make completion light actual mast geometry and enable the mechanic’s assisted berth. Prove exact-once settlement by retrying unload before and after cold reload. Expect no hostile actors in any S1 state.
- Replay out-of-reach and fast attachment attempts, attach/reel/tow/stow/release, tension break, tide close and reopen, abort and return, and reload while attached and after settlement. Drive at least one complete flight and return through normal control inputs. Use approach fixtures for individual edge cases. Verify that preview and automation leave the normal logbook untouched.
- **Optional after the gates pass.** Add a second postcard angle, more rope animation or extra ambient loops. Continue into automated proof without waiting for a human playtest.
