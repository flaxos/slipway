# Harbours and fleet collection

**Approved direction, 20 December 2026.** The player can collect individual ships and aircraft and leave them visibly moored at docks, cliff hangars or masts. Bases can be entire inhabited harbours framed by massive cliffs or volcanoes, as well as collectives of connected floating ships and barges. This extends the working-pilot and harbour-restoration direction in [CREATIVE_DIRECTION.md](CREATIVE_DIRECTION.md).

## The delight: fly home and see what you own

- **Wren’s Grotto, the first home:** a protected basalt bowl beneath walls that dwarf the dock. Put a sea slip on the water, a lift in the cliff, a hangar cut into the wall and a rebuilt mast above it. When you earn a second flying boat, the first one stays visible in its berth. This is the first collection proof; a menu listing two craft is insufficient.
- **The Kettle rim, volcanic port:** a dark coast warmed by steam vents and amber workshop windows. Bigger thermals and intermittent haze make the exposed approach distinct. Its machine shop can restore a wreck found nearby. The first pass can be one sheltered caldera dock, not a separate procedural map.
- **The Raft Collective, a proposed floating settlement:** old ships and barges lashed into streets with gangways. A repair tender lends the place its crane; a demobilised ferry is a market. Different silhouettes suggest different histories. Start it as a fixed, sheltered raft harbour with visible landing, berths and traversable connections where needed. Moving formations and player-built barges are later features, not prerequisites.
- **Crown hangars and sky masts:** a gangway carved into the cliff, a sheltered berth for a small craft, an exposed mast for rigid airships. Arriving from sea level versus above the cloud line should feel like choosing two different routes into the same place.

## Collect ships with stories, not clutter

An earned boat, a purchased workhorse, a salvage restoration and an airship reward are distinct sources, eventually sharing one ledger. A craft has a stable ID, name, type, condition, job capability and exactly one location (active with player, moored at a berth, or temporarily assigned to crew later). Collecting means bringing it to some physical place, seeing it, and making a choice about where it belongs. It should be possible to transfer a ship later without towing it across every map yourself; a crew transfer still occupies actual time and updates one record.

Berths have stable IDs, size/compatibility and limited occupancy. No double occupation, deletion on overflow, fuel drain while parked, or surprise eviction. Show open berths and what fits before departure; a full dock gives an alternative, e.g. borrow a guest berth or send it to your spare hangar. Two boats that share a model still keep separate names, damage and assignments. Cliff hangar, water dock and airship mast differ by entry and capability, not by arbitrary upgrade cost. Repair and salvage unlocks should make a new role viable rather than just inflate a purchase price.

## Gates in the existing runway

| Phase | Add | Proof |
| --- | --- | --- |
| S1 — Lanterns | Light the actual mast and name its mooring landmark. Reserve a visible sea-slip space and a future hangar entrance. | The port changes in-world after salvage, and remains changed after reload. No fleet-management code required yet. |
| S2 — Harbour and rescue | Pilot choice earns one second named flying boat; a restored water slip plus one cliff-hangar bay. First dock/hangar switch and persistent parking. | Park one craft, switch to the other, depart and return to the same original craft and berth. Test full/invalid berth, restore, and no duplicate claims. |
| S3 — Airship | Earn or restore one distinct rigid airship; tie it to the Crown/Wren mast with its own berth rules. | Moor, undock, leave the craft visible, rejoin and launch/recover the flying boat. The active craft is never duplicated as a parked clone. |
| S5 — Outer route | Author a modest raft collective or volcanic rim harbour as an actual trip with a different approach and job; map the other into the next expansion. | A door-to-door job distinguishes the new port’s access and function. Reuse harbour and berth data, cargo identity and saved positions. |
| Expansion | Multiple floating base modules, persistent fleet assignment/transfer, joined or moving bases. | Exact-once location/cargo authority while craft and/or a mobile base remap. Do not hold the first campaign for this. |

Space and presentation: build on the existing Godot project, keep the dreamy rounded silhouettes and mint/lantern palette, and sell scale with layered landmarks and weather. No full-region rebuild or third-party asset pack is required for the first berth proof.

The [Crown Passage chapter](CROWN_PASSAGE.md) now proves the separate high berths and one moving trapeze with Cormorant. Wren’s crew can transfer the selected boat between the trapeze and the water slip while the carrier stays tied up. Those high berth claims are independent of the occupied cliff hangar or water cradle.

[Far Lantern](FAR_LANTERN.md) proves the fixed raft collective and water guest berth in S5. Its chart quay can replenish steam and serve as a persisted tow destination. Wren’s existing high and small-craft berths keep their independent ownership. The volcanic rim harbour remains the next contrasting port type.

[Kiln Bay](KILN_BAY.md) adds the volcanic port after the outer chart. Its sheltered entrance, rim thermal and engine quay give the region a distinct approach. Restoring the harbour tender opens a persistent steam and tow berth. The workshop owns and runs Brindle. Player craft retain their existing ownership and parking rules.

[The Kiln crew ferry](KILN_FLEET_TRANSFER.md) transfers the inactive named flying boat from either Wren’s berth to one reserved Kiln Bay cradle. Nell flies a timed route on the career clock. The same slot covers Wren’s storage, transit and the destination berth. A Kiln pickup exchanges the active and moored aircraft locally and preserves both steam charges.

The [return ferry](KILN_FLEET_TRANSFER.md#send-a-boat-back-to-wrens) reserves either Wren’s water cradle or cliff hangar before leaving Kiln Bay. Reload reconstructs that reservation or the occupied berth from the same inactive-craft slot. The arriving boat can be retrieved using the existing staffed-slip exchange.

[The Night Shift](KILN_BAY.md#the-night-shift) gives Kiln an earned covered service slip and a dedicated Cormorant mast. The covered slip is a durable steam and tow destination. The named small-craft fleet continues to use the existing guest cradle. The Lashings give the port a fixed barge neighbourhood connected by short gangways.
