# Facility Escape

Facility Escape is a compact isometric action-adventure prototype built with Godot 4.7.2. It targets Windows Desktop and uses the GL Compatibility renderer. The current build is offline and code-driven: no network service or imported runtime art/audio asset is required.

## Current milestone

The current build is a four-sector campaign rather than a single-room slice:

- Research Annex, Coolant Deck, Core Access, and the final Containment Ring each have their own layout, palette, pickup placement, encounter mix, and lockdown wave.
- Main menu, pause, settings, sector-clear transition, death, restart, and final victory flows.
- A fixed 2D facility rendered through a 3/4 isometric projection with smoothed camera follow, player/enemy bobbing, projectile trails, animated objectives, crosshair feedback, hit flashes, camera shake, an objective step tracker, and an in-run controls strip.
- A visual-quality pass with mesh-batched floor rendering, layered backdrop/hazard lighting, practical light cones, dust motes, vignette falloff, animated route markings, and detailed machinery seams.
- A performance pass with cached BGM/SFX generation, a reusable SFX voice pool, passive menu redraw throttling, lighter scanline submissions, and a bounded render benchmark in `qa_notes/`.
- A full campaign loop: clear each sector's opening security, restore power, survive its lockdown, extract, then enter the next sector.
- Authored route validation keeps each sector's opening wave and power switch reachable before the sealed gate opens, then routes extraction through the newly opened facility path.
- Salvage and med-gel pickups charge a timed Overdrive ability (`Q`) that boosts weapon damage and adds a high-energy combat feedback layer.
- Procedurally generated looping BGM tracks, machine ambience, layered weapon/footstep/dash/impact/alarm/pickup/Overdrive SFX, and local settings/best-time persistence.

See `QA_REPORT.md` for the current regression and packaged-build verification record.

## Requirements

- Godot 4.7.2 with Windows export templates installed for Windows builds.
- Windows for the packaged release. The project itself can be opened on other desktop platforms supported by Godot.

## Open and run

1. Open Godot 4.7.2 and import/open `project.godot` from this directory.
2. Run the project with **Project > Run** or `F6`/`F5` as appropriate. The configured main scene is `res://main.tscn`; `F5` runs the project entry point.

From a terminal in the project directory, the equivalent commands are:

```text
godot --editor --path .
godot --path .
```

The executable name may be `godot4` on installations that use that command. The game creates its writable save at `user://facility_escape_save.json`; it does not write saves into the project folder.

## Export a Windows release

The repository includes the **Facility Escape** Windows Desktop preset in `export_presets.cfg`. Its executable path is `build/windows/FacilityEscape.exe`. The preset embeds the PCK, targets x86_64, and uses the standard S3TC/BPTC Windows texture setting while the project renderer remains GL Compatibility. Test scripts and `qa_notes/` are excluded from the release package.

In the editor: open **Project > Export**, select **Facility Escape**, and choose **Export Project**. From a terminal:

```text
godot --headless --path . --export-release "Facility Escape" build/windows/FacilityEscape.exe
```

Run the resulting `build/windows/FacilityEscape.exe` on Windows. The `build/windows/` output files are ignored by the repository's `.gitignore`.

## Project structure

```text
project.godot                 Project settings, main scene, input map, renderer
main.tscn                     Minimal Node2D entry scene
default_bus_layout.tres       Master, Music, and SFX audio buses
scripts/main.gd               Campaign state, simulation, level layouts, collision, rendering, and feedback
scripts/player/player.gd      Player state, movement, firing, dash, damage
scripts/enemies/enemy.gd      Drone/charger state and enemy behavior
scripts/systems/audio_controller.gd Generated music/SFX, playback pools, bounded caches, and shutdown
scripts/ui/ui.gd               Runtime-built menus, HUD, settings, death, victory
scripts/ui/ui_factory.gd      Shared UI palette, control builders, layouts, and time formatting
scripts/effects/visuals.gd    Reusable procedural draw helpers
scripts/systems/save_data.gd  Settings and best-time save data autoload
tests/qa_smoke.gd              Deterministic player/enemy smoke suite
tests/qa_progression.gd        Objective/restart/victory regression suite
tests/qa_collision.gd          Swept collision/gate/bounds regression suite
tests/qa_save.gd               Settings/best-time persistence regression suite
tests/qa_campaign.gd           Four-sector campaign and Overdrive regression suite
tests/qa_routes.gd             Opening-wave, power-switch, and extraction connectivity suite
tests/qa_input_flow.gd         Menu, control, pause/settings, and sector transition flow
tests/qa_gameplay_edges.gd     Projectile, death, pickup, status, debug, and audio-mute edges
tests/qa_audio.gd              Generated audio/cache/loop/shutdown regression under Dummy
tests/qa_soak.gd               Five simulated minutes with transient collection bounds
QA_REPORT.md                   Release verification record
assets/                       Reserved; no imported runtime assets at this milestone
scenes/                       Reserved; the current entry scene is at the project root
build/windows/                Windows export destination
```

The game world is simulated in ordinary 2D coordinates and projected at draw time. `main.tscn` contains only the root `Node2D`; gameplay objects and UI are created by script.

## QA

See [QA_REPORT.md](QA_REPORT.md) for the release checks, fixes, and the remaining limitation around literal interactive input capture on the development host.

## Attribution

See [ATTRIBUTION.md](ATTRIBUTION.md) for the current offline/procedural asset attribution record.

## Source checkout

Open `project.godot` in the Godot editor and press F6 or F5 to run. Packaged executables, tool downloads, and local QA output are not included.
