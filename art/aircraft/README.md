# Hero aircraft kit (`albatross.glb` & `moth.glb`)

Original procedural Blender 4.2 models for the player's twin-engine workhorse flying boat (**Albatross**) and dorsal-pylon gull-wing courier (**Moth**), using the locked Slipway & Spire palette with zero external textures.

Rebuild editable source and game exports:

```bash
blender --background --threads 2 --python-exit-code 1 --python art/aircraft/build.py
```

Outputs:
- `art/aircraft/aircraft_kit.blend`
- `game/assets/aircraft/albatross.glb` (`PropLeft`, `PropRight` animated hubs)
- `game/assets/aircraft/moth.glb` (`PropCenter` animated hub)
