# Kiln Bay

Kiln Bay is an eastbound trip from Wren’s. The flooded caldera has a break in its west wall. A low route between the pilot lights leads to sheltered water below the rim. The north vent lifts and drifts aircraft that climb into its plume. Ada’s engine quay, the terraces and the old wreck are solid in flight.

## Brindle’s engine

After the Far Lantern chart comes home, stop afloat at Wren’s and open **J**, then **8**. Read the briefing and press **8** again to accept. The quay has the same offer if you fly there first. Try it on a disposable logbook with `./play.sh -- --kiln-preview`.

1. Fly east toward the pilot gate. Line up for the caldera’s marked entrance before lowering the nose. Give the flying boat room to bleed speed on the water before steering toward the amber cradle.
2. Come within **18 m** afloat and below **43 km/h**, then press **F** to grapple. **F** again reels in. **G** puts the cradle back in the water at its current position. Slow down and keep the line clear of cliffs and quay edges.
3. Tow the cradle to Ada’s engine berth. Bring both the flying boat and cradle into the marked water and slow below **22 km/h**, then press **F**. The handoff pays **155 scrip** once. Ada fits the engine after 18 seconds on the career clock.

Ada’s works light up, the flywheel turns, and **Brindle** takes up its harbour run. **H** at the working slip replenishes steam and sets Kiln Bay as your tow destination. **R** leaves any attached cradle afloat and keeps your logbook. The cradle’s position, the workshop and its service survive reload. If you stand down from the briefing with the line off, the cradle stays where you left it.

Brindle is the workshop’s harbour tender. Cormorant, Moth and Albatross retain their existing ownership and berths.

## The Night Shift

Normal careers open this chapter when the outer-chart finale is logged at Wren’s and Ada has finished fitting Brindle’s engine. For a disposable start at that point, run `./play.sh -- --fleet-preview`. At Iona’s slip, open **J → 8 → 1** in Albatross to load 480 kg of boiler parts. Fly the west lights and use **F** afloat at Ada’s engine quay below **22 km/h**.

At Ada’s quay, **J → 8 → 3** asks Mara to move the condenser into the lee for 85 scrip. **4** explicitly opts into the exposed 130-scrip pickup during a daylight lull. Use **X** on that board to divert the untouched exposed cradle into the lee. Once you move it, a released cradle stays wherever you left it. Take the same line through the harbour, tow back below 22 km/h and bring both hull and load inside the berth before pressing **F**. Return the signed folio west to Iona with **F**. The covered slip lights up and **H** inside provides steam and saves it as your assisted tow destination. The guest cradle retains its fleet slot independently.

| Route | What to fly |
| --- | --- |
| West pilot lights | The all-hours freight, charter and return line. Use the gate and the pair of lamps at the caldera break. From the mouth, land straight in the open water and slow before turning onto the working quays. At night the pilot pair frames the water beyond the dark cliff. |
| South Shoulder | Select **Q** in Moth with the Kiln crossing available, or while carrying the gauge dispatch. Aim for the two shoulder gates at about **150 m** and follow the illuminated notch north. The final mark is about **114 m**, above the inner basin. Level off over the bay and land along the rollout buoys. The chart returns you to the west before the slot if darkness or dense plume closes the shoulder. The thermal is strongest across the notch. The exposed condenser similarly picks up lateral drift outside the west mouth, which increases as the lull ends. |
| Cormorant high line | Climb above Wren’s before turning east and align with Kiln from the west. Level with the mast at **120 m**, heading east. **U** requires less than **14 km/h** and close alignment. The tall dark caldera stays in view while the quays and flying boat sit well below the carrier. |

Cliff and island sweeps still use the terrain profiles under the arcaded flight update. The Lashings’ decks, covered-slip supports and roof, and high mast have local solid shapes. The main water lanes and the entrance stay on the original flat datum. The new routes use the existing bay and crossing. The high routes change the sightlines and landing setup.

## Work after commissioning

- **Albatross** takes another 480 kg freight load from Wren’s with **J → 8 → 1** or a sheltered workshop tow at Kiln with **J → 8 → 3**.
- **Moth** takes 85 kg of gauges from Wren’s with **J → 8 → 2**. Use **F** at Mara’s gauge landing and bring the signed readings back to Iona. The west approach stays usable if the shorter shoulder closes.
- **Cormorant** takes bulk supplies from Wren’s high mast with **F** after **Y** hoists the active flying boat at Iona’s slip. The loaded carrier climbs and moors under the same controls, with reduced top speed. Use **F** at Kiln’s mast to settle. **B** lowers the boat near the guest cradle after settlement and **Y** hoists it again.

The three hulls serve separate contracts. The covered slip, Brindle’s quay and the existing crew-ferry cradle remain useful between jobs. At quay height the Lashings have linked barge decks, work lights and a deck worker. Ada’s quay adds a low boiler bed and intermittent steam. The night crew’s crane is audible near the commissioned berth.

## Rebuild and compare

The generator in `art/kiln-expansion/` recreates the editable Blender source and game exports. From the checkout run `blender --background --threads 2 --python-exit-code 1 --python art/kiln-expansion/build.py`. The three GLBs in `game/assets/kiln-expansion/` contain 1,512 gangway, 2,484 crane-block and 2,052 rail-cradle triangles, about 423 KiB combined. Small gangway treads and crane rivets have a 95 m detail range. The barge hull and workshop massing remain inexpensive game-native meshes. Collision uses simplified local shapes.

Run the matched comparison on the normal GPU display with `./play.sh --resolution 1280x720 --disable-vsync --script tests/kiln_benchmark.gd -- --no-save`. Keep the Godot Compatibility renderer and record its startup device line. The harness gives median and p95 frame time, average draw calls and primitives for the two cohesion viewpoints and a separate moving chase camera sweep. The short `--smoke` pass is for renderer and harness checks. Compare hardware against hardware.

## Continuous flight replays

Use separate disposable XDG data and the normal launcher for both commands. The exposed replay starts after Brindle’s repair and flies the parts in before accepting Mara’s job. The Moth replay seeds commissioning at Wren’s and uses the fleet board to take Moth before loading the gauges. Position, cargo and time then advance through flight controls in each replay, including disk reloads.

```bash
proof_data=$(mktemp -d)
export XDG_DATA_HOME="$proof_data/data" XDG_CONFIG_HOME="$proof_data/config" XDG_CACHE_HOME="$proof_data/cache"
./play.sh --headless --script tests/kiln_end_to_end_test.gd -- --fleet-preview
./play.sh --headless --script tests/kiln_end_to_end_test.gd -- --fleet-preview --gauge
```

For graphical evidence, replace `--headless` with `--resolution 1280x720` and add `--captures=/path/to/existing/directory` after the `--`. The Moth replay takes the shoulder into the caldera, extends its descent into open water west of the entrance, and taxis back between the pilot lights. After the gauge handoff it uses the westbound gate back to Wren’s.
