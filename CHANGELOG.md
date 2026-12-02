# Changelog

This changelog records notable user- and developer-visible changes to Bytefray Spectator.

## [0.1.0-alpha.3] - unreleased (release candidate)

Alpha 3 is a standalone release of the viewer, with Windows x86_64 and Linux
x86_64 executables. It makes the Broadcast Squad Roster show every process of
a squad and what each one is doing, and lets the viewer mark a process on the
arena ring and follow it. Bytefray 6.0.0-alpha.3 continues to bundle 0.1.0-alpha.2.
See the [compatibility record](docs/releases/BYTEFRAY_SPECTATOR_0_1_0_ALPHA_3_COMPATIBILITY.md).

### Added

- **Adaptive Squad Roster with arena process highlighting (SPEC-R1):**
  - The Broadcast Squad Roster cards list every process of both entrants under a process count (`SQUAD ROSTER • 7 PROCESSES`) and an `N ACTIVE` count of processes acting this tick. Squads of 3 or fewer keep the 224 px cards; larger squads size both cards to the larger squad, at the standard row size for every bundled agent (up to 7 processes) at every supported window size while the match feed keeps its 6 turning points. Compact rows fit up to 12 processes at the smallest stage, and only a larger squad ends with a `+N MORE` row that names every process it leaves out.
  - Each row shows a three-tick activity trail, the recorded process id and cell, and the verb of its latest recorded action (`RECOVERING`, `BREACHING`, `ATTACKING`, `CLAIMING`, `WRITING`, `CORE FOUND`, `BREACH READ`, `PROBING`, `SCANNING`, `CONTACT`, `REACQUIRED`, `DEPLOYING`, `MOVING`, `DISRUPTED`, `ELIMINATED`, `READY`), derived only from the recorded action fields the ring and match feed already draw. A core recovery tints its row mint and a breach red while the ring shows the event.
  - Pointing at a roster row outlines it and marks that process on the arena ring (a gold reticle on its hull and a gold nameplate border); clicking pins the mark so the process can be followed as it moves, and clicking again removes it. Pointer and pin are Broadcast-only: opening a presentation or switching to Agent A drops them, and returning to Broadcast restores neither.
  - The legend (`L`), a Squad Roster help panel beside the keyboard help (`H`, Broadcast only), the Arena Telemetry key and the README explain the verbs, `RECOVERING`, `BREACHING`, trails, counts, highlighting and the `+N MORE` row.
  - `tests/roster_check.gd` covers the geometry at every supported stage size for squads of 1-16 (beyond 7 synthetic), the row models, text fit, every verb rule, the pointer and pin paths, the help and legend, Agent A isolation, and (with `SPECTATOR_GT_DIR`) process identity, counts, recorded core events, the mark following its process through playback, scrubbing and restart, and sequential loading on the Grand Tournament showcase.
- The project records its version (`application/config/version`), and the release compatibility record is in `docs/releases/`.

### Fixed

- The Broadcast Squad Roster no longer shows at most three processes per entrant with no count of the rest (SR-1): Mirage's `veil` and `phantom_3` and Kudzu's `tendril_3` to `tendril_6` were never listed, although they made 772 of the 2,212 recorded core recoveries and breaches in the Grand Tournament showcase.
- A roster row no longer reads `ATTACKING` for every WRITE: a process retaking its own core cell reads `RECOVERING`, and an unowned cell taken reads `CLAIMING`. The Broadcast telemetry no longer derives the old per-process status at all.

### Compatibility

- Presentation-only change. Manifest schemas (v1 and v2), the `broadcast.json` / `agent_a.json` schemas, the launch options, Designer's launch command and the bundled presentations are unchanged; presentations exported by Bytefray 6.0.0-alpha.2 and 6.0.0-alpha.3 open as before. The Agent A view is unchanged.

## [0.1.0-alpha.2] - 2026-11-29

Bundled with Bytefray 6.0.0-alpha.2 (2026-11-29) and, unchanged, with Bytefray 6.0.0-alpha.3 (2026-11-30). Source `9ac26a0`.

### Added

- **Tactical feedback for Active Sensing playback (R1-A):**
  - Factual `READ` discovery classification in Broadcast (`enemy_core`, `enemy_cell`, `own_core_damaged`) with per-entrant `(address, owner)` deduplication so routine and repeat reads stay visually and audibly quiet, and strictly receipt-only `READ` discovery classification in Agent A (`enemy_owned`, `own_core_damaged`, `own_core_recovered`) from `agent_a.json` alone.
  - Positive `SENSE` delivery classification distinguishing `first_contact`, `confirm` (unchanged stationary anchor), and `reacquire` (new or relocated anchor), with an outer gold target ring on reacquired contacts.
  - Visual cues on the arena ring and legend for `READ` discoveries (diamond markers with dashed inspection spokes), double concentric rings on core recoveries, and emphasized initial `core_base` deployment arcs.
  - Deterministic procedural audio cues for `read_discovery`, `reacquire`, and `core_recovery` (26 cached voice variants total), rebalanced priority hierarchy, lowered routine texture amplitudes, and a `TACTICAL_RESERVE` token budget so routine writes/senses/moves never starve tactical turning-point cues.
  - Live caption turning-point headlines during playback, `READ` and deployment outcome wording, `read_discoveries` counts in tick summaries, and `Tactical turning points:` / `Tactical turning points (delivered):` side-panel histories.
  - Headless R1-A regression suite (`tests/tactical_feedback_check.gd`) covering event classification, audio priority, Agent A launch-speed isolation, real-key `Tab` focus behavior, and seek/step determinism.

### Changed

- Short matches (60 ticks or fewer) now default to `2 ticks/s` in Broadcast while longer matches remain at `5 ticks/s`. Direct `--perspective=agent_a` launches without `--speed=` judge only by the public `tick_limit` so the default speed never reveals hidden match length.

### Fixed

- A direct `--perspective=agent_a` start, and a reload into Agent A, no longer read, verify, parse or prepare `broadcast.json`, so Agent A's start no longer takes longer for a longer hidden match. Broadcast's file is checked for presence and size at start, then read, verified and prepared on the first switch into Broadcast or by `--check`; a file that fails verification then rejects the presentation. Preparing it during playback does not advance the playhead. Covered by `tests/agent_a_startup_check.gd`.
- `Tab` now switches reliably between Broadcast and Agent A on every key press without parking focus in playback buttons or the jump-to-tick field (`_jump` uses `FOCUS_CLICK`; playback controls use `FOCUS_NONE`; `G` and clicks still focus the jump field and `Escape`/`Tab` release it).

### Compatibility

- Presentation-only enhancement: simulation behavior, replay semantics, manifest schemas (v1 and v2), `broadcast.json` / `agent_a.json` schemas, and Bytefray production exporter outputs remain unchanged.
