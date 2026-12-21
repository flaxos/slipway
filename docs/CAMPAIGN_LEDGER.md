# Slipway & Spire campaign ledger

## S1 · Lanterns in the Kettle · 20 December 2026

**Build** — Godot 4.4.1 Compatibility, career logbook v2. The launcher is `./play.sh`. Use `./play.sh -- --lanterns-preview` at the restored lift, or `./play.sh -- --no-save` from Jack’s. Normal logbooks were outside test scope.

**Files and player change** — `career.gd`, `lanterns.gd` and `flight.gd` handle the tide, single pod, tunable tow resistance and pull, v1 migration, settlement and visit timeline. `lagoon.gd` presents the real tow line, lit mast, visitor, recessed cove, staffed berth and control cues. `lagoon_audio.gd` generates original prop, splash, steam, grapple, winch, strain and mast cues. The first quiet charter and courier remain available after salvage.

### Asset registry

| Assets | Source and author | Rights and import status |
| --- | --- | --- |
| Albatross and cloud bank | Existing Slipway & Spire procedural meshes in `game/lagoon.gd` | Project originals, built in scene |
| Grotto, mast, dock lamps, Kettle buoy, pod, cable, visitor and mechanic | S1 original Godot primitives and materials in `game/lagoon.gd` | Project originals, built in scene |
| Prop, water, steam, winch, tension and mast cues | S1 original synthesis in `game/lagoon_audio.gd` | Project originals, generated PCM at runtime |

### Automated and native proof

```sh
export XDG_DATA_HOME="$(mktemp -d /tmp/slipway-replay.XXXXXX)"
for suite in flight career charter sky_clock; do
  ./play.sh --headless --script "tests/${suite}_test.gd" || exit 1
done
./play.sh --headless --script tests/lanterns_test.gd -- --lanterns-preview
# On a desktop, create a capture directory before this command.
./play.sh --audio-driver Dummy --resolution 1280x720 --script tests/lanterns_test.gd -- --lanterns-preview --captures=/tmp/slipway-s1-evidence
```

The Crown approach and flight regression exercise real flight math. The Lanterns route takes off from the restored lift and lands, hooks, releases, rehooks, tows, unloads and berths through the same dispatcher as keyboard controls. Focused fixtures cover a missed tide, tension break, stowed handling, tow assist, v1 leg migration and preservation of a v1 charter. Reload checks cover attached custody, single payment, resumed visitor approach and permanent berth. The replay checks that the winch cue fires. All five headless suites passed, including 38 career and 16 charter assertions. The normal launcher also completed a headless boot with the preview flag.

The final NVIDIA Compatibility replay passed at 1280×720. The second visual pass recessed the cliffs, moved the signs into clear water sightlines, put warm lights on the mast and sea slip, and gave the visitor a separate landing so its silhouette clears the Albatross. The postcard tow frame shows the bright taut span and the load in evening mist. Evidence includes [dawn at Jack’s](evidence/lanterns/dawn-baseline.png), [dusk tow](evidence/lanterns/kettle-postcard.png), [night approach](evidence/lanterns/grotto-postcard.png), [the lit slip](evidence/lanterns/sea-slip.png) and a [recording from Godot’s audio mix](evidence/lanterns/lanterns-cues.wav). The mix contains a signal. Speaker output, subjective audio balance and human piloting remain unverified.

**Next dependency** — S2 board, rescue and first named craft parking, ready for a separate sprint. This handoff ends at S1.

## Terrain pass — Wren’s headland and Kettle reef

**Build and scope** — Godot 4.4.1 Compatibility. The existing lagoon now instances `game/terrain/archipelago.tscn`. Its original procedural meshes and basalt/reef materials replace the cylindrical coast. Wren’s headland has mesh ledges and an inland ridge, with smaller stacks and clustered islands continuing toward the Kettle. A mint shelf outlines separate cays and a lagoon with a clear northeast entry. This is a local art pass with unchanged job locations, tide, flight physics and logbook format. The reef and terrain introduce no collision or shallow-water damage. Aerial postcard framing tilts down slightly to show the island groups.

**Evidence** — The normal launcher booted with `--no-save`. The flight, career, charter, sky clock, Lanterns and terrain tests passed. The terrain check verifies the opening’s orientation and tests the visual mesh bounds against the existing working points. The Lanterns replay also flies the current Kettle approach and tows into Wren’s. No normal player save was used. Native proof uses disposable approach fixtures in the game scene. Human piloting and lower-end hardware performance remain unverified.

| Native view, 1280×720 | Rendered primitives | Draw calls | Median frame interval |
| --- | ---: | ---: | ---: |
| [Wren’s dusk approach](evidence/terrain/wrens-dusk-approach.png) | 71,992 | 208 | 16.7 ms |
| [Close basalt strata](evidence/terrain/wrens-strata.png) | 82,378 | 260 | 16.7 ms |
| [Kettle reef entrance](evidence/terrain/kettle-reef-opening.png) | 25,346 | 142 | 16.7 ms |

Measured with Godot Compatibility on an RTX 3060 using a synced desktop display. The logged frame interval includes display sync and does not establish peak throughput. Rendered primitives include other scene geometry and passes. The 43 original terrain forms total 40,704 triangles at full detail or 2,544 with all lowest-detail index buffers selected.

```sh
export XDG_DATA_HOME="$(mktemp -d /tmp/slipway-terrain.XXXXXX)"
./play.sh --headless --script tests/terrain_test.gd
mkdir -p /tmp/slipway-terrain-evidence
./play.sh --audio-driver Dummy --resolution 1280x720 --script tests/terrain_test.gd -- --captures=/tmp/slipway-terrain-evidence
```

**Next dependency** — Carry this visual and approach standard into the next harbour sprint before increasing the map footprint.

## Blender production art — Wren’s lift, walkways and workshop

**Build and provenance** — Blender 4.2.23 LTS, Godot 4.4.1 Compatibility. Original [Blender generator and export script](../art/wrens-grotto/build.py) and [re-export recipe](../art/wrens-grotto/README.md). The source uses editable geometry and named materials with no external textures. The saved-source export reproduced all three GLBs byte for byte.

| Export | Structure triangles | Close geometry triangles | Total triangles | Bytes |
| --- | ---: | ---: | ---: | ---: |
| [Lift cage](../game/assets/wrens-grotto/lift_cage.glb) | 3,500 | 2,200 | 5,700 | 385,196 |
| [Rails and walkways](../game/assets/wrens-grotto/lift_walkways.glb) | 13,488 | 3,788 | 17,276 | 1,094,812 |
| [Workshop](../game/assets/wrens-grotto/workshop.glb) | 10,784 | 7,400 | 18,184 | 1,235,004 |
| **Total** | **27,772** | **13,388** | **41,160** | **2,715,012** |

**Integration** — [Grotto assembly](../game/grotto_buildings.gd) is instanced by [the lagoon](../game/lagoon.gd). The cage and its hoist line use the original repair flag and career clock. Prefabs have coarse deck, workshop and cage collision shapes. Those shapes leave the existing arcade approach logic in charge of piloting. The three sets of close hardware cull at 115 m. Terrain, mission triggers, approach coordinates and save format carry over. The default launcher works from source before Godot’s editor generates an import cache.

**Verification** — Run `./play.sh -- --lanterns-preview` for the disposable restored-lift view. The flight, career, charter, sky clock, Lanterns, terrain and [Grotto model](../tests/grotto_models_test.gd) suites passed. The Godot model test confirms all prefab surfaces and coarse shapes, a parked unrepaired cage, real regulator-triggered movement and reinstatement from restored career state. It also produced the native captures below using temporary user data. Normal player saves were outside the run. The existing Lanterns replay intermittently logs an audio teardown warning for a WAV stream at exit. Its assertions passed.

| Native view at 1280×720 | Rendered primitives | Draw calls | Median / p95 frame interval |
| --- | ---: | ---: | ---: |
| [Pilot-eye workshop approach](evidence/wrens-models/wrens-workshop-cockpit.png) | 220,618 | 276 | 16.67 / 16.79 ms |
| [Lift and cliff walk](evidence/wrens-models/wrens-lift-and-cliff-walk.png) | 236,338 | 354 | 16.67 / 16.67 ms |
| [Cage close-up](evidence/wrens-models/wrens-cage-close.png) | 238,142 | 260 | 16.67 / 16.67 ms |

RTX 3060 with desktop sync enabled. Counts include the whole scene and render passes. The pilot-eye angle is staged proof in the live scene. The production cameras are chase and postcard. Workshop interiors, walkable catwalks, detailed textures and a finished cockpit interior remain future art or gameplay work. Hand-flown feel and lower-end performance are unverified.

## Working archipelago and shore contact

**Build** — Godot 4.4.1 Compatibility. The [starter archipelago chart notes](STARTER_ARCHIPELAGO.md) record the original distances, proportions, useful lanes, placement conventions and concrete expansion connections. The game now has the Needlehaven public slip and its working tender, the Crown service piers and supported mast, the Kettle soundings jetty and reef markers, and Lampwick’s layered service waterfront. Wren’s restoration lights the outer pilot marks. Needlehaven services the aircraft and persists a new tow point without changing the original default.

**Contact and custody** — The flight integrator uses [swept hull and wing queries](../game/shore_contact.gd) against simplified terrain, exposed shoal rocks and substantial harbour structures. A glance retains tangent speed. Hard impact cuts throttle, keeps cargo, and gives a recovery prompt. A tow striking shore or losing its line leaves one recoverable pod in the water. A saved pose buried in new terrain is moved to safe water with the same cargo and progression. The logbook stays v2 with an optional recovery-mooring field. Water lanes, buoy gaps, and cosmetic fittings remain open. Small signage, buoy fittings and the static Crown airship envelope are decorative. Terrain totals 49,472 full-detail triangles and 3,092 at the lowest level of detail. The Blender originals and their exported assets carried over.

**Verification** — Eight headless suites passed, including actual controller replays for the Crown, Kettle tow, Lampwick water mail and heavy crane handoffs. The normal launcher booted from Jack’s and the restored Grotto with isolated user data. The [native shore replay](../tests/shore_test.gd) passed at 1280×720 on the RTX 3060 Compatibility renderer. It covered a 20.2 m/s head-on cliff contact, a 69.2 m/s impact through a long step against a thin Crown support, a 3.1 m/s workshop glance with 11.1 m/s retained, hard-strike tow release, blocked payment on impact, safe splashdown, and reload of cargo and recovery location. It crossed 53 m of the atoll approach in 7.35 simulated seconds without contact. No normal player save was used. Headless replays sometimes emit the existing WAV teardown warning at shutdown. Hand-flown feel, every free-flight route and lower-end hardware performance remain unverified.

| Direct horizontal separation | Measured normal-control trip |
| --- | --- |
| Jack’s → Crown, 585 m | 19.17 s to handoff |
| Wren’s → Lampwick inlet, 427 m | 42.58 s to a slow water handoff |
| Wren’s → Lampwick crane, 453 m | 16.00 s to crane handoff range with steam |
| Wren’s → Kettle, 234 m | 54.80 s with powered departure, water circuit and approach |
| Kettle → Wren’s, 234 m | 22.35 s towing from the turning point to the unload approach |

**Native views** — [Wren’s lit pilot marks](evidence/starter-archipelago/wrens-lit-channel.png), [Needlehaven and its tender](evidence/starter-archipelago/needlehaven-public-slip.png), [Crown Relay and service shore](evidence/starter-archipelago/crown-tenders-and-relay.png), [Kettle soundings and exposed pod](evidence/starter-archipelago/kettle-soundings.png), [marked reef opening](evidence/starter-archipelago/kettle-reef-opening.png), [Lampwick waterfront](evidence/starter-archipelago/lampwick-working-shore.png) and [the mail run in flight](evidence/starter-archipelago/grotto-to-lampwick-in-flight.png).

**Next dependency** — Build the rescue and staffed parking at Wren’s using the active shore contact, the documented safe lanes and the common recovery/custody rules.

## Bellwater Basin · northbound region

Added an original basin beyond Lampwick with 26 cliff masses and spurs, linked quays and stairs, 69 buildings, three moving vessels, a service slip and a two-leg packet round trip. The Godot Compatibility build uses original procedural meshes, the shared shore collision, material batches and independent terrain LOD. The town adds no external asset dependencies. Existing v1 and v2 logbooks are readable. New packet state and Bellwater recovery are optional v2 data, with no reset of starter jobs.

**Replay** — `./play.sh -- --basin-preview` is disposable. `tests/bellwater_test.gd` flies through the pilot gate from Lampwick, lands and hands over the packet, sets Bellwater recovery, cold reloads, and flies back for one settlement. Both legs were clear of contacts. Outbound took **72.15 s** and return took **67.32 s** in the fixed-step pilot replay. A full-speed test strikes a new entrance lighthouse and retains the payment ledger. All eight prior headless suites and the new basin suite passed. Headless audio retirement can still emit the existing WAV teardown warning.

**Native evidence** — 1280×720 Godot Compatibility via the existing Xvfb and Mesa llvmpipe software renderer. It passed the same round trip and contact assertion. Reported rendered primitives were 22,230 for the [wide basin](evidence/bellwater/bellwater-basin.png), 30,470 on the [airborne approach](evidence/bellwater/bellwater-approach.png), 64,338 at the [quays](evidence/bellwater/bellwater-quays.png), and 19,230 at [East Cut at night](evidence/bellwater/east-cut-at-night.png). Hardware frame pacing and human piloting were outside this verification. See the [Bellwater chart](BELLWATER_BASIN.md) for the controls, port layout and open areas for future work.

## S2 · Night Watch and Wren’s first fleet

**Build** — Godot 4.4.1 Compatibility. [Night Watch](NIGHT_WATCH.md) is an opt-in peaceful night rescue with a sheltered lee approach, a shorter exposed approach, a timed amber distress light, and a water pickup. Iona Vale, a Bellwater mechanic, staffs Wren’s new east slip when she gets home. The pier lamps, working crew, and named boat are visible in the harbour. The shared job board also shows Lanterns, Lampwick mail and crane work, the Grotto courier, and the Bellwater packet at its water desks. Existing fares, tide and starter approach rules carry over.

**Fleet and state** — Albatross and Moth have stable identities, a single piloted slot and one visible occupied berth. Swapping moves the existing craft into the chosen water cradle or cliff bay and launches the other at Iona’s slip. Parked steam is retained. Moth’s smaller span and lighter hull use the same swept contact path, with crane freight reserved for Albatross. Night Watch stage, chosen approach and fleet state are optional v2 save fields. Invalid or duplicate claims are rejected. Recovery and reload preserve the passenger. The rescue pays once.

**Proof** — `./play.sh -- --rescue-preview` boots from the normal launcher with a disposable logbook. The S2 replay exposed both offers, accepted and stood down the open approach, waited for dusk, completed the sheltered approach in 58.93 simulated seconds without shore contact, saved during search and after pickup, returned Iona, reloaded the staffed harbour, serviced at the slip and exchanged both boats. It took off and splashed down in Moth, returned to find the same Albatross in the water cradle, retrieved it and took quiet Lampwick mail through the board. Active and settled pre-S2 logbooks also passed migration. All ten headless suites passed. A pre-existing intermittent WAV teardown warning can follow successful assertions.

**Native evidence** — Godot Compatibility at 1280×720 on an existing Xvfb/Mesa llvmpipe display with isolated user data. [Shared jobs](evidence/night-watch/wrens-jobs.png), [Iona’s night signal](evidence/night-watch/night-watch-punt.png), [fleet board](evidence/night-watch/wrens-fleet.png), [Moth alongside parked Albatross](evidence/night-watch/moth-and-albatross.png), and [the staffed slip and occupied cliff hangar](evidence/night-watch/staffed-sheltered-slip.png). Human piloting, hardware frame pacing and a full open-route completion are unverified. The rescue is peaceful; there is no combat or flyable airship in this sprint.

**Next dependency** — S3 Crown passage can use the staffed Wren’s berth and existing named-craft authority when a compatible airship mooring is added.

## S3 · Crown Passage and Cormorant

**Build** — Godot 4.4.1 Compatibility. [Crown Passage](CROWN_PASSAGE.md) turns the Crown set piece into one original 89 m rigid airship. Its four propellers, gondola, mooring line and long lit trapeze give the flying boat a visible point of reference. Inertia, rudder and ballast control use the same flight loop and shore sweeps. Close the rig from astern at a safe relative speed, then take the carrier’s helm. Cormorant cast-offs, launch speed and mooring use separate interlocks. The occupied craft can lower to Iona’s slip while the airship stays made fast at Wren’s.

**Ownership** — The existing career logbook holds one optional Crown Passage record. It persists Cormorant’s pose, the Crown or Wren’s high berth, trapeze occupancy, speed and rig readiness. The same selected flying boat carries its previous cargo and steam when switching control. The other named boat remains where it was parked. Older logbooks default to the unclaimed tender at Crown. Mooring is awarded only after a slow, lined-up approach and the commissioned Wren milestone additionally records a moving recovery.

**Proof** — The normal launcher booted with `./play.sh -- --airship-preview` using disposable user data, including a direct graphical launch. All eleven headless suites passed. The native replay at 1280×720 on Xvfb/Mesa llvmpipe also passed. It flew the Crown trapeze approach, cast off, reached 86.4 km/h after an 11.15 s simulated helm transit, launched below the steam layer, matched the moving hook, rejected fast and misaligned closures, and moored at Wren’s below 14 km/h. It reloaded while Crown-moored, detached underway, latched underway, Wren-moored, and with the aircraft lowered to Iona’s slip. It hoisted the original Albatross back aboard, kept Moth in the hangar and preserved the same unpaid Lampwick manifest. The passage had zero hull contacts. Human piloting, hardware frame pacing and a full Moth sortie from the carrier are unverified. Headless replays can still emit the existing Godot WAV teardown warning.

**Native evidence** — [Launch below the envelope](evidence/crown-passage/launch-below-the-envelope.png), [closing on the moving trapeze](evidence/crown-passage/trapeze-relative-motion.png), [Cormorant made fast at Wren’s](evidence/crown-passage/cormorant-broadside.png), and [engine and rig cue recording](evidence/crown-passage/rig-and-engine.wav). Original synthesized sounds were verified in Godot’s mixer. Playback on physical speakers was outside scope.

**Next dependency** — S4 can reuse the working route, recoverable craft and habitable neutral ports. This handoff closes S3.

## S4 · Last Light Escort

**Build** — Godot 4.4.1 Compatibility. [Last Light Escort](LAST_LIGHT_ESCORT.md) adds a disclosed job at Wren’s for Cormorant and the working crew of Plover. The north lee trades distance for mist cover. The direct reach needs closer escort. Amber route lights, an original Corsair silhouette and signal call, and a single reserve whistle support the lookout’s bearing and crew-resolve cues. Breaking off ends the encounter immediately. Iona clears any rig strain at the mast or her staffed slip. A safe arrival brings Plover and its crew to Wren’s and lights Iona’s night stores.

**Files and state** — `kettle_escort.gd` owns the crossing and `kettle_escort_view.gd` presents it. Existing `lagoon.gd`, `lagoon_audio.gd`, `career.gd` and `crown_passage.gd` handle the board, sound cues, logbook and helm. The optional v2 `last_light_escort` record holds the chosen route, Plover’s progress, the reserve whistle, strain and outcome. Legacy omissions default to a quiet harbour. Settlement credits 145 scrip on the first safe debrief. Withdrawal and loss clear the rig at debrief and leave the job open for another attempt.

**Proof** — `./play.sh -- --escort-preview` launched directly in the native client with disposable data. All twelve headless suites passed through `play.sh`. The native `tests/escort_test.gd` replay completed the lee crossing in 22.33 simulated seconds with zero hull contacts, cold-reloaded underway with the whistle spent, physically moored at Wren’s, and verified the stores and one payment after reloading. A separate open-reach run withdrew, reloaded before safe mooring, received no payment and accepted quiet Lampwick mail. Focused cases covered decline, legacy migration, neutral immunity during an active challenge, exposure and loss with a temporary engine limit. User logbooks were excluded.

**Native evidence** — 1280×720 Godot Compatibility on the existing Xvfb/Mesa llvmpipe display. [Lookout and Plover in the Kettle](evidence/last-light/last-light-challenge.png), [Plover and the night stores at Wren’s](evidence/last-light/plover-home-at-wrens.png). Hardware frame pacing, human piloting, speaker playback and a completed open-reach delivery remain unverified. Godot emitted the existing ObjectDB teardown warning after successful assertions.

**Next dependency** — The campaign close can reuse the existing board, crew and logbook once its separate sprint begins.

## S5 · Far Lantern and the outer chart

**Build** — Godot 4.4.1 Compatibility. [Far Lantern](FAR_LANTERN.md) is a peaceful raft collective west of the Kettle with four connected barges, a guest berth, a chart quay, and ten original layered basalt formations. The barges, major structures and terrain use the existing swept contact path. The south lee is slower to mark and sheltered from the local crosswind. Plover’s launch stations sooner on the open reach. The first return pays 180 scrip and mounts the lit outer chart at Iona’s slip. Mail, pumps, repeat survey, drift-gauge salvage and opt-in escort remain available after the ending.

**Files and save** — `game/outer_survey.gd` defines the manifest, assigned crew, clock deadline and completion. `game/far_lantern.gd` and `game/region.gd` author the original port, route and visible results. The existing lagoon, career and harbour board handle controls and settlement. The optional v2 `outer_survey` record leaves earlier logbooks playable. One active piloted manifest shares the clock with the independent Grotto courier. The escort’s persistent stores flag keeps its original payoff visible during repeat runs, and the existing fleet and berth authorities are unchanged.

**Replay** — All thirteen headless suites passed through the normal launcher. `./play.sh -- --survey-preview` opens the unaccepted offer without reading or writing normal saves. Use `./play.sh --headless --script tests/survey_test.gd -- --survey-preview` with separate XDG data for the deterministic replay. In native Godot the lee outward leg took **45.40 s**, the open outward leg **45.82 s**, and the lee return **67.68 s**, with zero contacts across those journeys. A separate 69 m/s approach fixture struck the chart barge through swept contact. Reload preserved the pending crew assignment, the independent courier, the signed return folio on tow recovery, and the paid chart. The replay also exercised legacy S4 migration, post-finale quiet mail, repeat survey, salvage custody and an opt-in recurring escort. One fresh Jack’s career progressed through the earlier chapter handoffs with approach fixtures and carried the resulting state through the finale. Separate regression suites flew the prior chapters.

**Native evidence** — Normal launcher and fixed-step replay ran at 1280×720 through Xvfb/Mesa llvmpipe with disposable user data. [Chart quay approach](evidence/far-lantern/far-lantern-approach.png) rendered 27,050 primitives. [The chart at Iona’s slip](evidence/far-lantern/chart-home-at-wrens.png) rendered 233,982 in the existing Grotto view. Human piloting, hardware frame pacing, speaker playback and a single continuous flight across every chapter remain unverified. Some runs still emitted the existing Godot ObjectDB teardown warning after successful assertions.

**Next dependency** — This closes the planned campaign. Further fleet transfer, modular bases and the volcanic rim harbour remain expansion work.

## Post-campaign sprint · Kiln Bay

**Build** — Godot 4.4.1 Compatibility. [Kiln Bay](KILN_BAY.md) is a volcanic harbour east of Wren’s. Twelve original terrain formations create the caldera rim, staggered headlands and the low west mouth. The sheltered water runs to Ada’s terraced quay. The north vent adds lift and drift through the existing flight step. The harbour uses the terrain LOD and swept-contact paths. Its harbour houses, crane, steam works, engine cradle and Brindle were authored in the project using procedural geometry.

**Work and save** — Open the unaccepted offer from Wren’s with `./play.sh -- --kiln-preview` on disposable user data. The shared board unlocks the job after Far Lantern. The engine has its own stable ID and reuses the archive pod’s physical tether, shore queries, winch cues and release behavior. Ada accepts the engine only when both it and the plane reach the berth at water speed. Delivery pays 155 scrip once. After 18 seconds on the career clock, the workshop lights and flywheel come on, Brindle starts its harbour run and the steam slip becomes a saved tow destination. The optional v2 `kiln_recovery` record lives in the existing career with unchanged craft ownership. Older logbooks omit the job until eligible.

**Files** — `game/kiln_bay.gd` authors the port and the visible workshop states, `game/kiln_recovery.gd` owns the job state, and `game/region.gd` supplies the route and berth anchors. The existing career, lagoon, job board and tether integrate the new work through the normal controls.

**Automated proof** — All fourteen headless suites passed. `./play.sh --headless --script tests/kiln_test.gd -- --kiln-preview` with separate XDG data replays the approach, landing, attach, release, resume, tow and restoration. It verifies S5 migration, decline and stand-down, cargo and tow custody through reload, once-only payment, the fitting delay, restored service and Brindle’s movement. A separate 69 m/s approach fixture registers a 43.79 m/s normal impact at the quay and recovers to the local slip.

**Native evidence** — The normal launcher and `./play.sh --script tests/kiln_test.gd -- --kiln-preview` replay ran at 1280×720 with Xvfb/Mesa llvmpipe and disposable XDG data. Wren’s to the cradle took 45.28 simulated seconds and the engine tow took 15.45, both with zero contacts. [The caldera mouth](evidence/kiln-bay/kiln-mouth.png) rendered 44,512 primitives, [the loaded line](evidence/kiln-bay/brindle-engine-tow.png) 96,439, and [Ada’s working quay](evidence/kiln-bay/adas-works.png) 87,732. Hardware frame pacing, hands-on piloting, a high-rim flight and physical speaker playback remain unverified. Headless Godot still emits its existing intermittent ObjectDB teardown warning.

**Next dependency** — Kiln Bay’s fixed guest berth and Wren’s staffed slip provide endpoints for timed crew transfer of named craft. Each craft will need one authoritative location through transfer and reload.

## Post-campaign sprint · Wren’s to Kiln Bay crew ferry

**Build** — Godot 4.4.1 Compatibility. [The crew ferry](KILN_FLEET_TRANSFER.md) lets Nell fly the inactive named boat from Wren’s water cradle or cliff hangar to a dedicated Kiln Bay guest cradle. The player keeps the active aircraft and can follow the east pilot lights. The crew takes 36 seconds on the existing career clock. The boat flies the authored approach, gains mooring lines when secure, and has Nell on the pontoon. A local handoff in Kiln Bay puts the arriving boat under player control and leaves the outgoing boat secured in the same berth.

**Files and ownership** — `game/grotto_service.gd` extends the existing v2 inactive-craft slot to cover transit and the Kiln berth. `game/career.gd` advances arrival and validates Kiln eligibility on restore. `game/lagoon.gd` handles the fleet boards, chart and pickup. `game/grotto_rescue_view.gd` draws the same airframe in its current location and `game/kiln_bay.gd` builds the distinct fixed cradle from the new region anchor. Names and steam charges stay with the hulls. Transit reserves the only destination slot. The airborne ferry follows an authored path. The stationary hull has the same contact profile as the stored hulls at Wren’s. Older logbooks keep their original local berth records.

**Replay** — All fifteen headless suites passed. `./play.sh -- --fleet-preview` starts with Kiln Bay restored, Albatross at Wren’s slip and Moth still in the hangar. Run `./play.sh --headless --script tests/fleet_transfer_test.gd -- --fleet-preview` in separate XDG data. The test uses the fleet board to dispatch Moth, rejects a second dispatch and remote retrieval, cold-rebuilds the world en route, then flies the other aircraft to Kiln Bay and cold-rebuilds again. It verifies berth, physical hull, name, steam, mooring lines, Nell and local pickup. It also checks the alternate named hull and water-cradle origin, samples both ferry paths with shoreline probes, and rejects duplicate ownership, future departures and a reservation at an unrestored port.

**Native evidence** — The normal launcher and ferry replay ran at 1280×720 using a dedicated Xvfb/Mesa llvmpipe display and disposable logs. Moth was moored at 36 seconds. The independent Albatross approach and taxi from Wren’s took 39.12 simulated seconds with zero contacts. [Nell ferrying Moth](evidence/crew-ferry/nell-ferries-moth.png) rendered 32,552 primitives. [Moth made fast after a cold reload](evidence/crew-ferry/moth-moored-at-kiln.png) rendered 96,240. Godot reported two GL texture leaks at replay shutdown after all assertions had passed. Hands-on piloting and hardware frame pacing remain unverified.

**Next dependency** — The first timed transfer is eastbound. A return ferry can use the same ownership rules and assign a compatible empty berth at Wren’s before departure.

## Post-campaign sprint · Kiln Bay return ferry

**Build** — Godot 4.4.1 Compatibility. [The return ferry](KILN_FLEET_TRANSFER.md#send-a-boat-back-to-wrens) gives Nell an order for either Wren’s water cradle or cliff hangar from the Kiln Bay fleet board. It reserves the selected berth for 36 career seconds. The existing airframe flies the reverse corridor and the player uses westbound pilot marks, including the new east approach pair at Wren’s. Both destinations use the original stored hull and its existing local pickup behavior.

**Files and saves** — `game/grotto_service.gd` holds the destination in the inactive craft’s transit record. `game/career.gd` checks that even an overdue reservation came from a restored Kiln Bay before resolving arrival. `game/grotto_rescue_view.gd` draws the reverse track, and `game/lagoon.gd` and `game/region.gd` add the dispatch and chart. Earlier eastbound saves with no destination field still use Kiln Bay. Steam charges and the separate high berth persist.

**Replay** — All sixteen headless suites passed. `./play.sh -- --return-ferry-preview` opens the unaccepted order at Kiln Bay on disposable data. `tests/return_ferry_test.gd` dispatches to the hangar and rebuilds its occupied scene after cold reload. The water-cradle case advances through a live westbound flight in the other boat, reloads the moving ferry and destination reservation, approaches and retrieves Moth from Wren’s, then reloads the exchanged fleet. It checks previous eastbound saves, invalid same-port routes, dispatch against an unrestored port, and attempted duplicate orders.

**Native evidence** — The normal launcher and the return replay passed on a dedicated 1280×720 Xvfb/Mesa llvmpipe display with disposable data. The active Albatross took 64.32 simulated seconds from Kiln Bay to Iona’s slip with zero contacts. [Nell flying west](evidence/return-ferry/nell-flies-home.png) rendered 159,980 primitives. [Moth in Wren’s water cradle after cold reload](evidence/return-ferry/moth-back-at-wrens.png) rendered 279,044. Godot repeated the GL texture leak warning at replay shutdown after all assertions passed. Hands-on piloting and hardware frame pacing remain unverified.

**Next dependency** — The existing named fleet can now make both crossings. Additional ports or movable bases need explicit destination berth compatibility and occupancy while an assigned boat is travelling.

## Cohesion sprint · Opening evening at Wren’s

**Build** — The [updated GDD checkpoint](GDD_CHECKPOINT.md) compares the authored campaign and working fleet against the original briefs. Lanterns is available through **J**, then **Enter** or **F**, and uses the original career transition, payout and logbook. The normal chase view widens around a loaded line. Wren signals the incoming tender after settlement. Far Lantern’s chart desk, freight and repair decks gained distinctive fittings and deck activity. Ada’s works gained a service porch and warm local light. Cargo rules, collision geometry and flight tuning remain under the existing systems.

**Replay** — `./play.sh --headless --script tests/cohesion_test.gd -- --no-save` with isolated XDG data starts with a fresh logbook at Jack’s, flies the loaded Crown handoff, lands and fits the lift at Wren’s, checks a missed opening from a disposable branch, resumes the original evening, reaches the pod, restores the physical tow, checks assisted recovery from a second disposable branch, resumes the saved tow and settles once before dispatching the lift courier. The reference run completed with zero shore contacts.

**Regression and matched approaches** — All sixteen existing headless suites passed, including moving airship recovery and both ferry directions. In matched Godot Compatibility views at 1280×720, the 30-frame software-rendered means were 108.4 → 119.2 ms at Far Lantern and 90.8 → 88.7 ms at Kiln Bay. These are short llvmpipe samples, with other verification processes running during the after pass. They show a Far Lantern cost to investigate on player hardware and do not establish hardware frame pacing. The viewpoints use career clock 203 s, Far Lantern camera at (−1048, 29, −514) pointing toward (−1190, 20, −576), Kiln camera at (1067, 45, −239) pointing toward (1176, 13, −302), and the HUD and player aircraft hidden for comparison. [Far Lantern before](evidence/cohesion/before-far.png) · [Far Lantern after](evidence/cohesion/after-far.png) · [Kiln Bay before](evidence/cohesion/before-kiln.png) · [Kiln Bay after](evidence/cohesion/after-kiln.png).

**Native opening evidence** — Godot 4.4.1 Compatibility on a dedicated Xvfb llvmpipe display passed the continuous route and the 1280×720 board and HUD fit assertions. Use the same replay command without `--headless`, adding `--resolution 1280x720` before `--script` and `--captures=/tmp/slipway-opening` after `--` with an existing output directory. The fresh route and recovery branches used disposable saves. The three moments are [Jack’s dawn chase](evidence/cohesion/jack-dawn-chase.png) and [postcard](evidence/cohesion/jack-dawn-postcard.png), [first-dusk loaded tow](evidence/cohesion/loaded-tow-chase.png) and [postcard](evidence/cohesion/loaded-tow-postcard.png), and [Wren’s night arrival](evidence/cohesion/wrens-night-chase.png) and [postcard](evidence/cohesion/wrens-night-postcard.png). The [native mixer recording](evidence/cohesion/opening-mix.wav) includes the opening flight and harbour cues during the fixed-step replay. It uses Godot’s dummy output driver and does not verify physical speaker playback. Manual piloting and hardware frame pacing remain open; wider harbour characterization still needs more than the localized deck and workshop pass.

## Kiln expansion · Read the bay

The south shoulder now has a surveyed approach and visible forecast on Ada’s board, while the western lights remain available in darkness. The disposable native Compatibility replay cleared the western night landing and Moth’s south flight with zero contacts. Use `./play.sh --headless --script tests/kiln_approaches_test.gd -- --kiln-preview` with isolated XDG data. [Western approach](evidence/kiln-expansion/kiln-mouth.png) · [South shoulder](evidence/kiln-expansion/south-shoulder.png). Native hardware comparison is pending a physical GPU; `tests/kiln_benchmark.gd` is the repeatable graphical harness. The route figures describe the measured replay, not every player approach.

## Kiln expansion · The Night Shift and working berths

**Build** — Godot 4.4.1 Compatibility. The [Night Shift](KILN_BAY.md#the-night-shift) extends the existing bay after Wren’s outer-chart finale and Brindle’s engine repair. The western pilot route carries a 480 kg Albatross manifest. At Kiln, Mara offers a sheltered tow or a separately accepted daylight-lull pickup. The return folio opens Ada’s covered service slip. Repeat freight and workshop tow suit Albatross, gauge delivery and signed-return work suit Moth, and Cormorant has a slower bulk configuration and its own fixed high mast. The original guest cradle and crew ferries remain independent.

**Files and saves** — `game/kiln_chapter.gd` keeps the optional v2 career field, durable tow identity, accepted route and handoff stage. `game/career.gd` validates eligibility and settles from that state. `game/lagoon.gd` integrates the board, active bearings, water and mast controls. `game/kiln_bay.gd`, `game/kiln_recovery.gd` and `game/region.gd` provide the fixed layout, weather constraint, lights, working port kit and simple local solids. `game/crown_passage.gd` persists Kiln mooring and continues to own the single rig and latched hull. `game/lagoon_audio.gd` adds positional source clips for the boiler, blowoff and hoist. `art/kiln-expansion/build.py` rebuilds the editable Blender kit and the three compact meshes under `game/assets/kiln-expansion/`.

**Replay** — Launch `./play.sh -- --fleet-preview` to try the chapter with a disposable career. `tests/kiln_chapter_test.gd` flies the parts manifest into Kiln in 46.88 simulated seconds with zero contacts, checks a closed window and the exposed opt-in, diverts to the lee and reloads the grappled condenser. It tows to the quay and flies the folio home for one settlement. It also taxis into the covered slip, sets and reloads the recovery berth, verifies the Moth and repeat manifests, and strikes a covered-slip support in a maximum-speed swept update. `tests/kiln_mast_test.gd` seeds commissioning, flies Cormorant from Wren’s to Kiln in 82.37 simulated seconds with zero contacts and reloads underway and at the mast. It settles the bulk load once, lowers Albatross and reloads the separate berth and boat before hoisting it again. Invoke either with `./play.sh --headless --script tests/<name>.gd -- --fleet-preview` under isolated XDG paths.

**Native evidence** — The normal launcher, Night Shift and loaded mast ran in a separate 1280×720 Godot window with Mesa llvmpipe. [Boiler-parts approach](evidence/kiln-expansion/boiler-parts-approach.png) · [Ada’s covered slip](evidence/kiln-expansion/commissioned-slip.png) · [Cormorant at the high mast](evidence/kiln-expansion/cormorant-at-kiln.png) · [The Lashings at night](evidence/kiln-expansion/lashings-night.png) · [Night port mixer recording](evidence/kiln-expansion/kiln-night-mix.wav). The recording used Godot’s dummy output and verifies the internal mix. An earlier mast replay logged an ObjectDB shutdown warning. The final native rerun exited cleanly. The Moth flight through the shoulder and the gauge handoffs have separate automated proof. Exposed acceptance and diversion were exercised, with the live condenser retrieval flown through the sheltered route.

**Regression and hardware timing** — All twenty headless suites passed, including the continuous opening flight, both ferry directions, shores and moving airship recovery. The matched 1280×720 benchmark reported an RTX 3060 with NVIDIA driver 595.112.07 and VSync disabled. Three 600-frame runs per viewpoint gave Far Lantern medians of **1.04–1.09 ms** and p95 **1.55–1.63 ms**. Kiln Bay measured **1.11–1.22 ms** and p95 **1.71–1.99 ms**. The separate Kiln chase sweep measured **1.30–1.36 ms** and p95 **2.06–2.22 ms**. The fixed views averaged 262 and 474 draw calls respectively. These are frame intervals for the harness with fixed simulation state, separate from the shorter software smoke run and separate from live-flight frame pacing. [RTX 3060 raw results](evidence/kiln-expansion/rtx3060-frame-timing.txt) · [llvmpipe smoke](evidence/kiln-expansion/llvmpipe-frame-timing.txt).

**Remaining validation at this checkpoint** — The full exposed payout and continuous gauge career are covered by the follow-up below. Manual piloting and speaker playback remain deferred. The benchmark has current hardware samples for both ports, with no pre-expansion hardware sample.

## Kiln expansion · Close the flight proof

**Build** — Godot 4.4.1 Compatibility. `tests/kiln_end_to_end_test.gd` runs both jobs through the normal lagoon flight, berth and board controls. `game/career.gd` shows the recovery amount at Mara’s crane. `game/lagoon.gd` clears the completed gauge chart at Iona’s handoff, keeping the harbour actions readable in the payout frame. The save format is unchanged. [Replay commands](KILN_BAY.md#continuous-flight-replays).

**Exposed condenser** — On a disposable career, Albatross flies the parts to Ada, waits afloat for the lull, accepts the exposed recovery, flies out and lands on open water, and tows the loaded line back through the west mouth. It reloads the same attached cradle in the bay and collects **130 scrip** once. The same career flies the folio home and commissions the berth. From exposed acceptance through commissioning the replay took **210.97 simulated seconds** with **zero contacts**. [Line under load](evidence/kiln-expansion/exposed-condenser-on-the-line.png) · [Mara’s settlement notice](evidence/kiln-expansion/exposed-condenser-paid.png).

**Moth gauge dispatch** — Commissioning is the setup fixture. The replay takes Moth from the Wren’s fleet board, accepts the **85 kg** dispatch, opens the **Q** chart and flies through the shoulder while the daylight lull is open. It descends over the basin toward open water to the west, taxis back to Mara and reloads the same aircraft and **16 kg** signed return manifest from disk. It then flies west to Iona and earns **55 scrip** once. It took **135.20 simulated seconds** to reach Mara and **226.93 seconds** for the full replay with **zero contacts**. [Loaded shoulder crossing](evidence/kiln-expansion/moth-gauges-over-south-shoulder.png) · [Gauge payout at Wren’s](evidence/kiln-expansion/moth-gauges-home-at-wrens.png).

**Verification and next dependency** — Both paths passed headless and through the normal launcher in separate 1280×720 native windows on dedicated Xvfb/Mesa llvmpipe displays. The Kiln approaches, original chapter, high mast and both ferry directions passed headless regression checks. These routes close the outstanding automated Kiln flight gates. Manual piloting remains deferred.
