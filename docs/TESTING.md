# Validation

Run `./tools/godot --headless --script tests/run.gd` and `./tools/godot --headless --quit-after 30`. A failing suite must exit nonzero. Use the full matrix in REQUIREMENTS.md section 22. Separately inspect the camera, mouse capture, audio, fit and motion on a physical display. Exercise both hands, grips, all drills, every difficulty, manual recoveries, passing and a full match. Measure 1080p frame times including low percentiles on both targets. Automated tests alone cannot verify realism.

## Executed on 2026-12-20

On Apple M1, macOS 26.6.2, Godot 4.8 stable 6b1d9928d, run `./tools/check` after import. It checks completion markers, errors and exit status.

| Test | Observed outcome |
|---|---|
| tests/run.gd | 58 checks, zero failures. Includes static flex 56.80 mm, activation threshold, grounding, sweep, grip, gait, all five drills, boundary losses, timing and cards. |
| tests/integration.gd | 1,329 assertions, zero failures. Most repeat AI invariants over ticks. Includes configuration and snapshot round trips, simulated mouse extension, pause, command sequence, injected final signal, final salute, rematch and home. |
| tests/match.gd | Seeded B vs C, 13–15 in 44,170 ticks. Natural simulation contacts, no injected scoring. |
| tests/benchmark.gd | Two weapons and swept contact, 240 warm-up and 4,800 measured ticks per run. 16/24/32 spans measured 24/34/43 μs median and 67/80/90 μs p99. Contact counts 29/27/38 indicate resolution sensitivity. |
| tests/display.gd | 360 measured frames after 70 warm-up frames. Metal Mobile, 1920 × 1080 render texture displayed in a constrained 1920 × 918 window. Median 6.929 ms, p95 8.236 ms and p99 9.024 ms. Short run only. |

The native suite ran without the sandbox certificate lookup warning. Standard sandboxed Godot launches can log a macOS system certificate lookup failure. No network is needed. tests/preview.gd writes native frames to .tools for inspection. Preview frames were inspected for Home, settings, practice and active bout. The display test found a playback shutdown warning, resolved on rerun by stopping audio and draining the mixer before quit. French voice enumeration returned 18 entries. Speech intelligibility, audio mix, input latency, extended frame pacing, Windows behavior and human fencing playtests remain unverified.
