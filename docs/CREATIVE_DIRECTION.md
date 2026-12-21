# Slipway & Spire — creative direction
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
