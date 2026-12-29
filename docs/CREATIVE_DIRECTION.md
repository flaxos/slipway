# Slipway & Spire — creative direction

## 30 December 2026 expansion: Frontier Mechanical Expansion (builds on Mechanical Archipelago & Living Archipelago)

Approved follow-on track extending the completed **Mechanical Archipelago Expansion** (`5277c6c`, PR #41 — `MA-1`–`MA-7` complete, `56/56` suites green) out past the **4,750 m Outer Storm Wall** into the seeded **Procedural Frontier**. See [FRONTIER_MECHANICAL_EXPANSION.md](FRONTIER_MECHANICAL_EXPANSION.md) for the 4-sprint roadmap (`FM-1`–`FM-4`), additive `BaySave.frontier_state` schema, Blender art specs, and test gates.

- **Inhabitable Procedural Frontier (`FM-1`):** Claimed Frontier Islands register dynamically into `BayEngineering` as physical remote engineering sites with grounded **Frontier Staging Racks** (flown/grappled material delivery, zero Home Warehouse teleport), walkable/buildable coastal docks and `26–56 m` high mesa crowns, biome-typed finite Frontier veins, Caldera Geothermal `+25%` (`90 Tq`) waterwheels, Citadel Crown `+25%` ridge windmills, and clean chunk-stream visibility lifecycle.
- **Vertical Frontier Industry & Skycars (`FM-2`):** Local-custody Frontier processing stations refine ore, scrap, and hemp on site; steep Crown → Wharf Funiculars and Heavy Cableways feed docks; Wharf ↔ Crown Passenger Skycars carry staffed Pioneer Commuters across `26–56 m` climbs with full squall recall, `0.42×` evacuation, and live/silent spatial 3D mechanical audio.
- **Frontier Growth, `CSS Sovereign Dawn` Berths & Corsair Stakes (`FM-3`–`FM-4`):** Sustained Frontier service grows claimed islands `Lv 0..3` (Camp → Landing → Industrial Hold → Frontier Sky-Port); building an `airship_mast` opens a live Frontier Sky-Harbour Berth for `CSS Sovereign Dawn` 48 m Mast Lift bulk charters; nearby uncleared Pirate Havens launch telegraphed (`>= 45 s`, `peaceful_harbour`-safe) Frontier Corsair Raids defendable by Frontier Flak Turrets or Haven clearing, pausing convoys under `raid_blockaded` until Tier-1 repair.

## 29 December 2026 expansion: Mechanical Archipelago (builds on Living Archipelago & Harbour-Builder pivot)

Approved expansion extending the verified Living Archipelago Phases I–IV (`0d2bf7a`, PR #40) without discarding any existing loop or system. See [MECHANICAL_ARCHIPELAGO.md](MECHANICAL_ARCHIPELAGO.md) for the full 7-track specification (`MA-1`–`MA-7`), additive `BaySave` schema, and test gates.

- **Unified Role:** The player is pilot, engineer, builder, and transport company owner — uniting *Transport Tycoon*, *Factorio*, and a cosy dieselpunk/steampunk arcade flying adventure in the mint/peach/brass/soot Ghibli palette.
- **Physical Mechanical Construction & Power (`MA-1`–`MA-2`):** Typed connection sockets (`structural`, `shaft`, `belt`, `cable`, `rail`, `pedestrian`, `water_intake`, `steam_pipe`), remote cliff/pier/ledge construction supplied by flown materials into local staging racks, reusable proven blueprints at full material cost, and one shared mechanical power network (hand cranks, terrain/water waterwheels, weather windmills, water+fuel steam boilers, finite-fuel diesel engines, gears, shafts, belts, flywheels) with clear load/shortage/jam gauges and safe hand-crank fallback.
- **Industrial Manufacturing & Coherent Non-Magical Fuels (`MA-3`):** Real finite chains (`driftwood/planks/coal_coke`, `volcanic_ore/ingot_metal/gears/shafts/fittings`, `hemp_fibre/rope/reinforced_cable`) across powered sawmills, foundries, ropeworks, workshops, and biofuel stills with visible full-rack and missing-input halts. **Zero magical conversion of metallic ore into diesel:** `fuel_drums` come from Kiln's Bitumen-Shale Retort (hoist shift allocation), Atoll/Far Lantern Fish-Oil Biofuel Press, and Orlov/Bellwater Tanker Tenders.
- **Freight Infrastructure & Earned Passenger Skycars (`MA-4`–`MA-5`):** Player-built freight cableways, inclined rail funiculars, cranes, and transfer stations commissioned by real loads (keeping all 12 flight corridors clear), culminating in earned multi-part Passenger Skycars integrated into `BayNavGraph` so named residents commute in real simulated time across footpaths, ferries, funiculars, and skycars with zero teleporting or cloning.
- **Connected Archipelago (`MA-6`–`MA-7`):** Distinct regional topography shapes engineering choices across First Light, Wren's, Kiln Bay, Far Lantern, and outer islands; sustained freight and commuter service visibly grows settlements while aircraft and airships remain indispensable for surveying, remote material delivery, isolated settlements, urgent loads, and long-distance hauling.

## 24 December 2026 pivot: harbour-builder adventure (supersedes everything below)

Approved in the 24 December 2026 interview. Where this section conflicts with the older sections (working pilot's adventure, mission board, Lifelines as the core loop, R1–R7 and V1–V2 payouts), **this section wins**. The final pilot-adventure build is archived at git tag `v-pilot-adventure-final`.

**What game this is.** You arrive on foot at a derelict bay with one battered seaplane. You salvage, build and rig a waterfront that people want to dock at. What you build decides who comes; who comes decides what you can build next; and pirates notice when the bay grows rich. Flying boats and airships are tools (hauling, scouting, defence), not the whole game. "Cozy" means the vibe only (Porco Rosso / TaleSpin warmth), never a mechanic: no postcards for points, no scrip for errands, no A-to-B job board.

**Core loop.** Salvage (on foot, by skiff, by plane) → workbench (planks, rope, fittings) → build (snap docks, place prefabs) → visitors arrive (a fuel dock brings seaplanes, a tavern brings aviators) → residents take jobs (crane, salvage, turrets, supply runs) → the harbour tiers up (blueprints, bigger craft, outposts) → wealth draws raids → repair and build more. Rigging (cableways, pulleys, lifts) carries real resources from harvest sites to the workbench and building sites.

| # | Locked decision | Practical translation |
|---|---|---|
| 1 | Harbour-builder adventure | Three pillars: building, on-foot play and flight. |
| 2 | Build to attract | Each built function attracts specific visitors (fuel dock → seaplanes, tavern → aviators and crew, mooring mast → airships). Visitors bring trade, recruits and blueprints. |
| 3 | Hands-on, then rigged | Early resources are collected by hand (driftwood, scrap, brass grappled by plane). Later, every cableway, pulley or lift carries real crates between harvest nodes, the workbench and stockpiles. **A rope that moves nothing is a design bug.** |
| 4 | Hybrid snap kit, built on foot | Pilings, docks, walkways, stairs and rope bridges snap piece by piece. Buildings are authored prefabs that snap onto sockets and flat plots. A pull-back build camera helps with placement. |
| 5 | Hard strip of the old missions | The job board, charters, regatta, postcards, chart pins and chapter missions are deleted. The reusable tech is kept: flight model, aircraft, airships, carrier decks, on-foot walk, terrain-grounded rigging, harpoon and combat, shaders, and the authored towns and bays. |
| 6 | One home bay plus living neighbours | First Light Bay is yours. Barnacle Jack's, Kiln Bay, Wren's, Port Orlov and the Blackwater cave stay authored NPC hubs for trade, recruits and blueprints. Outpost sites can be claimed later and rigged to home. |
| 7 | Telegraphed, wealth-scaled raids | Scouts on the horizon → bell warning → raiders hit docks, lines and moored craft. Defend from the plane, from turrets you built, or by paying tribute. Damage is repairable and never a wipe. A **Peaceful Harbour** setting turns raids off. |
| 8 | Fly for what the bay lacks | Wreck-field brass, caldera thermal silk, cliff timber, volcanic ore and relic parts need aircraft. Bigger craft carry bigger loads. Airships become a mobile workshop and bulk freighter that docks at your mast. |
| 9 | Rich third-person traversal | Walk, sprint, jump, ladders and nets, swim, zip-lines and lifts, carry crates (slower), seamless boarding of boats, planes and decks, and a tool belt (hammer, hook, lantern). A rigged, animated character replaces the box pilot. |
| 10 | One kit, three users | A `KitPiece` resource (mesh, sockets, footprint, cost, function tags) drives player build mode, a dev Town Author mode and later procgen. Terrain Stamps (sea stacks, mesas with caves, cliff shelves, build plateaus) do the same for landmass. |
| 11 | Authored heart, procedural frontier | The hand-made archipelago is the core. A seeded, streamed frontier past the Storm Wall comes late, after the builder loop exists. |
| 12 | Forward+ NPR renderer | Vulkan Forward+ with the RTX 3060 as the target: toon lighting, screen-space ink outlines, volumetric fog and god rays, painterly clouds, a Gerstner ocean, GPU particles. Compatibility survives as a simpler Low preset. |
| 13 | Pre-approved CC0 assets | See [ASSET_LICENCES.md](ASSET_LICENCES.md). |
| 14 | Autonomous agents | Human playtests are optional and never block. Automated loop metrics stand in for the fun gate. |
| 15 | Clean save | `user://slipway-bay-v1.json` with a strict validator. The old `first-light-career.json` is left on disk and no longer read. |
| 16 | Interleaved graphics | Global pipeline sprints come first; each gameplay sprint then ships its own final-look art. |
| 17 | Harbour tiers | Derelict Cove → Fishing Slip → Seaplane Wharf → Trading Port → Sky Harbour. Each tier needs built functions plus resident visitors. Scrip exists only as the trade currency with visitors. |
| 18 | Visible residents | Recruits take jobs at buildings you placed and you watch them work (crane, beach salvage, repairs, turrets, supply flights). Jobs are assigned on a crew board with no micro-management. |

**Visual north star.** The two concept videos (24 Dec 2026 audits): Ghibli cel shading with ink outlines, amber-and-violet dusk over turquoise swells, swaying pontoons, venting steam, blue welding sparks, string-lantern taverns, massive dirigibles against kilometre-high cliffs, cumulonimbus seas, crisp cartoon spray, lantern-lit cave bases.

---

# Superseded direction (history)
**Approved in the 20 December 2026 interactive design session.** This adds decisions to the five original briefs and takes precedence where they conflict. It doesn't replace their ideas or claim their features are built.

## Portfolio you can visit

Collect individual ships and flying boats and see them stored where you left them. Water docks, cliff hangars, high masts, volcanic harbours and linked floating collectives are all part of the world. [Harbours and fleet](HARBOURS_AND_FLEET.md) is the approved design addition and sprint-gate reference.

## What game this is

A **working pilot’s adventure**. Start with one flying boat in a flooded, vertical archipelago. Piloting pays for a life you can recognise: people learn your call sign, a derelict harbour gains a crew, and eventually the mast can receive an airship. Build a place you look forward to coming home to. The fantasy isn't owning a perfectly optimised cargo spreadsheet; it's making consequential choices as the pilot people depend on.

| Locked decision | Practical translation |
| --- | --- |
| Working pilot adventure | Jobs ask you to make decisions in the air or on the water. Bigger craft give access and capacity rather than replace flying boats. |
| Arcade flight, mission depth | Forgiving launch and touchdown, expressive banking, optional recovery help, clear instrument cues. Keep weight/weather expressive and tunable. No checklist, stall recovery curriculum, or recurring trim chores as the price of entry. |
| Authored chapters + free work | Wren's is an authored hub with recurring characters, chapter-changing landmarks and optional work. Quiet mail, charter, wreck survey, rescue, salvage and clearly labelled escorts use common systems. Free flight and unhurried jobs remain valid. |
| Opt-in, clearly signposted danger | Board and map use plain-language risk labels, expected trouble and a clear retreat. No hostile ambush on an ordinary peaceful job and no fighting in neutral port. Combat has an explicit player opt-in that survives save/reload. Environmental weather can still affect quiet jobs, with forecast/recovery. |
| Dreamier sky adventure and softer forms | Keep approved mint water, cream paint, lantern apricot and blue night. Soft coastlines, rounded canvas/hulls, depth in cloud banks, haze separating islands, silhouette-first aircraft. Diesel and steam read through motion/sound: a lazy prop start, water slap, valve hiss, winch clicks, rope tension. Make machines feel tactile; avoid flattening everything into grim steel, or copying any reference IP. |
| A harbour and crew brought back to life | Restoration is spatial and mechanical. The physical lift creates a better route, a rescued mechanic repairs/rigs the slipway, a powered mast makes night returns clearer and opens airship work. Crew must change what the player can do. Reputation and vehicle ownership support the harbour, not three compulsory grind systems. |
| First showcase: Lanterns in the Kettle | A recoverable vault pod appears in the evening tide. Fly there, attach a real grapple, lift or tow it, and bring it back to relight Wren’s mast. First version is peaceful. An explicitly contested escort version reuses the route later. |

## The rhythm

At harbour: hear a short character beat, read local wind/tide and choose a job, decide which craft/rig makes sense. In transit: weather or visibility changes how you approach, not how long the player sits idle. At site: do the main verb (grapple, rescue, escort, moor, deliver, inspect). On return: the port, crew or next job reflects exactly what came home. Let players decline, delay or try again without losing hours of progress. Offer quiet stretches intentionally between peaks.

## Signature mission: Lanterns in the Kettle

**Start:** The Grotto lift is restored (preserve the existing Crown Run). A mechanic asks for a regulator or relay from an archive pod to power the mooring mast. The board shows twilight, the exposed tide window, expected mist, no hostile activity and a recovery option. Jack or Wren gives one short character line, not a tutorial monologue.

**Flight:** The player can depart now or wait for a window. Amber buoy and silhouette guidance stay readable in mist. A forgiving water approach and short grapple tutorial cue in context. Line indicates loose/attached/loaded; towing or winching changes how the boat feels. Recover from a miss or dropped pod without instant failure. Prefer a deterministic, conservative arcade tether over realistic rope simulation if they conflict.

**End:** Back at Wren's, unloading the specific pod completes custody once. The mast lights illuminate in the scene; the mechanic gains a useful harbour function. After a cold reload the lamps and crew stay active. If the tide was missed, the next window is viable. If the player aborted or stowed the pod, their position and cargo are coherent when they return. Never replay the payout or story trigger.

**First impression test:** From the game itself, capture dawn at Jack's, a dusk grappling shot and a night approach to the illuminated Grotto. Shots must depict actual playable states. Use readable neutral colours and typography; proof includes direct controls and a save-safe preview path.

## Phase order and breadth

1. Protect the working baseline and prepare the visual stage. Capture comparable shots from the existing Godot scene. Shape a memorable silhouette for Wren's and the Albatross; make small-art and sound cues reusable. Prove accessible controls and HUD at 1280×720. No asset pack downloads or engine migration by default.
2. Build Lanterns in the Kettle as the first authored campaign chapter. Shared mission data, grapple/tow with one persisted load, missed-window recovery, actual mast lights and one crew function. Build presentation and gameplay together, not a placeholder-only freight march.
3. Open the harbour: a job board with parity between story/free work, a short rescue that brings a real crewmate back, physical upgrades, and a distinct night/weather opportunity. Keep compatible charter saves.
4. Build the first airship chapter: moor a craft, handle relative motion, then pilot one distinctive airship on a transit and launch/recover a flying boat. Airships expand reach; they don't trivialise nearby salvage.
5. Add opt-in danger: a stylised escort/rescue encounter that tests spotting, cover, retreat, repairs and story consequences. Safe jobs and neutral zones remain safe. Make it possible to disengage. Fictional arcade mechanics only.
6. Expand the same missions and places into a campaign and dynamic work board: new geography, fleet dispatch using the same cargo/clock, meaningful crew choices, stronger weather variation, a mix of authored and quiet play. Do not build a second world sim behind the first.

These are phases, not same-sized sprints. Codex is to split each into finished player outcomes, prerequisites, targeted tests and a demo. Aesthetic reviews are alongside implementation, not a parallel branch that never reaches play.

## 21 December 2026 pivot: Feel, Clarity & Loop before more geography

Playtest review after Kiln Bay confirmed that the campaign spine, berths and 20 automated suites outran moment-to-moment play feel. Before adding another port, four player-facing gaps take priority:

1. **Legible controls and cockpit HUD first (P1).** No player should have to stumble onto `F` or memorize 32 hotkeys. Unify in-world interactions under `F` (retaining legacy shortcuts), surface high-contrast contextual action pills and live approach coaching, draw a diegetic docking/pass ring at the active target, replace the top-left text wall with compact flight instruments and a compass tape, tame floating uppercase 3D labels, and make harbour/fleet boards clickable as well as keyboard-driven.
2. **Tactile flight, hero silhouettes and warm sound (P2).** Make the 60 seconds between docks feel alive: real banking into turns, expressive step-planing and touchdown feel, gentle swells, modeled Blender hero airframes for Albatross and Moth, cleaner water shading without tiled glints, and ambient harbour/wind/prop audio.
3. **A real scrip and stakes loop (P3).** Earned scrip must buy tangible things at Jack’s and Wren’s (Pre-Surge Relics, hull fittings, liveries and workshop upgrades from the fleet brief), paired with light repair/bonus-fare stakes so route and cargo choices pay into the next flight.
4. **Faces, radio beats and one unforgettable harbour evening (P4).** Replace 4.5-second HUD flashes with styled character radio/dock cards and visible arrival beats—starting with Wren’s and paying off at Kiln Bay with Mara’s ferry waiting outside the caldera while the recovery slip is cold, winch and walkway coming alive, and crew present on return visits.

## 22 December 2026 Grand Archipelago Reboot (supersedes compact-lagoon, single-palette & passive-sky locks)

Following hands-on playtest alignment (`/grill-me` interview), the project now expands from a compact pastel courier lagoon into a **grand, warm, slightly-fantasy sky-and-sea adventure sandbox** while keeping earlier chapters playable and logbooks cleanly migrated:

1. **Epic Multi-Kilometre Scale & 4 Distinct Regions on a Live Spatial Biome Engine (R1).** Expand the playable ocean and sightlines across **3–8 km** regional voyages and **250–580 m** towering cliffs & cloud decks. Replace the single locked pastel palette with an engine-driven spatial biome system smoothly blending sky, sun warmth, clouds, fog, ocean depth, yellow sand beaches, shoreline surf foam, stratified sandstone/basalt/slate cliffs, and ambience across four contrasting regions:
   - **Sunbreak Shoals (Center/South):** Vivid azure blue sky, sparkling emerald-turquoise water, yellow-gold sand beaches, lush terraced green headlands, and swaying rope-strung wooden pontoon homes.
   - **Caldera Hot Springs (East):** Warm golden-ochre geothermal sky, glowing turquoise-mineral hot springs venting towering steam plumes, 450 m basalt walls, and colossal stitched **thermal-lift balloons** holding multi-tier wooden sky-platforms & moored airships overhead.
   - **Red-Arch Pirate Reef (West):** Sun-baked terracotta & ochre sandstone sea arches (220–360 m), deep cobalt water, shipwreck spires, hidden sea-cave pirate coves, and active Red-Pennant Corsair lanes.
   - **Cloud-Deck Citadel (North):** Crisp alpine sapphire sky above a billowing cloud sea (`260–320 m`), 500–580 m slate-and-brass fortress spires, storm-indigo deep water, and colossal carrier airship trade lanes.
2. **Hands-On Aerial Rigging & Contraption Building (R2).** Move beyond menu-only A-to-B fetch loops with tactile 3D engineering: place wooden pontoon decks, cliff pylons, pulley sheaves, counterweight lifts, and deployable hot-spring lift balloons, then **string live ropes, cables, and steam-lines** (in Rigging View *or* by flying a cable from A to B with your plane/harpoon) so pulley lifts, cableways, and sky-docks visibly run and draw in living towns and moored ships.
3. **Colossal Landable Moving Carrier Airships & Hybrid On-Foot Deck Walk (R3).** Scale flagship carriers to **260–380 m** with real landable moving flight decks & belly hangar cradles (extending `ON RUNWAY` wheel physics to moving decks), captaining a carrier flagship, and hopping out **on foot** onto wooden pontoon villages, hot-spring balloon sky-hubs, and cruising airship decks.
4. **Guns, Gunners, Pirates & Multi-Purpose Harpoons (R4).** Safe neutral harbours & Sunbreak Shoals remain protected by Slipway Truce flak/bell-buoy rings while outer regions (*Red-Arch Pirate Reef*, *Cloud-Deck Citadel*) feature live roaming Corsair raiders, gunboats, and Charter convoys. Equip manual nose guns, hired AI/manual dorsal & deck gunners, and a multi-purpose **Harpoon Launcher** for combat tethering, mid-air cargo snatching, cable cutting, and cliff anchor-bolting.
5. **Burnished Brass & Sunlit-Epic UI/Atmosphere (R1).** Retire the soft rounded pastel interface in favour of slim **riveted dark-iron & burnished brass bezels**, amber analog dials, parchment/blueprint maps, crisp ink typography, billowing cloud decks, surf foam, and subtle fantasy touches (*Porco Rosso / Treasure Planet / Sea of Thieves* warmth).

## 23 December 2026 UAT lock: **Lifelines** is the core loop (supersedes loose rigging-for-scrip)

UAT after R7 found the build was a list of systems without a reason to play: steam made no sense, rigging anchors floated in mid-air, and there was no objective. Decisions locked in the follow-up interview:

1. **Lifelines core loop.** Stranded island communities each have a need. The pilot hauls cable, seats anchors on real terrain, and rigs a lifeline (fuel line, cliff lift, moorings) that physically reconnects them. Completion is judged from the live rigging graph, pays once, visibly wakes the island (lamps, villagers, goods riding the line), and grants a gift that helps reach the next island. The chart and cue line always state the next lifeline.
2. **Remove the boost meter entirely.** No steam resource and no Space boost in flight. Green-Throttle becomes full-throttle overdrive and the Piezo core becomes +8% thrust. Space stays for hop, broadside and deck fire. The `steam` save field remains only for logbook compatibility.
3. **Rigging is grounded and physical.** Anchors drop to the ground. Pylons and pulleys bolt into rock (cliff faces allowed); lifts and beacon towers need a ledge (≤44°); pontoons need open water. Tidal sand and open water are refused, each with a stated reason. Cables have a span limit and must clear terrain. Cable spools are weighted cargo (4 in the aircraft, 10 on the carrier), loaded at Jack's Rigging Yard and later at restored islands.
4. **Keep the existing systems available** (carrier trade, turrets, raids, Ironhook, broadsides). They are not removed. Later slices fold them into the loop as opt-in threats and tools.
5. **First slice = 3 islands**, each polished before and after: Kiln Bay Fuel Line, Wren's Cliff Lift, Far Lantern Moorings.
