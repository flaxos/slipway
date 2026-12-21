# Wren’s Grotto Blender kit

Generate `wrens_grotto.blend` with the recipe below, then open it in Blender. The editable file contains the cage, the fixed guide and catwalk assembly, and the workshop. Each collection pair separates the structural silhouette from the close hardware. Boards, braces, rails, windows, roof seams and rivets are editable parts. Named material slots carry the painted steel, salt-worn timber, brass and warm glass. The kit is original project art and uses no external textures or add-ons beyond Blender’s included glTF exporter.

From the repository root, export edits made in the saved Blender file with:

```sh
blender --background --factory-startup --python-exit-code 1 \
  --python art/wrens-grotto/build.py -- --export-only
```

To regenerate the editable source and all three GLBs from the procedural recipe, run the command without `-- --export-only`. That command overwrites the editable source, so use export-only for hand edits. The export joins each kit’s structural pieces and close hardware into separate multi-material meshes without joining the parts in the source file.

The prefabs use metres and land in `game/assets/wrens-grotto/`. The workshop and rails share Wren’s local harbour datum. The cage has its own moving origin. Retain the prefab filenames and the `Structure` and `CloseDetail` export groups when replacing models. The runtime hides the rivets, seams and other close parts past 115 m and keeps the structural silhouette. Flight uses the existing arcade harbour approach rules. The visual assembly has separate simple box shapes for the deck, workshop and cage.

The restored lift uses the existing career clock and repair flag. `./play.sh -- --lanterns-preview` starts at Wren’s with the repaired lift in a disposable session. Use the normal Crown Run to see the cage parked before the repair.
