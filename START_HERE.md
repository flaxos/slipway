# Slipway & Spire — The Crown Run and Lanterns in the Kettle

Play the first cargo-and-salvage chapter:

    ~/games/slipway-and-spire/play.sh

At Barnacle Jack’s, **F** is the universal context action (loading, delivering, grappling, reeling, packets, surveys, public slips and Cormorant mooring); legacy keys (**V**, **Z**, **H**, **B**, **Y**, **U**) still work. The bottom-center action pill shows the active verb and can also be clicked with the mouse, **J** opens the clickable harbour board (browse with mouse, **↑/↓ + Enter**, or row keys), **M** opens the interactive **Archipelago Chart Table** (click any port to pin a custom compass bearing, read live tide/shoulder forecasts, view your single-berth fleet ledger, and dispatch Nell in your parked second aircraft), and **Tab** opens **Workshop & Outfitting** (including **`9` · Wren’s Base & Gyro**) at Barnacle Jack’s, Wren’s Grotto, or working Kiln Bay slips to spend scrip on Pre-Surge Relics, paint liveries, hull repairs, Guild Care Bonuses, and physical Wren’s Grotto base upgrades. Hold **W** to add throttle and **S** to reduce it; throttle stays where you leave it. **↑/↓** pitches, **A/D** turns and **Space** handles on-foot hop, Carrier broadside, and deck gun fire (full throttle fires Green-Throttle overdrive when loaded; the bottom-right gauge tracks carried Cable Spools). **C** switches to a wide postcard camera. **R** calls a tow to Jack’s with stowed cargo intact. A pod on the line stays afloat where you left it. Cliffs and major harbour structures stop the hull or a wingtip on contact. A light scrape keeps some forward motion. After a hard strike, turn clear or press **R**.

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
    ./play.sh --headless --script tests/ux_clarity_test.gd -- --no-save
    ./play.sh --headless --script tests/flight_feel_test.gd -- --no-save
    ./play.sh --headless --script tests/workshop_test.gd
    ./play.sh --headless --script tests/living_kiln_test.gd
    ./play.sh --headless --script tests/chart_dispatch_test.gd
    ./play.sh --headless --script tests/breach_squall_wingman_test.gd
    ./play.sh --headless --script tests/port_orlov_test.gd
    ./play.sh --headless --script tests/sovereign_tavern_test.gd
    ./play.sh --headless --script tests/regatta_postcards_test.gd
    ./play.sh --headless --script tests/outpost_charter_test.gd
    ./play.sh --headless --script tests/crown_bases_test.gd
    ./play.sh --headless --script tests/grand_biomes_test.gd
    ./play.sh --headless --script tests/aerial_rigging_test.gd
    ./play.sh --headless --script tests/carrier_onfoot_test.gd
    ./play.sh --headless --script tests/pirates_harpoon_test.gd
    ./play.sh --headless --script tests/living_world_economy_test.gd
    ./play.sh --headless --script tests/sky_fortress_siege_test.gd
    ./play.sh --headless --script tests/controls_gui_depth_test.gd
    ./play.sh --headless --script tests/lifelines_test.gd
    ./play.sh --headless --script tests/playable_contraptions_test.gd
    ./play.sh --headless --script tests/cascading_lifelines_test.gd
    ./play.sh --headless --script tests/sky_tugboat_test.gd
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

## Kiln Bay · The Night Shift & Mara’s Ferry Evening

Run `./play.sh -- --kiln-evening-preview` (or `./play.sh -- --fleet-preview`) for a disposable late-afternoon start at Iona’s slip while Mara’s harbour ferry *Cinder Bell* holds outside the Kiln caldera waiting for Ada’s cold recovery slip. Open **J → 8** for two ways to solve the same evening crisis:

- **Albatross (`1`, west pilot lights):** Carry 480 kg of boiler parts through the west mouth to Ada’s quay (+105 scrip), then tow Mara’s condenser cradle (sheltered lee or daylight exposed plume) to wake the hoist and bring *Cinder Bell* in.
- **Moth (`2`, South Shoulder ridge):** Swap to Moth (`K`), load Mara’s 85 kg express hoist relay, and race over the daylight South Shoulder ridge (`Q`) to Ada’s quay (+125 scrip) to fire the slip immediately.

When the hoist wakes, hear the winch and ferry horn, watch the lantern-strung **Ferry Walkway** light up, see *Cinder Bell* steam inside and lower her gangplank, and find Mara’s crew waiting on the lit walkway on every return visit—alongside character radio/quayside cards (Jack, Wren, Iona, Ada, Mara, Nell, Plover), Ada’s covered slip, repeat freight/tows, Moth’s gauge dispatch, and Cormorant’s bulk run. [Night Shift routes, controls and benchmark](docs/KILN_BAY.md#the-night-shift).

## Workshop, Relics & Hull Care

While stopped afloat at Barnacle Jack’s, Wren’s Grotto, or a working Kiln Bay slip, press **Tab** (or click the **Workshop** pill / Job Board quick-bar link) to open **Workshop & Outfitting**:

- **Pre-Surge Relics (`1`–`3`):** **Piezothermal Boiler Core** (120 scrip; 2.2× steam recharge, slower burn & glowing boiler pipes, +110 kg nose mass), **Cavitating Step-Foils** (95 scrip; early `ON STEP`, -38% water drag, visible brass step-foils & softer touchdowns, -4% top speed), and **Harmonic Supercharger** (155 scrip; +16% radial thrust for heavy freight climbs). Owned relics toggle free between fitted and stowed.
- **Paint Liveries (`4`–`6`, `0`):** **Adriatic Cobalt** (70 scrip), **Charter Brass Ochre** (85 scrip), **Corsair Sun-Crimson** (110 scrip), and **First Light Vermilion** (free restore). Liveries repaint both active and stored fleet craft live and persist across reloads.
- **Hull Care & Guild Care Bonus (`7`–`8`):** Smooth splashdowns build a streakable **Guild Care Bonus** pot (+15 / +20 streak scrip, up to 120) claimable at the Workshop (`8`). Heavy splashdowns (-10%) and shore contacts (-6% light / -22% hard) wear the hull; below 80% hull adds water drag and trims thrust. Repair to 100% (`7`) for scrip, or take a free Guild emergency patch to 85% if short on scrip.

Try a disposable session at Wren’s with `./play.sh -- --lampwick-preview` or `./play.sh -- --fleet-preview`, or run `tests/workshop_test.gd` with an isolated `XDG_DATA_HOME`.

## Archipelago Chart Table, Crew Dispatch & Wren’s Home Base (Phase E1)

- **Archipelago Chart Table (`M`):** Open anytime in plane mode (or click `[M] Chart` at harbour) to view all nine ports, Kettle tide & Kiln South Shoulder windows, Cormorant’s berth, and your active/parked craft. Click any port on the chart to pin a custom compass bearing (clears automatically on arrival or with `0`).
- **Nell’s Crew Dispatch (`1`–`3` inside Chart Table):** Once Iona staffs Wren’s sheltered slip, dispatch Nell in your parked second flying boat on timed runs (**Lampwick Mail Shuttle** 65 s / +50 scrip, **Bellwater Packet Express** 90 s / +85 scrip, or **Kiln Bay Steam Freight** 80 s / +110 scrip). Your parked boat physically vacates its berth while Nell flies it across the live chart and returns with a Radio Card & payout on `career.clock`.
- **Wren’s Grotto Base Upgrades & Optical Horizon Gyro-Sphere (`Tab → 9`):** Invest scrip into three visible 3D structures on Wren’s cliffside (**Geothermal Boiler Tap** 140 scrip — auto-pressurizes Flash-Steam to 100% afloat at Wren’s + 25% local recharge; **Submerged Marine Railway** 165 scrip — halves hull repair costs everywhere & patches +15% free on berthing at Wren’s; **Seismic & Barometric Array** 190 scrip — rotating upper-terrace crown, live chart telemetry & +25% Nell dispatch payouts) plus the 4th Pre-Surge Relic (**Optical Horizon Gyro-Sphere** 145 scrip — golden nose dome dampening 65% of crosswind and volcanic thermal drift).

Try `./play.sh -- --kiln-evening-preview` or `./play.sh -- --fleet-preview` for a disposable staffed-hub session, or run `tests/chart_dispatch_test.gd` on an isolated `XDG_DATA_HOME`.

## Blink-Island Seismic Breaches, Passing Squalls & 3D Wingman Escort (Phase E2)

- **Disposable preview:** Run `./play.sh -- --breach-preview` to start at Wren’s Grotto in a stormy late afternoon (`clock = 1112 s`, passing rain squall, all three Wren’s Base upgrades built, and an active **Glassbell Guyot** Blink-Island breach emerging 475 m NE) without touching your normal logbook.
- **Blink-Island Seismic Breaches:** Once Iona staffs Wren’s Grotto, ephemeral volcanic sea-stacks periodically breach out of open water (**Sunken Exchange Shoal**, **Glassbell Guyot**, and **Salt-Spire Vent**) on a deterministic 260 s shared-clock cycle (35 s warning -> 140 s active window). Building Wren’s **Seismic & Barometric Array** triggers a 35 s early-warning **Wren Radio Card** and plots the tremor on the **Chart Table (`M`)**; clicking the pulsing breach ring pins your compass straight to the steaming caldera. Splash down inside the perimeter buoys (`<= 43 km/h`, within `24 m`) and press **F** to winch the glowing **260 kg Pre-Surge Vault Capsule**, then crack it at Wren’s Grotto (**F**) for **+165 scrip** (**+190 scrip** if Nell flies **Cover** overhead!).
- **Dynamic Passing Squalls:** Periodic coastal squall fronts bring slanted rain streaks, filtered rain audio, amplified open-sea swell chop (while sheltered harbour coves stay calm), and stronger crosswinds aloft—mitigated 65% by fitting the **Optical Horizon Gyro-Sphere**.
- **3D Wingman Escort (`U`):** Press **U** (in flight, afloat, or via the Chart Table header pill) to launch Nell physically flying your parked second hero boat (Albatross or Moth, repainted in your active Workshop livery!). Your parked boat vacates its berth while Nell flies with you (zero craft duplication, locking swaps and off-screen dispatches until she returns). Press **U** to cycle **Echelon** (starboard formation / protective hover orbit) → **Cover** (orbits your water or active Blink-Island crater dropping parachuted amber illumination flares and adding **+25 scrip** vault cover bonus) → **RTB** (returns and re-docks physically at her home berth).

## Port Orlov (Brass Charter Citadel), Red-Pennant Corsairs & Green-Throttle (Phase E3)

- **Disposable preview:** Run `./play.sh -- --orlov-preview` for a golden-afternoon disposable start inside **Port Orlov’s** fortified basalt sea-cave cove on the NW rim (`clock = 212 s`, twin-track steam funicular running, **Cormorant** moored overhead at Orlov’s 118 m Crown sky mast, and all 3 Wren’s Base upgrades built) without touching your normal logbook.
- **Two Contrasting Arrivals:** Fly Albatross or Moth through the yellow Slipway Truce bell-buoys into the **Sea-Level Fortified Cave Slipway** (public slip `F`/`H`, Workshop `Tab`, and Factor Vance’s Job Board `J`), OR pilot **Cormorant** above the clouds (`M` cycles `Crown → Wren’s → Kiln → Orlov`) to make fast at the **118 m Orlov Crown Mast** and haul `+240 scrip` Brass Charter bulk consignments (`F`) or lower/hoist your flying boat (`B`/`Y`).
- **Peaceful vs Explicit Opt-In Contested Contracts (`J` at Port Orlov):**
  - `1` **Naphtha Valve Manifest (`380 kg`, `+145 scrip`)** — 100% peaceful sea-level run to Wren’s Grotto with zero hostiles.
  - `2` **Red-Pennant Blockade Run (`320 kg`, `+215 scrip` + `+35 scrip` Nell Intercept bonus, `[CONTESTED · OPT-IN · TRUCE SAFE]`)** — spawns **Captain Sera** in her sun-faded crimson Red-Pennant Skimmer outside the 145 m Slipway Truce buoys (respecting neutral truce rings and pilots in water per *The Articles of the Pennant*). Outrun her with Flash-Steam / Green-Throttle, OR launch Nell (`U` → **Intercept**) so she peels Sera off in 3D flight for the `+35 scrip` escort bonus!
- **Spark-Spiked "Green-Throttle" Brim-Naphtha (`3` at Port Orlov or `G` in Workshop once Orlov is visited, `35 scrip`):** Dopes your Flash-Steam boost (`Space`) with emerald volcanic sulfur-salts for **+18% emergency thrust** and vivid emerald exhaust flames (with mild 3% cylinder fouling when a doped tank empties).
- **Archipelago Chart Expansion (`M`):** Port Orlov joins the NW rim of the Chart Table alongside a live crimson `CORSAIR · SERA` marker during active Blockade Runs and a **4th Nell Crew Dispatch Route** (`4 · Port Orlov Naphtha Shuttle`, `75 s`, `+125 scrip` / `+156 scrip` with Seismic Array).

## Sovereign-6 Heavy Sea Clipper, The Bent Prop Tavern & Dual-Crew Squadron (Phase E4)

- **Disposable preview:** Run `./play.sh -- --clipper-preview` for a golden-morning disposable start at Wren’s Deep Lagoon Buoy piloting the four-engine **Sovereign-6 Sea Clipper** (`clock = 205 s`, all 3 Wren’s Base upgrades built, Port Orlov visited, **Albatross** moored visibly at the Deep Lagoon Buoy, **Moth** in the cliff hangar, **Cormorant** at the high mast, and **Tomas** hired alongside **Nell**) without touching your normal logbook.
- **3rd Hero Aircraft — *Sovereign-6 Sea Clipper* (`sovereign.glb`):** Commission at *The Bent Prop* Tavern or Wren’s Aviators’ Mess (`T → 1`, `380 scrip`) once Iona staffs Wren’s Grotto. Features four spinning radial propellers, twin-deck glowing saloon portholes, Dornier sea-wing sponsons, deep booming quad-diesel audio, live Workshop livery & Gyro/Step-Foil mounting, and her own **Deep Lagoon Buoy** berth outside Wren’s cove (swap aboard via `F` at the buoy or `K → 5` on the Fleet Board with strict zero-duplication craft ownership).
- **Heavy Consortium Mega-Freight (`T → 3` / `4`, requires Sovereign-6):** Haul **1,100 kg Port Orlov Twin-Turbine Manifolds** (`+265 scrip`) and **1,150 kg Kiln Caldera Dredge Boilers** (`+245 scrip`) that smaller hulls cannot lift.
- ***The Bent Prop* Tavern & 2nd Pilot Tomas (`T` at Barnacle Jack’s or Wren’s Grotto):** Visit the lantern-lit floating tavern beside Barnacle Jack’s (complete with spinning bent-propeller gable sign) to buy a `15 scrip` round of spiced rum for neutral-truce rumors from **Captain Sera**, **Jack**, **Mara**, and **Factor Vance** (including the next Blink-Island breach site!), or hire **Tomas** (`T → 2`, `160 scrip`) to run an independent **Chart Table Dispatch** simultaneously while **Nell** flies 3D Wingman (`U`) or her own route—earning a **+30% heavy-hold payout bonus** whenever Tomas flies Sovereign-6!

## The Verdigris Cup, Gannet Mk.II Skimmer & Archipelago Postcard Expedition (Phase E5)

- **Disposable preview:** Run `./play.sh -- --regatta-preview` for a sunlit airborne start slicing toward Gate 1 of **The Verdigris Cup · Lagoon Sprint** in the crimson-and-brass **Gannet Mk.II Skimmer** (`clock = 218 s`, checkered sea-pylons & glowing golden aerial hoop dead ahead, Captain Sera flying Gold pace, all 5 squadron aircraft unlocked, normal player save untouched).
- **4th Hero Aircraft — *Gannet Mk.II Skimmer* (`gannet.glb`):** Commission from the Verdigris Cup board (`T → 6 → 3`, `290 scrip`) to moor a Porco Rosso / Schneider Trophy twin-float racer at **Jack’s Racing Slip** north of *The Bent Prop*. Swap aboard via `F` at her slip or `T → 6 → 3` with strict single-craft mutual exclusion (`hull_mass = 2,450 kg`, `wing_area = 34`, sharp `1.24×` turn authority, high-rev `1.36×` 4-blade nose prop audio, live Workshop livery & Gyro/Step-Foil mounting).
- **The Verdigris Cup Pylon Racing Circuit (`T → 6 → 1` / `2`):** Fly two authored aerial circuits—**Lagoon Sprint** (5 gates, Gold `< 1:08` / `+120 scrip`) and **Caldera Ridge Cup** (6 gates, Gold `< 1:38` / `+185 scrip`)—against **Captain Sera’s** live crimson pace-plane through twin checkered sea-pylons and pulsing golden aerial hoops (`X` withdraws cleanly; repeat finishes pay `+25 scrip` without double-paying medal purses; personal bests and medals persist across reloads).
- **6-Landmark Archipelago Postcard Expedition (`P` within `280 m`, works in flight and `C` Postcard Camera):** Stamp all 6 iconic landmarks (**Barnacle Jack’s & The Bent Prop**, **Wren’s Cliffside Grotto**, **Crown Relay Spire**, **Far Lantern Raft Collective**, **Kiln Bay & Cinder Bell**, and **Port Orlov Citadel**) for `+45 scrip` each plus a **+150 scrip Master Pilot commendation** from Wren on the 6th stamp, tracked live on both the Regatta board (`T → 6`) and the 5-ship **Archipelago Chart Table (`M`)**.

## Wayfarer Mobile Outpost Barge, CSS Ironwake Crown Dirigible & Guild SOS Flares (Phase E6)

- **Disposable preview:** Run `./play.sh -- --outpost-preview` for a sunlit deep-water staging session alongside your anchored **Wayfarer Mobile Outpost Barge** (with its **Modular Salvage Derrick** mounted at **Orlov Shelf**, yellow Slipway Truce buoys deployed, and the Brass Charter twin-hull dirigible **CSS Ironwake** patrolling the 108 m Crown layer overhead) without touching your normal player save.
- **Relocatable Floating Outpost — *Wayfarer* (`Tab → 9 → 5`, `320 scrip`; *Modular Salvage Derrick* `Tab → 9 → 6`, `180 scrip`):** Move *Wayfarer* anytime via the **Archipelago Chart Table (`M → 5`)** between 4 deep-water anchorages (**Kettle Lee**, **Orlov Shelf**, **Kiln Sound**, **Bellwater Sound**) on a live `45 s` ocean transit (`career.clock` persisted across reloads). Wherever anchored, press **F** to moor, top up Flash-Steam to `100%`, receive a free **+20% hull patch**, and bind `R` tow recovery dynamically to *Wayfarer’s* current anchorage; open **Workshop (`Tab`)** in deep water; shelter inside her **100 m Slipway Truce** buoys; and with the **Modular Salvage Derrick**, crack **Blink-Island Pre-Surge Vaults** right at the barge while cutting **Nell & Tomas** dispatch transit times by **20%**.
- **Crown-Layer Brass Charter Twin-Hull Dirigible (*CSS Ironwake*):** Cruises a live 108 m Crown trade loop between Port Orlov and Crown Relay (plotted on the Chart Table `M` as `IRONWAKE · MAIL`, clickable to pin). Form up aloft within `58 m` astern and press **F** to snag a dangling **120 kg Crown Sky-Mail Bag** on the fly, delivering it afloat to Wren’s Grotto, Port Orlov, or *Wayfarer* for **+155 scrip**.
- **Opt-In Guild Acoustic Distress Flare Rescues (`M → 6 · Answer SOS`):** Explicitly opt into open-sea distress calls across three channels (**Kettle South Shoal**, **West Drift Channel**, **East Caldera Reach**), spawning a bobbing survival raft beneath a glowing crimson-amber parachute flare. Splash down (`<= 29 km/h`) and press **F** to bring the downed freelancer aboard (`180 kg`), delivering them to Wren’s Grotto or *Wayfarer* for **+175 scrip** (**+220 scrip** if **Nell** orbits overhead in `U` **Cover** mode; `X` stands down cleanly anytime).

## Archipelago Mesa Overhaul, Volcanic Sea Caves & Buildable Crown Outposts (Phase E7)

- **Disposable preview:** Run `./play.sh -- --crown-bases-preview` to start airborne lining up on **Kiln Crown Hilltop Airfield** in golden afternoon light (`clock = 216 s`, Kiln Bay & Wren’s staffed, active Crown Express pouch aboard, and **Kiln NW Mesa** graded pad built so you can touch down `ON RUNWAY`, develop Crown Outposts, and chart sea caves immediately) without touching your normal player save.
- **Archipelago-Wide Earth-and-Basalt Mesas & Amphibious Hilltop Airfields (`ON RUNWAY`):** Wren’s Grotto, Kettle Rim, Lampwick Bluff, Kiln Bay, Bellwater Ranges, and Port Orlov now feature stepped volcanic earth-and-basalt mesas with flat green buildable tops and sculpted coastal crags. Descend onto any flat Crown strip (**Kiln Crown Airfield**, **Wren’s Crown Airfield**, **Orlov Crown Airfield**, or your own built mesa pads) to touch down on amphibious wheels (`ON RUNWAY`), brake sharply by cutting throttle (`S`), and launch right back off the cliff with full STOL wheel acceleration.
- **Player-Buildable Modular Crown Mesa Outposts (`Tab → 9 → 7` or `F` on a plateau):** Claim and develop **3 flat-top mesa sites** (**Kiln NW Mesa**, **Kettle Rim Plateau**, **Bellwater Bluff**, all plotted as clickable diamond pins on the Chart Table `M`) across **4 persistent 3D tiers** each:
  - **Graded Runway Pad (`140 scrip`):** Builds a lit plateau strip & windsock, enabling `ON RUNWAY` landings with `100%` Flash-Steam recharge & free `+20%` hull patching on `F`.
  - **Crown Field Hangar (`160 scrip`):** Builds a cliffside hangar unlocking the full **Workshop (`Tab`)** right atop the plateau.
  - **Crown Airship Mast (`210 scrip`):** Raises a 36 m illuminated mooring spire adding **`+15%` to all Nell & Tomas Chart Table dispatch payouts** per built mast (stacking up to `+45%` across all 3 mesas).
  - **Crown Settlement (`190 scrip`):** Builds timber cottages, a rotating windmill, and lantern walkways, awarding a **`+45 scrip` Charter Inauguration Grant** and raising **Crown Plateau Express Airmail** fares by **`+25 scrip`**.
- **Crown Plateau Express Airmail & Navigable Volcanic Sea Caves:** Land on any public or built Crown strip and press **`F`** to load **110 kg Crown Express Airmail** to another hilltop airfield (`+150 scrip`, or `+175 scrip` with any Crown Settlement built; `X` cancels cleanly). Boat inside the **3 sculpted Volcanic Sea Caves** (**Kiln Caldera Grotto Cave**, **Wren’s Smuggler Cave**, **Bellwater East Sea-Cave**) and press **`F`** beside the pulsing brass chart buoy for **`+55 scrip`** per charted cove.

## Grand Archipelago Reboot · 4 Biomes, Aerial Rigging, 310 m Carriers, On-Foot Walk, Sky-Piracy, Living World & Dreadnought Siege (Milestones R1–R6)

Try any pillar immediately on a disposable save (leaving your normal logbook untouched):

    ./play.sh -- --no-save               # Sunbreak Shoals: vivid blue sky, turquoise water, yellow sand, weathered pontoon homes, gulls, hearth smoke & Burnished Brass HUD
    ./play.sh -- --grand-world-preview   # Caldera Hot Springs: colossal stitched Solstice Thermal Balloon Sky-Hub (290 m) with moored airships & landable timber deck
    ./play.sh -- --rigging-preview       # Aerial Rigging (I) & Fly-the-Line Cable Towing (N): 8 buildable contraptions incl. Flak Turrets, Steam Beacon Masts & 175 m balloons
    ./play.sh -- --carrier-preview       # Colossal 310 m Carrier Airship CSS Sovereign Dawn: moving-deck ON RUNWAY landings, Carrier Helm (H) & On-Foot Deck Walk (E)
    ./play.sh -- --pirate-preview        # Red-Arch Pirate Reef: Manual Nose Guns (Ctrl/LMB), Multi-Purpose Harpoon (Shift/RMB) & Gunner Bram (,) vs Red-Pennant raiders
    ./play.sh -- --living-world-preview  # Full Living Archipelago Showcase: upgraded weathered 310 m Carrier, Brass Flak Defense Turret rig, 4-Biome Carrier Trade (V) & On-Foot Deck Gunnery (E -> F)
    ./play.sh -- --siege-preview         # 195 m Pirate Sky-Dreadnought Siege ("The Ironhook"): 6-Gun Carrier Broadsides (H -> Space), Harpoon balloon severing & On-Foot Hangar Refit (E -> F)
    ./play.sh -- --lifelines-preview     # Lifelines (UAT): airborne approaching Kiln Bay with 2 weighted cable spools aboard, boost removed, grounded rigging & 3 stranded islands
    ./play.sh -- --contraptions-preview  # Phase L2 Playable Contraptions: Sulfur Basin pontoon->rim zip-line (E -> F), balloon above Caldera Bathysphere (Shift hoist), Windmill Winch & Silent Glide
    ./play.sh -- --awakened-archipelago-preview # Phase L3 Cascading 4-Biome Lifelines: 4/6 restored, Ferry Barges, Floating Drydock in outer biomes & Solstice Exchange approach
    ./play.sh -- --tug-preview             # Phase L4 Sky-Tugboat Physics: Glider-Barge hitched approaching Kiln Crown Airfield (G release) & balloon ready for Shift tug

- **4 Contrasting Regions on a Live Spatial Biome Engine (R1):** Fly seamlessly across **Sunbreak Shoals** (safe haven · azure sky, emerald-turquoise water, yellow sand beaches, wooden pontoon villages), **Caldera Hot Springs** (golden thermal haze, steaming mineral pools, 450 m cliffs & the tethered **Solstice Thermal Balloon Sky-Hub**), **Red-Arch Pirate Reef** (terracotta sandstone arches, deep cobalt sea & Corsair coves), and **Cloud-Deck Citadel** (alpine sky above a billowing cloud sea, 550 m brass spires & **Highspire Citadel’s** 420 m deck), all framed in a **Burnished Brass & Dark-Iron** HUD & 4-quadrant Grand Chart Table (`M`).
- **Hands-On Aerial Rigging, Pulleys, Lifts & Hot-Spring Balloons (R2):** Press **`I`** to open Aerial Rigging View (`1–6` place Wooden Pontoons, Cliff Pylons, Pulley Sheave Towers, Counterweight Cliff-Lifts, 76 m Hot-Spring Lift Balloons hoisting landable 175 m sky-platforms, and Sky-Dock Mooring Booms drawing in trader airships; `L` links anchors; `C`/`F` collects haul earnings every 35 s), OR hook a live tow cable right from your cockpit with **`N`** and physically fly it across space to splice into a second anchor!
- **Colossal 310 m Landable Moving Carrier & Hybrid On-Foot Walk (R3):** Touch down `ON RUNWAY` on the cruising **`176 × 33 m`** dorsal flight deck of ***CSS Sovereign Dawn*** (`+180 scrip` qualification), ride solidly along as she sails across the sky, press **`H`** to take the **Carrier Flagship Helm** (`W/S` ahead/astern, `↑/↓` ballast altitude, `A/D` rudder), or press **`E`** when stopped on the moving carrier deck, sky-hubs, or Barnacle Jack’s wooden pontoon village to step out **on foot** as an aviator (`W/S` walk, `A/D` turn, `Space` hop, `E` re-board).
- **Sky-Piracy, Guns, Gunners & Multi-Purpose Harpoon (R4):** Neutral Sunbreak Shoals stays safe under **Slipway Truce Flak**, while **Red-Arch Pirate Reef** and **Cloud-Deck Citadel** feature live roaming Red-Pennant Skiffs, the 78 m pirate gunboat ***The Red Brigand***, and the 92 m Charter convoy ***CSS Gilded Tariff***. Fire **Nose Autocannons (`Ctrl`/LMB)**, hire **Gunner Bram (`120 scrip`, `,` cycles `AI AUTO`/`MANUAL`/`HOLD`)**, and launch the **4-mode Harpoon (`Shift`/RMB)** to tether skiffs, snatch slung cargo pods (`+140 scrip`) & sever rigging cables (`-55%` speed) on rival airships, or fire free **Brass Cliff Anchor Bolts** straight into your R2 rigging network!
- **Living Archipelago, Craft Shaders, Flak Defense Turrets, 4-Biome Trade & On-Foot Deck Gunnery (R5):** Custom **Weathered Timber Planks** and **Stitched Quilted Thermal-Silk** shaders clothe wooden pontoons, sky-hubs, balloons, and upgraded **310 m *CSS Sovereign Dawn*** (wheelhouse, twin funnels, searchlight, flapping battle pennant), surrounded by circling gulls, warm hearth chimney smoke, coastal skiffs, 4 cruising Merchant Airships, and interactive **On-Foot NPC Crew** (**Jack**, **Ada**, **Bram** — `E` walk, `F` talk). Build the 7th R2 contraption (**Brass Flak Defense Turret**, `I → 7`, `145 scrip`) to auto-defend your rigging against **`M → 7` Pirate Rig Raids** (`+210 scrip` bounty), haul regional commodities across all 4 biomes with **`V`** (`2`-crate plane hold expanding to a **`6`-crate Carrier Bulk Hold** for **`2.2×` Regional Boom** payouts), and step beside any gun sponson on foot aboard *CSS Sovereign Dawn* (`E → F`) to swivel and fire her heavy twin-brass deck flak turrets yourself!
- **195 m Sky-Dreadnought Boss Siege (*The Ironhook*), Carrier Broadside Salvos, Hangar Refit & Steam Beacon Mast (R6):** Hunt the colossal **195 m Pirate Sky-Dreadnought *The Ironhook*** over Red-Arch Pirate Reef (`M → 8` to pin or re-challenge): shatter her Port & Starboard quilted lift balloons with Nose Guns, **Harpoon (`Shift`)**, or **6-Gun Carrier Broadside Salvos (`Space`/`Ctrl` in Carrier Helm `H`, Truce-locked in Sunbreak)** to visibly tilt & cripple her, then breach her Belly Treasure Vault for **`+360` / `+414 scrip`** and Wren’s one-time **Grand Sky-Admiral Commission (`+250 scrip`)**! Walk on foot (`E`) to *CSS Sovereign Dawn*’s **Port Hangar Elevator (`F`)** to repair hull/steam to `100%` and physically install **Brass Broadside Capacitors (`220 scrip`)** and the **Port Hangar Gantry Crane (`240 scrip`, expanding Carrier Bulk Hold to `10 crates` & `+15%` siege bounty)**, and erect the 8th R2 module (**Steam Beacon Mast**, `I → 8`, `160 scrip`) for a `+14 m/s` thermal climb ring and winged **Brass Zip-Skiff Gliders** along every linked cableway!
- **Forged Brass & Glass Cockpit Depth + Customisable Controls & Axis Inversion (`F1`, R7):** Every HUD bezel, Radio Card, Board, Chart Table, and Blueprint panel now uses machined 9-patch brushed dark-iron & riveted burnished brass frames with feathered ambient drop shadows, recessed glass-tube gauges, and **glass-domed Analog `SPD` & `ALT` Dials**. Press **`F1`** (or click **`F1 · Controls & Axes`** on the bottom bar) anytime to flip **Pitch / Yaw / Throttle** axes, **swap `W/S ↔ ↑/↓` (`Flight Sim` preset)**, enable **Mouse Yoke Steering**, tune **Pitch/Turn Sensitivity & Cockpit Shake**, or **click-to-rebind** any of 14 flight & action keys (saved automatically to `user://slipway-controls-v1.json`).
- **Lifelines · Grounded Rigging, Weighted Cable Spools & 3-Island Restoration (UAT Response):** Boost meter & `Space` flight boost are removed (Green-Throttle fires automatically at full throttle; Piezo Core adds `+8%` thrust; the bottom-right gauge tracks **`CABLE` spools**). All rigging anchors and Harpoon Cliff Anchor Bolts seat onto real raycast rock/water slopes with a green/red ghost + plumb-line cursor, plain-English rejection reasons, `460 m` max span, and terrain-cleared cables. Load weighted cable spools (`55 kg` each, `4` plane / `10` carrier cap) with **`B`** at Jack’s Yard, *CSS Sovereign Dawn*, Kiln Foundry, or Far Lantern Lighthouse to restore **3 stranded island communities** — **Kiln Bay Fuel Line** (`+180 scrip`, wakes glowing boiler furnace & chimney smoke, unlocks free cable foundry), **Wren’s Cliff Lift** (`+160 scrip`, cliff-top lamps, stretches spools `150 m → 200 m`), and **Far Lantern Moorings** (`+240 scrip`, 2 rock anchors, lights rotating lighthouse & opens free spool yard) — each lighting lamps/villagers on the quay, plotting compact `SOS`/`LIVE` badges on the Chart Table (`M`), and paying `+25 scrip` per live lifeline dividend on haul cycles.
- **Playable Contraptions (Phase L2):** Turn your grounded rigging into physical toys! Step out on foot (**`E`**) near any player-built pontoon or sky-hub anchor and press **`F`** to ride a **brass pulley Zip-Line** along any rigged cable (auto-landing on the destination deck). Harpoon (**`Shift`**) or hook on foot (**`F`**) any of **3 submerged Pre-Surge Relics** (**Sunbreak Brass Turbine**, **Caldera Thermal Bathysphere**, **Deadman’s Sunken Gondola**, plotted with `RELIC`/`HOIST`/`READY` tags on `M`) beneath an overhead **Hot-Spring Lift Balloon** to watch the balloon dip `-14 m` and winch it up over `12 s` for exact-once **`+260 / +300 / +340 scrip`** afloat (`F`). Erect the 9th rigging module (**Windmill Winch**, `I → 9`, `130 scrip`, `35 m+` ridge ledge) for `+35/cycle` & **`+40%` squall payout boost**, and cut throttle to `0%` aloft (`pitch >= -0.08`) for **`SILENT GLIDE`** (`-35%` drag, `+16%` lift, pirate detection halved `340 → 170 m`, and **`+35 scrip`** per 3-thermal chain).
- **Cascading 4-Biome Lifelines (Phase L3):** Scales Lifelines from 3 → **6 islands across all 4 biomes** with cascading tool unlocks, **3 visual vitality stages** (lamps/villagers → extra stilt-cottages & pennant lines → golden lantern garlands & signal mirrors), and **3 automated Inter-Island Wooden Ferry Barges** sailing open-water tracks (plotted live on `M`): **Solstice Thermal Exchange** (`+280 scrip`, unlocks **Swivel Harbour Cranes** `+45/cycle` on linked pontoons & 2-spool batch loading), **Deadman’s Arch Watch-Post** (`+320 scrip`, unlocks 10th module **Floating Drydock** `[I → 0]` bringing `Tab` Workshop & repair to outer biomes), and **Highspire Bell-Relay** (`+380 scrip`, requires a **2-hop relay** via intermediate balloon/pylon, unlocks **Signal Mirror Relay** `[MIRROR]` full Chart intel + `30/site` dividend).
- **Sky-Tugboat Physics (Phase L4):** Hitch a **14 m twin-boom Glider-Barge** (**`G`** at Jack’s, Wren’s, or Sky-Hubs) on a `46 m` spring-damper tow cable with real drag, swing-out bank, tension-tinted line (**`TOW TENSION`** HUD gauge), over-tension snap + **`F`** water re-hook, and autonomous flared touchdown onto glowing chalk zones after releasing **`G`** (**Kiln Crown Airfield** `+220/+45`, **Solstice Hub** `+260/+50`, **Highspire Citadel** `+310/+60`; plotted as `GLIDER LZ` on `M`). Fire your **Harpoon (`Shift`)** at any player **Hot-Spring Lift Balloon** to detach & physically **tug the 76 m balloon + wooden sky-deck** on twin brass hawsers (**`BALLOON TUG`** gauge), then press **`G`** to drop anchor over a new thermal vent.
