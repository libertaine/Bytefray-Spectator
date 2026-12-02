# Bytefray Spectator 0.1.0-alpha.3: compatibility

**Status: released on 2026-12-02 as a public prerelease.** This is an experimental alpha preview, released
on its own. Bytefray 6.0.0-alpha.3 continues to bundle Spectator 0.1.0-alpha.2,
and this release changes nothing in Bytefray.

The release's `SPECTATOR_BUILD.json` records the exact source commit, toolchain
and executables, and `SHA256SUMS` lists every release file.

| Item | Declaration |
| --- | --- |
| Application | Bytefray Spectator 0.1.0-alpha.3. The previous version is 0.1.0-alpha.2 (source `9ac26a0`), bundled with Bytefray 6.0.0-alpha.2 and 6.0.0-alpha.3 |
| What changed | The Broadcast Squad Roster and arena process highlighting (see `CHANGELOG.md`). Nothing else a presentation, a launch command or the Agent A view depends on |
| Engine | Godot `4.7.2.stable.official.ed1daf0bf`, with the official release export templates and the OpenGL Compatibility renderer |
| Executables | `bytefray-spectator.exe` (Windows x86_64) and `bytefray-spectator.x86_64` (Linux x86_64). Each is a single file with the pack embedded, and needs neither the Godot editor, Bytefray nor Python. They are not code-signed |
| Presentation manifest | `bytefray.spectator.manifest`, versions 1 and 2 read. Unchanged |
| Presentation documents | Broadcast `bytefray.spectator.broadcast` v1 and Agent A `bytefray.spectator.agent_view` v1. Unchanged |
| Match support | `bytefray-rules-6-alpha1` with entrants A and B, in the `broadcast` and `agent_a` perspectives. Unchanged |
| Bytefray presentations | Exports by Bytefray 6.0.0-alpha.2 and 6.0.0-alpha.3 (`bytefray spectator export`, Designer's View Last Match) open unchanged; both were qualified with this release. The bundled showcase, development fixture and production sample are unchanged |
| Launch options | `--fixture=showcase\|dev\|sample\|<presentation folder>`, `--perspective=broadcast\|agent_a`, `--tick=`, `--play`, `--speed=`, `--rendering=` and `--check` are unchanged. `--check` prints `PRESENTATION OK` and `CUE BANK OK` and exits 0 for a presentation that verifies |
| Bytefray Designer | Designer's launch command is unchanged: `bytefray-spectator -- --fixture=<presentation> --perspective=broadcast` |
| Using this release with Bytefray 6.0.0-alpha.3 | Set `BYTEFRAY_SPECTATOR` to this release's executable. Designer then launches it in place of the bundled 0.1.0-alpha.2. Designer's own discovery and launch code was exercised with it, but an installed Bytefray running this release has not been qualified, and Bytefray's documentation describes the bundled 0.1.0-alpha.2 |

## Platforms

| Platform | Status |
| --- | --- |
| Windows 11 x64 | Primary platform. Qualified on one Windows 11 host: automated checks, the exported executable, and real-window checks |
| Linux x86_64 | Evaluation build. Checked under WSL2 Ubuntu 24.04, headless and with Mesa llvmpipe software rendering. Native Ubuntu desktop qualification is deferred. Requires glibc 2.28 or later and an OpenGL 3.3 driver |
| macOS | Not built or qualified |

## Limitations

- Native Ubuntu desktop qualification is deferred.
- Arena highlighting is mouse-only.
- Co-located processes share the highlighting geometry of their shared hull and
  grouped nameplate.
- Squads larger than seven processes were qualified with synthetic squads only;
  no recorded agent has one.
- The MAINT-X3 label report remains open and unreproduced.
- In a scaled window, some static text pixels can differ by 1/255 after a
  Broadcast frame. This glyph-cache effect predates this release.
- The Spectator repository has no hosted CI. Qualification is local.
