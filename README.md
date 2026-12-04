# Bytefray Spectator

**Experimental / Alpha Preview (`0.1.0-alpha.3`).** The official experimental Godot
companion to [Bytefray](https://github.com/libertaine/Bytefray), a programmable-agent
arena in which Python agents compete over a circular memory space.
[Bytefray 6.0.0-alpha.4](https://github.com/libertaine/Bytefray/releases/tag/v6.0.0-alpha.4)
bundles Spectator 0.1.0-alpha.3 in its Windows installer. The same viewer is
available as a [standalone prerelease](https://github.com/libertaine/Bytefray-Spectator/releases/tag/v0.1.0-alpha.3) and adds the adaptive
[Squad Roster](#squad-roster-broadcast).

Spectator is a separate, experimental application maintained in its own repository.

Spectator plays verified recorded matches. Watch the circular arena in the
full-bleed **Arena Broadcast** presentation — with core fortress integrity strips,
squad status, tactical turning-point callouts, progressive telemetry scrubbing,
victory ceremony with slow-mo replay, and procedural combat cues — toggle the
1-key **Technical Inspector** (`I`) for frame-level action detail, or switch to the
isolated **Agent A** view (`Tab`) to compare complete Broadcast world state against
what Agent A was actually delivered. It never runs or decides a match during playback.

**Earlier video showcase (pre-Arena Broadcast preview):** [Watch earlier Bytefray Spectator footage on YouTube](https://www.youtube.com/watch?v=bWVifa9iEmw) *(recorded from an earlier preview before the 0.1.0-alpha.2 Arena Broadcast refresh; an updated 0.1.0-alpha.2 video is planned separately)*.

The bundled showcase runs with **Godot alone: no Bytefray or Python installation
is needed to watch it**. Use [Bytefray's public production exporter](#export-new-matches-with-bytefray)
to make a presentation from a completed, traced match.

## Alpha.3 Squad Roster and process highlights

The adaptive Broadcast roster shows every process for squads of up to seven at
full row size. Point at a row to locate the process in the arena, or click the
row to pin the highlight as it moves through playback.

![Mirage vs. Kudzu at tick 60, with Mirage's veil pinned](docs/media/alpha3/spectator-0.1.0-alpha.3-mirage-vs-kudzu.png)

![Mirage's phantom_3 pinned and veil pointed at, with both processes marked in the arena](docs/media/alpha3/spectator-0.1.0-alpha.3-mirage-veil-phantom3.png)

![Kudzu's seven processes, two of them breaching, with tendril_5 pinned](docs/media/alpha3/spectator-0.1.0-alpha.3-kudzu-seven-processes.png)

![A pinned phantom_3 followed during playback of Mirage vs. Kudzu](docs/media/alpha3/spectator-0.1.0-alpha.3-pinned-phantom3-playback.gif)

*Recorded Grand Tournament matches in Spectator 0.1.0-alpha.3. The animation
follows Mirage's phantom_3 from tick 74 at the automatic 5 ticks/s.*


## The recorded showcase

Harrier and Bastion compete in a 512-cell arena. Bastion captures Harrier's core at
tick 477. The seed-427 fixture was selected under a frozen protocol for a readable
contest; it is an upset, not a representative balance benchmark. Harrier won about
90% of the development candidate set. Agent source and fixture bytes remain frozen.

![Arena Broadcast decisive capture: Harrier vs. Bastion final dual-critical base race and core capture at tick 477](docs/media/alpha2/decisive-capture-showcase.gif)

*Authentic recorded climax from the bundled seed-427 showcase in Spectator 0.1.0-alpha.2 (ticks 470–477 at 1 tick/s): dual 2/8 critical base race, decisive `B/raider WRITE 250` capture, and victory ceremony.*

![Arena Broadcast at tick 320: Bastion holding at 1/8 core integrity under siege](docs/media/alpha2/arena-broadcast-tick-0320.png)

*Arena Broadcast at tick 320 (native 1280×800): Bastion down to 1/8 core integrity under heavy disruption, showing core fortress strips, squad roster, tactical turning-point feed, and progressive telemetry scrubber.*

## Watch it

Use **Godot 4.7.2**, a display and the OpenGL Compatibility renderer, or use the
[standalone executables](#standalone-executables), which need no Godot. This preview
is qualified on Windows; the Linux build is checked only under WSL2, and other
platforms remain unqualified.

1. Download or clone this source repository.
2. Open `project.godot` in Godot 4.7.2, allow resources to import, then press Play.
3. The verified showcase opens paused, in Filled Arcs Broadcast at tick 0.

With Godot on your PATH, the equivalent command is:

```powershell
godot --path .
```

Or use the PowerShell launcher with your own Godot path:

```powershell
./launch_showcase.ps1 -Godot 'C:/path/to/Godot_v4.7.2-stable_win64.exe'
./launch_showcase.ps1 -Godot 'C:/path/to/Godot_v4.7.2-stable_win64.exe' -Perspective agent_a -Tick 440 -Speed 20 -Play
```

`GODOT` can supply the launcher path instead. The viewer rejects presentation files
whose hashes disagree with their manifest. A first launch may take time to import
resources. The Compatibility renderer still needs an available display/graphics driver.

### Standalone executables

[Download Spectator 0.1.0-alpha.3](https://github.com/libertaine/Bytefray-Spectator/releases/tag/v0.1.0-alpha.3) for single-file executables that need neither the Godot
editor, Bytefray nor Python: `bytefray-spectator.exe` (Windows x86_64) and
`bytefray-spectator.x86_64` (Linux x86_64, an evaluation build; run `chmod +x` first).
Each bundles the viewer, the showcase, the development fixture, the production
sample and the cue bank. Check a download against the release's `SHA256SUMS`.
`SPECTATOR_BUILD.json` records the exact source commit and toolchain, and the
third-party notices archive carries the Godot license and notices. The executables
are not code-signed, so Windows SmartScreen may warn on first start.

`packaging/` builds the same executables. With Godot 4.7.2 and its export templates
installed (Editor > Manage Export Templates):

```powershell
./packaging/build.ps1                  # build/windows/bytefray-spectator.exe (+ the Linux build)
```

```bash
GODOT=/path/to/Godot_v4.7.2-stable_linux.x86_64 packaging/build.sh   # build/linux/bytefray-spectator.x86_64
```

Each script exports, then runs the build's own `--check` on the bundled
presentations. `--check` reports whether a presentation and the cue bank
verify, then exits. Run the result directly:

```powershell
./build/windows/bytefray-spectator.exe
./build/windows/bytefray-spectator.exe -- --fixture='D:/Matches/presentation' --perspective=agent_a
```

The export presets live in `packaging/export_presets.cfg`. The project-root
`export_presets.cfg` stays git-ignored, so no signing settings are ever
committed. Godot exports are not byte-reproducible, so a rebuild of the same commit
has different hashes from the released executables. Windows builds are checked
natively; Linux builds are checked under WSL2 Ubuntu 24.04 (headless and with
software rendering), not on a native Ubuntu desktop.

## Open a presentation

Use **File > Open Presentation** (Ctrl+O) and choose a presentation folder, or
drop the folder (or its `manifest.json`) on the window. **File > Open Bundled
Showcase** returns to the showcase. A presentation that does not verify is
rejected and shows nothing. A newly opened presentation starts paused at
tick 0 in Broadcast. See the [presentation contract](docs/PRESENTATION_CONTRACT.md).

## Use with Bytefray Designer

Bytefray 6.0's Agent Designer launches Spectator. For a completed two-entrant
V6 alpha1 match, **View Last Match** runs Bytefray's production exporter in the
background. The exporter verifies the match's result, replay and trace, then
opens the verified presentation here:

```text
bytefray-spectator -- --fixture=<presentation> --perspective=broadcast
```

Point Designer at a build with `BYTEFRAY_SPECTATOR` (the executable, its folder,
or this project folder together with `BYTEFRAY_GODOT`/`GODOT`). You can also
unpack a build into `<Bytefray data root>/spectator/` or put
`bytefray-spectator` on `PATH`. Every other match, and every match when
Spectator is not found, keeps Bytefray's Pygame viewer. Spectator behaves
identically however it is started.

The Bytefray 6.0.0-alpha.4 Windows installer launches the bundled Spectator
0.1.0-alpha.3. If you use the wheel, point Designer to the standalone executable
using one of the discovery paths above. See the [Bytefray Alpha 4 compatibility record](https://github.com/libertaine/Bytefray/blob/v6.0.0-alpha.4/docs/releases/BYTEFRAY_6_0_0_ALPHA_4_COMPATIBILITY.md).

## What each perspective shows

**Broadcast** shows recorded ownership, processes, actions and delivered samples,
core status and the recorded result. Filled Arcs groups adjacent cells with the
same owner; Classic retains the individual-cell view. Captions distinguish samples
from delivery and applied actions from refusals. The decisive capture/result appears
only when the recorded elimination is available.

### Squad Roster (Broadcast)

The two Broadcast wing cards list **every process** of each entrant, in the
recorded anchor order, under a heading that counts them
(`SQUAD ROSTER • 7 PROCESSES`). `N ACTIVE` on the right counts the processes
acting in the current tick; disrupted and eliminated processes are not counted.

- **Size.** Squads of 3 or fewer keep the 224 px cards. A larger squad sizes
  both cards to the larger squad, at the standard row size for every bundled
  agent (up to 7 processes) at every supported window size, with the match feed
  still showing its 6 turning points. Squads too large for that use compact rows
  (the same text, less padding), so up to 12 fit at the smallest stage. Only a
  larger squad still (no recorded agent has one) ends with a `+N MORE` row naming
  the processes left out; the pinned process and the most recently active ones
  stay in view, still in roster order. Nothing is left out silently.
- **Rows.** Each row shows a three-pip activity trail (one pip for each of the
  last 3 ticks, oldest first, coloured by what the process did), the process id
  as recorded and the arena labels write it (`veil @79`), and the verb of its
  latest recorded action, fading over the same 3 ticks as the ring effects.
  A core recovery tints the row mint and a breach tints it red, for as long as
  the ring shows the event.
- **Pointing and pinning.** Pointing at a row outlines it in gold and marks that
  process on the ring: a gold reticle on its hull and a gold border on its
  nameplate. Clicking the row pins the mark so the process can be followed while
  it moves; clicking it again removes the pin. A pin survives seeks and restart,
  and is dropped when another presentation is opened or the view switches to
  Agent A. The marks show only while the roster does (not in the Technical
  Inspector or while the Auto-Focus camera is zoomed in).

Verbs come only from recorded fields: the same action records the ring and the
match feed draw. When a process acted more than once in a tick, the row shows the
most significant action.

| Verb | Recorded basis |
| --- | --- |
| RECOVERING | An applied WRITE that returned one of the process's own core cells to its owner |
| BREACHING | An applied WRITE that took a cell of the opponent's core |
| ATTACKING | An applied WRITE that took a cell the opponent owned, or a WRITE on a cell where an opponent process stood |
| CLAIMING | An applied WRITE that took an unowned cell |
| WRITING | An applied WRITE that changed no ownership |
| CORE FOUND / BREACH READ / PROBING | A READ that discovered the enemy core / found its own core held by another owner / anything else |
| SCANNING / CONTACT / REACQUIRED | A SENSE issued / its delivery classified as first contact / as reacquiring a contact |
| DEPLOYING / MOVING | The first MOVE off the core base / any other MOVE |
| DISRUPTED / ELIMINATED | The process is disrupted at tick end / its entrant is eliminated |
| READY | No applied action in the last 3 ticks |

There is no DEFENDING verb: the record has no defence action, and the one recorded
defensive act, retaking an own core cell, is RECOVERING. Refused actions are not
shown. Press **H** for the Squad Roster help beside the keyboard help, or **L**
for the legend. The roster, its counts, its verbs and its marks exist only in
Broadcast; the Agent A view is unchanged and keeps its own process list.

**Agent A** follows Harrier's delivered knowledge: its core/processes, own actions,
received READ/SENSE samples and remembered anonymous contacts. Switching perspective
maps tick boundaries; it does not expose an opponent's hidden decision timing.
Agent A never displays the winner or passive match-length label. Seeking to the end
or exhausting its record reveals the record boundary; that navigation limitation
is disclosed, rather than treated as a live competitive-agent interface.

Each perspective starts from its own file. A `--perspective=agent_a` start reads,
verifies and parses only `manifest.json` and `agent_a.json`, and checks that
`broadcast.json` is present at its listed size without reading it, so starting
Agent A takes no longer for a longer hidden match. Broadcast's file is read,
verified and prepared the first time Broadcast is shown (the first `Tab` or
perspective-menu switch) or by `--check`, and is then kept for that
presentation. If it fails verification at that point, the whole presentation is
rejected, as it would be when opened in Broadcast. The time to open Broadcast
itself depends on the match it shows. Agent A's own record still has the length
Agent A was delivered.

Procedural effects accompany recorded actions, including tactical cues for `READ`
discoveries, contact reacquisition and core recovery. Tactical turning points also
appear in the caption bar and side panel (Broadcast shows recorded match events;
Agent A shows delivered receipts only). The opening and Broadcast winner sequences
use original **nonverbal electronic cues**, not a spoken announcer. Agent A hears
no winner cue. Seek, restart, switching and mute clear old sounds.
See [audio provenance and the excluded legacy speech assets](docs/AUDIO_ASSETS.md).

## Controls

| Control | Action |
| --- | --- |
| Space | Play / pause |
| Left / Right | One recorded frame back / forward |
| Shift+Left / Shift+Right | One tick back / forward |
| Home / End | Restart / recorded end |
| G or the Tick box | Go to a tick (Escape leaves the field) |
| Tab | Switch Broadcast / Agent A |
| I | Toggle Arena Broadcast / Technical Inspector |
| V | Toggle Wide / Auto-Focus Broadcast camera |
| S | Toggle Slow-Mo (0.35x) playback speed |
| - / + or Speed | Playback speed, in ticks per second |
| Rendering | Filled Arcs / Classic (mouse after launch, or `--rendering=`) |
| L | Legend |
| Mouse over / click a Squad Roster row (Broadcast) | Mark that process on the ring / pin the mark (click again to remove it) |
| M, Sound, volume slider | Toggle / adjust effects and arcade cues |
| H, F1 or ? | Keyboard help |
| Ctrl+O or File menu | Open a presentation folder; File also reopens the bundled showcase or quits |

The timeline seeks by tick. Playback visits the recorded exchanges in order within
each tick; it does not simulate new decisions. Automatic speed is 2 ticks/s up
to 60 ticks and 5 ticks/s above 60. Broadcast uses the recorded match length,
and Agent A uses the public tick limit. The Speed menu, speed keys and
`--speed=` select an explicit rate that carries across perspective switches and
restarts. Opening or reopening a presentation resets speed to the automatic
default. Sound starts with a short opening sequence when playing from tick 0;
seek or switch skips it.

## Open another exported presentation

A presentation directory contains `manifest.json`, `broadcast.json` and
`agent_a.json`. Pass the directory after Godot's `--` separator:

```powershell
godot --path . -- --fixture='C:/path/to/presentation' --perspective=broadcast
godot --path . -- --fixture=dev --perspective=agent_a --tick=100
```

Viewer options, all passed after `--`:

- `--fixture=showcase|dev|sample|<directory>`
- `--perspective=broadcast|agent_a`
- `--tick=<n>`
- `--speed=1|2|5|10|20|60|200` (ticks per second)
- `--rendering=filled_arcs|classic`
- `--play`
- `--check`: report whether the presentation (both perspectives' files, whichever
  `--perspective` is given) and the cue bank verify, then exit (0 = both verify,
  1 = presentation rejected, 2 = cue bank failed)

### Automate presentation checks on Windows

The standalone Windows viewer is a GUI executable. A direct interactive launch
can return before the check completes. In PowerShell, wait for the process and
redirect its output to files. The process object's exit code reports the check result.

```powershell
$checkDir = New-Item -ItemType Directory -Path (Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid()))
$exe = (Resolve-Path './bytefray-spectator.exe').Path
$fixture = (Resolve-Path './presentation').Path
$log = Join-Path $checkDir 'godot.log'
$arguments = @('--headless', '--log-file', ('"' + $log + '"'), '--', ('"--fixture=' + $fixture + '"'), '--check')
$check = Start-Process -FilePath $exe -ArgumentList $arguments -Wait -PassThru -WindowStyle Hidden `
    -RedirectStandardOutput (Join-Path $checkDir 'stdout.txt') `
    -RedirectStandardError (Join-Path $checkDir 'stderr.txt')
Get-Content (Join-Path $checkDir 'stdout.txt'), (Join-Path $checkDir 'stderr.txt')
$check.ExitCode
```

`--log-file` is a Godot option and goes before `--`. This keeps the check
out of the viewer's usual rotating log. To isolate all `user://` files on
Windows, set `APPDATA` to a fresh directory in the test child's environment.
On Linux, set `XDG_DATA_HOME` for the test process. The viewer's
[Godot data paths](https://docs.godotengine.org/en/stable/tutorials/io/data_paths.html)
apply to both the source project and the standalone viewer.

The launcher takes the same choices as `-Perspective`, `-Tick`, `-Speed`,
`-Rendering` and `-Play`.

The `dev` fixture is Bytefray's sensing teaching demo, run with seed 0: Window Scout
against a stationary opponent. It ends in a tie at the 1,000-tick limit and exists
for development checks. The `sample` fixture (`fixtures/production_sample`) is one
ordinary V6 match exported by Bytefray's production exporter (manifest version 2):
Window Scout against Roaming Reacquirer, seed 1, 120 ticks, declared before the
run and not selected. It also exists for development checks. The showcase is the
recorded match to watch.

Raw replay files are not direct Godot inputs. Only supported, verified exports can
be opened; arbitrary replay formats are not promised compatible.

## Export new matches with Bytefray

Bytefray 6.0 exports ordinary completed two-entrant V6 alpha1 matches itself. No
pin, `match.json` or Python in this repository is involved:

```powershell
bytefray spectator export --source '<Bytefray match folder>' --out '<new presentation folder>'
```

The match folder holds `result.json`, `replay.jsonl` and `trace.jsonl`, which
Designer writes for every V6 alpha1 match. The export fails closed on anything
that does not verify. The [presentation contract](docs/PRESENTATION_CONTRACT.md)
describes what this viewer accepts.

## Reproduce a historical prototype export

The exporter pin is **`9c81718d057c8cd021f6d1cc7938ea19881b78e1`**, naming exact
Bytefray engine/client package bytes. That commit has not been published in the
public Bytefray repository, so it is not available there. Cloning public Bytefray or using an ordinary release does not supply an interchangeable
exporter dependency for the historical showcase. The public production exporter above
uses Bytefray's current match artifacts.

If you have the exact locally supplied source and Python 3.13 with its dependencies,
choose output directories **outside that Bytefray checkout**:

```powershell
python exporter/run_match.py --bytefray-root '<pinned-checkout>' --agent-a agents/spectator_harrier --agent-b agents/spectator_bastion --seed 427 --out '<new-source-directory>'
python exporter/spectator_export.py --bytefray-root '<pinned-checkout>' --source '<source-directory>' --out '<new-presentation-directory>'
```

The source directory needs canonical replay/result/trace files and one supported
provenance record (`match.json` or the teaching-demo `demo.json`). The exporter
verifies its pin, replay and outcome before projecting delivered information.
Do not repin, regenerate the frozen fixtures or edit digests to make incompatible
source appear valid.

## Development checks

Godot-only checks require no Bytefray installation:

```powershell
godot --headless --path . --import
godot --headless --path . --script res://tests/smoke_test.gd
godot --headless --path . --script res://tests/fixture_check.gd -- --fixture=showcase
godot --headless --path . --script res://tests/fixture_check.gd -- --fixture=dev
godot --headless --path . --script res://tests/memory_ring_check.gd
godot --headless --path . --script res://tests/sound_check.gd
godot --headless --path . --script res://tests/tactical_feedback_check.gd
godot --headless --path . --script res://tests/presentation_check.gd
godot --headless --path . --script res://tests/fixture_check.gd -- --fixture=sample
godot --path . --script res://tests/memory_ring_pixels.gd
```

`presentation_check.gd` covers manifest versions 1 and 2, every rejection
rule, repeated loading (including during playback), the File menu, the open
dialog, drag-and-drop and launch-option parsing. `acceptance_dump.gd` records
what the viewer shows when launched exactly as Designer launches it. The
pytest module below uses it.

The last command needs a real renderer; headless results are not native rendering
or human validation.

The Python checks use Python 3.13 with pytest. Set `GODOT` to your Godot 4.7.2
console executable for the tests that drive Godot. Then run
`python -m pytest --basetemp='<new-directory>'` and `python -m ruff check .`.

- Without `BYTEFRAY_ROOT`, pytest runs the tests that need only this repository and
  Godot. These cover agent source rules, fixture declarations and manifests,
  presentation files, cue provenance, and Godot sound and showcase playback. The
  exporter, match-reproduction and knowledge-isolation tests are skipped, each with
  the reason "needs unpublished pinned Bytefray source".
- Those skipped tests need the exact local unpublished pinned Bytefray source. To run
  them, set `BYTEFRAY_ROOT` to that checkout and keep `--basetemp` outside it. There
  is no default location.
- Pygame is needed only for the V6 viewer comparison check.
- `exporter/tests/test_production_presentations.py` checks the bundled production
  sample and the viewer's handling of it without Bytefray. With
  `BYTEFRAY_PRODUCTION_ROOT` set to a Bytefray checkout that has
  `battle_client/spectator_export.py`, it also checks two more things. The production
  exporter must reproduce the frozen showcase documents byte for byte. And a freshly
  played Bytefray match must export and play here with the viewer showing exactly
  Bytefray's recorded actions, deliveries and result. Without that variable those
  tests are reported as skipped.

Contributions must preserve frozen agent/fixture/protocol bytes, explicit contracts
and upstream knowledge filtering. Historical source identifiers and audio exclusions
are explained in [historical provenance](docs/HISTORY_PROVENANCE.md).

## Repository layout

| Path | Contents |
| --- | --- |
| `project.godot`, `scenes/`, `scripts/` | The Godot viewer. `scripts/main.gd` is the entry point, `broadcast_effects.gd` holds broadcast-only effects, and `sound_*.gd` and `announcer.gd` play the procedural audio |
| `fixtures/showcase/`, `fixtures/dev/` | `fixture.json` declarations, `source/` match artifacts and `presentation/` exported files. The showcase also has `selection/` evidence |
| `fixtures/production_sample/` | One ordinary V6 match exported by Bytefray's production exporter (manifest version 2), with its declaration and source artifacts |
| `packaging/` | Export presets and build scripts for standalone Windows and Linux executables |
| `agents/` | The frozen showcase agents `spectator_harrier` and `spectator_bastion` (see [agents/README.md](agents/README.md)) |
| `audio/announcer/` | The procedural cue bank and `voice.json` (see [audio assets](docs/AUDIO_ASSETS.md)) |
| `bytefray.pin.json` | The Bytefray commit and packages the exporter must import |
| `exporter/spectator_export.py` | Read-only exporter: match artifacts to `broadcast.json`, `agent_a.json` and `manifest.json` |
| `exporter/run_match.py`, `make_dev_fixture.py`, `showcase_search.py` | Match runner, development-fixture generator and showcase candidate search (all need the pinned Bytefray source) |
| `exporter/capture_v6_viewer.py` | Renders Bytefray's own V6 sensing viewer for same-match comparison (needs the pinned source and pygame) |
| `exporter/make_arcade_cues.py` | Generates and checks the cue bank; `--name <agent>` adds a motif for a new agent's name |
| `exporter/tests/` | pytest suite; `agents/` holds test-only opponents |
| `tests/*.gd` | Godot checks: smoke, fixture, presentation handling (`presentation_check.gd`), Agent A startup isolation (`agent_a_startup_check.gd`), memory ring (headless and native pixels), sound and tactical feedback (`tactical_feedback_check.gd`). The tools are `acceptance_dump.gd` (what the viewer shows, for comparison with Bytefray's records), `capture_frames.gd` and `record_frames.gd` (fixed 1280x800 screenshots and frame recordings; need a real renderer), `render_announcer.gd` (renders the cues to WAV) and `agent_view_trace.gd` (records what the Agent A view shows) |
| `launch_showcase.ps1` | Opens the showcase with a chosen perspective, tick, speed, rendering and play state |
| `docs/` | Phase records and evidence |

Further reading:
- [the showcase selection protocol](docs/P0_SHOWCASE_SELECTION_PROTOCOL.md) and
  [its result](docs/P0C_SHOWCASE_SELECTION_01.md);
- [the readable broadcast review](docs/P1_READABLE_BROADCAST_REVIEW_01.md);
- [the Filled Arcs memory visualization](docs/FILLED_ARCS_MEMORY_VISUALIZATION_01.md).

## Limits and license

This is a recorded presentation preview. Independent human usability and listening
evaluation remain pending. Windows automated checks do not qualify other platforms
or establish manual accessibility. The selected match is not a gameplay balance claim.
The standalone executables are an experimental alpha release. The Linux build is
checked only under WSL2 (headless and with software rendering), not on a native
Ubuntu desktop.

[MIT LICENSE](LICENSE), copyright 2026 Rod Satterfield. The current procedural cue
bank is project-authored PCM; no assertion of MIT rights for the excluded Microsoft
David Desktop output is made. See [audio assets](docs/AUDIO_ASSETS.md). The
standalone executables also contain Godot Engine 4.7.2 (MIT) and the third-party
components its `COPYRIGHT.txt` lists; the release's third-party notices archive
carries both files.
