# Changelog

## Unreleased — correctness and reliability pass

- Fixed fast projectile tunneling through actors and made projectile hits respect which came first: a target or a wall. Player shots now stop at blockers between the player and muzzle.
- Removed faded enemy corpses after their lifetime, prioritized lethal damage over same-frame extraction, and cleared displayed status text when a new sector starts.
- Raised pickup charge so the authored salvage in sectors 07–09 can activate Overdrive; the campaign test now collects real pickups.
- Restricted F3 invulnerability to active debug runs, reset it at restart, and keep assisted runs out of best-time records.
- Made zero audio sliders mute their buses, fixed the looping lockdown SFX, quantized footstep pitch, and capped generated SFX streams at 64.
- Moved generated audio playback and teardown into `scripts/systems/audio_controller.gd`; moved reusable UI styles/layout helpers into `scripts/ui/ui_factory.gd` and improved dim-text contrast.
- Isolated the save persistence test in a unique temporary file and made the VSync regression follow the user's saved preference.
- Added headless input-flow, gameplay-edge, audio, and five-minute simulated soak suites.

## Unreleased — visual quality and performance pass

- Rebuilt the static isometric floor as a cached colored mesh with a batched grid, removing hundreds of per-frame polygon submissions.
- Added a deeper facility presentation: stepped backdrop gradient, hazard bloom, practical light cones, drifting dust motes, vignette falloff, animated route strips, and inset machinery seams/lights.
- Cached generated BGM streams and waveform SFX, and replaced one-node-per-event audio allocation with a reusable 24-voice SFX pool.
- Reduced passive menu/pause redraw cadence and thinned scanline submissions while preserving the CRT treatment.
- Added a bounded render-path benchmark; the stressed authored scene measured 5.65 ms/frame (177.03 FPS) on the development RTX 4070 host.
- Fixed an unwinnable campaign-route bug: sector power switches and opening waves now stay on the accessible side of sealed gates, while post-lockdown extraction routes deliberately use the newly opened paths.
- Added `tests/qa_routes.gd` to validate opening-wave reachability, pre-power switch access, and post-power extraction connectivity for all four sectors.

## Campaign expansion and feel pass

- Expanded the campaign to four sectors: Research Annex, Coolant Deck, Core Access, and the new Containment Ring finale.
- Added distinct layouts, palettes, hazard placements, pickups, enemy mixes, and escalating lockdown encounters per sector.
- Added sector-clear transition UI with continuation into the next sector and a final campaign victory state.
- Added salvage-powered Overdrive (`Q`): pickups charge a timed damage boost with a dedicated HUD meter, aura, flash, shake, and activation SFX.
- Added a four-step objective tracker, explicit in-run control strip, four-sector route preview, campaign completion label, and clearer pause copy.
- Added smoother exponential camera follow, player/enemy idle bob, movement-aware animation, projectile trails, animated pickups/objectives, cursor crosshair feedback, hit flashes, and directional camera shake.
- Added generated looping BGM tracks with an intensity shift for lockdowns, layered footstep/weapon/dash/impact/alarm/pickup SFX, and sector-specific score changes.
- Established a playable isometric facility slice with menu, pause, settings, death, and victory flows.
- Added the combat/progression loop: initial drone wave, power restoration, lockdown with drones and chargers, and extraction elevator completion.
- Added procedural 2D rendering, generated ambience/SFX, hazard damage, pickups, contextual interactions, and local settings/best-time persistence.
- Added the Windows Desktop release preset for Godot 4.7.2 with an embedded PCK and output at `build/windows/FacilityEscape.exe`.
- Added run/export, controls, project structure, and offline/procedural attribution documentation.
- Final release QA fixed restart enemy contamination, thin-wall/gate tunneling, charger boundary overlap, saved VSync initialization, camera/depth ordering, and normal-shutdown audio leaks.
- Added deterministic progression and collision regression suites; rebuilt and revalidated the packaged Windows executable and ZIP.
- Added a save-data regression suite covering fullscreen, resolution, VSync, audio settings, and best completion time persistence.

### QA

- Added deterministic `tests/qa_smoke.gd` coverage for movement, dash, damage, drone attacks/death, and charger telegraph/recovery.
- Added `tests/qa_campaign.gd` plus ignored end-to-end campaign playtest scripts covering all four sector transitions, Containment Ring, Overdrive, and final victory flow.
- Verified headless project startup, Windows export, two packaged headless launches, and a responsive windowed packaged launch.
- See `QA_REPORT.md` for the detailed evidence and the host limitation on observing a literal manual playthrough.
