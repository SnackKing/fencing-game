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

## Blade-contact regression

Run `./tools/check`. tests/contact.gd sweeps through span interiors at 24 m/s using 16, 24 and 32 spans, then holds two simulated blades in opposition. A separate YZ intersection calculation tracks their signed lateral gap as the crossing slides. Check the previous curve, loaded duration, both point displacements and arc length on every run.

tests/parry.gd feeds an identical thrust to two athletes 1.84 m apart and changes only the timing of a hand and point sweep. The original build recorded contact at tick 57 but still scored at tick 69. The corrected build moved the attacking point from x = −44 mm in the open trial to −305 mm in the parried trial at tick 68, with no guard impact. The timely parry prevented activation through withdrawal. Both open and late cases scored at tick 68. This is a controlled gameplay regression, not a measured deflection target.

The updated native run passed 77 simulation checks and 1,329 integration assertions. B vs C completed 8–15 at tick 38,889. The weapon benchmark at 16/24/32 spans measured 25/34/44 μs median and 218/248/264 μs p99. Earlier frame timings predate this fix.

## Sustained pressure, flèche and equipment

Run `./tools/check`. The native run passed 282 simulation checks and 1,332 integration assertions. The seeded B vs C bout ended 10–15 at tick 39,016. For 16/24/32 spans the weapon benchmark measured 27/37/47 μs median and 265/276/296 μs p99.

- tests/pressure.gd exercises 32 mannequin trials covering both athletes' handedness, both player grips, walking, thrusting, lunging and flèche. The tests hold an advance past the first touch and measure torso clearance, span lengths, the blade root, maximum loss of reach and continued movement. Each trial scored once before withdrawal. A retracted arm could hit again, and backward footwork released the stop. A low oblique hit also cleared the hip and retained support through Halt.
- tests/controls.gd covers modifier separation, both wheel polarities, settings migration and G during a step or bounce. tests/integration.gd sends a short G tap with W held into the game input loop, checks crossover and run-out, and measures rim spacing at a 67 mm radius.
- Native Metal previews were inspected with both hands at rest and under pressure. The 1080p render test measured 6.901 ms median, 8.229 ms p95 and 8.804 ms p99 over 360 frames in a 1920 × 918 window. This was a short run. Physical wheel direction, control comfort and fencing feel still need a player check.

For a manual retest, hold W in Precision and tap G mid-step. Then extend in Mannequin, advance with the point on the jacket, hold forward, withdraw and hit again. Confirm one activation per distinct thrust. Check Shift plus mouse separately from Ctrl plus W and test both directions of the wheel.

## Exchange reset, tempo and blade work

On 2026-12-21, the native Mac run of `./tools/check` passed 317 simulation checks and 1,336 integration assertions. The seeded bout finished 10–15 at tick 32,725. The 16/24/32-span benchmark reported medians of 28/38/58 μs and p99 of 243/300/631 μs. These measurements included concurrent packaging.

- A scored touch with a displaced hand, roll, altered aim, wrist angle and held extension started another exchange in the default guard. Input during the walk did not reapply. Middle-click and optional release centering preserved the aiming reference.
- A flèche from rest covered 1.305 m by 400 ms, previously 0.828 m. The final plant came at 625 ms, previously about 846 ms. Tests also cover initiation during a step and from a held lunge.
- Two short W or S taps spaced 23 ticks apart finished two 0.36 m steps in 106 ticks. With 56 ticks between taps they finished in 145. A single short tap took a single step. Halt discarded pending footwork.
- tests/blade_work.gd sends actual input events to a stationary partner with each hand and grip. A short horizontal sweep displaced the other point 62–72 mm and produced a higher peak force than the slower sweep. The isolated left-handed pistol test and Metal preview both read 16.2 N. During the forearm flick, a half-step, raised weapon hand, extension and sharp downward motion produced one activation over the guard. The same slower path missed. The original parry and sustained pressure tests passed.
- Inspected the Practice menu, Blade work overlay and Settings in the native renderer. The refreshed app passed strict signature verification and a standalone headless launch. The Windows archive passed integrity checks. Mouse feel, real-world force calibration and Windows execution remain unverified.

## Novice openings and arena rendering

The native 2026-12-21 run of `./tools/check` passed 323 simulation checks and 1,372 integration assertions. The seeded B vs C bout still ended 10–15 at tick 32,725. The novice test covers the time to close from the starting lines, a visible preparation, committed aim, physical scoring, recovery and cancellation of an interrupted preparation.

An additional comparison used the first contact of 24 openings, each starting in a new bout world with a right-handed pistol-grip player, 180 seconds and tied scores. For index i from 0 through 23, the bot used seed i+1, right hand for odd i and French grip when i modulo 3 was 1. The timing probe stopped on either valid tip depression, before referee lockout. With no player input the median first touch came at 6.09 s instead of 3.55 s before the change. For a second probe, 100 ticks after the gap between centres first dropped below 2.12 m, the player attempted one standard lunge with full extension aimed at (0.02, 1.25) m. This scored first in 22/24 openings against the revised U and 5/24 against the previous U. E was unchanged at 10/24. These trials measure only the scripted opening.

For visual checks compare the home pose, Blade work from both hands, a close Attack drill lunge and the two graphics settings. Watch for loss of blade contrast, gaps at the elbows and knees, cuff clipping, foot contact and visible texture shimmer when advancing. Inspect the spectator banks during a lateral step.

The final Metal Mobile run of `./tools/godot --disable-vsync --quit-after 650 --script tests/display.gd` on the M1 measured 5.436 ms median, 5.899 ms p95 and 6.112 ms p99 for 360 frames at a 1920 × 1080 render target. The physical window was 1920 × 918. This short run does not establish sustained performance on other machines.

## Fencer proportions and balance

On 2026-12-21, `./tools/check` passed 330 simulation checks and 1,372 integration assertions. The seeded B vs C match completed at 11–15 in 34,579 ticks. The moving targets can change the outcome of a bout. The 16/24/32-span benchmark measured 26/35/45 µs median. The 360-frame 1920 × 1080 Metal Mobile run on M1 with VSync disabled measured 8.415 ms median, 8.965 ms p95 and 9.558 ms p99.

The balance tests exercise mirrored hand, toe and mask trajectories, both arm segment lengths, hand and mask target placement, continuous recovery and lead toe clearance. For a visual check, watch the menu guard, then run Attack drill and Blade work. Check the relaxed fingers in guard, opening back arm on a lunge, rotation of the jacket at the waist, mask pitch, and the return to flat feet. The separate side-view test camera is only used for inspection. The shipped game retains first-person play.

## Glove and footwork, 2026-12-22

Both `tools/godot --headless --script tests/run.gd` and the simulation stage of `tools/check` passed 405 checks. Integration passed 1,376 assertions. The B vs C bout reached 10–15 at tick 53,776. Median times for 16, 24 and 32 spans were 28, 38 and 49 µs.

- Input checks cover an early, mid-step and late reversal in both directions, overlapping W/S presses, sub-tick taps, movement through a plant, two low bounds, a new direction during loading and flight, and a queued lunge on landing. At default length, taps separated by 23 ticks finished both steps in 97 ticks. A 56-tick interval finished in 124 ticks.
- Added bouncing to the sustained contact matrix. All 40 combinations of action, hand, opponent hand and grip passed. During development, the first knee dip could lift the point just enough to release the mechanical stop on the low hip test. Easing the knee motion at the plants restored support without changing the blade or its release threshold.
- Integration measures the palm, guard and bent cuff alignment at 31 rolls from −1.5 to +1.5 rad for each hand and grip. Maximum permitted displacement is 0.0001 m. This tests the attachment transforms. Visual inspection is still needed for the individual finger seams and large combined offsets. The side view was captured from simulated inputs at 20 frames/s for inspection. The game remains first-person.
- An isolated 360-frame M1 Metal Mobile run at 1920 × 1080 with VSync off measured 7.120 ms median, 17.752 ms p95 and 21.157 ms p99. A second sample measured 7.560 ms median and 21.245 ms p99. The median improved over the preceding checkpoint but the longer frames exceeded the 16.67 ms budget for 60 fps. Recheck frame pacing during longer play.
- The rebuilt Mac app passed strict ad hoc signature verification and a 20-frame standalone headless launch from outside the repository. The Windows x86-64 export passed ZIP verification. It has not been run on Windows.

## Referee replay and blade contact, 2026-12-22

- The appearance milestone passed 405 checks. The first replay pass reached 432 checks and 1,407 integration assertions. The final headless run of `tools/godot --headless --script tests/run.gd` and `tools/check` passed 447 checks and 1,407 integration assertions. B vs C finished 10–15 at tick 53,776. Median costs for 16, 24 and 32 spans were 28, 38 and 49 µs.
- Physical double-touch tests check separate switch times, blade positions, body regions, circular buffer rollover, slow motion, final hold and no point at 14–14. A novice opponent scores through the normal input loop in integration. Tests cover pause, Enter, automatic return, disabling from pause, persistence, frozen command history and a clean next exchange.
- Inspected the 16 scoring frames from a seeded Metal bout, including a glove hit, mask hits and double touches. Verified a pointer click on Skip replay for both single and double touches and a double at 14–14. An arm can obscure the body in projection. The trace and labels use the recorded physical contact. A moving athlete can shift slightly between the first and second hits of a double.
- Audio tests check sample levels, decay, a real quick beat and a slow sweep in Blade work, tangential motion during a strike, held pressure, scraping and guard position. The quick sweep registered 16.4 N on the first impact, compared with 4.7 N on the slow sweep. A held bind and a held guard produced no repeated attack. The final audio was checked silently using waveforms and contact events. Listening against the linked footage remains open because its audio was unavailable.
- The local Mac app passed strict signature verification and a standalone headless launch with dummy audio. Both exports include the replay and contact sound code. The Windows ZIP passed integrity checks. Windows gameplay remains untested.

## Lunge, flèche and replay paths, 2026-12-22

- `tools/godot --headless --script tests/run.gd` and the complete `tools/check` run passed 491 checks and 1,407 integration assertions. The seeded B vs C bout finished 8–15 at tick 55,292. It previously finished 10–15. Movement and scoring geometry now follow the changed attack poses. Median costs for 16, 24 and 32 spans were 26, 35 and 45 µs.
- Exercised both hands, bent and extended arms, depth changes during takeoff, fixed leg lengths, the rear foot plant, flèche crossover from rest and during an advance, and a return to guard. In two scoring fixtures the recorded joints and tip matched the actual switch closure. A first pass released and closed the switch again when a stopped flèche straightened too quickly. Slower trunk recovery restored single activation across the pressure matrix.
- Inspected rendered Metal side views and a sample of 16 real scoring exchanges. Checked both colored paths, impact rings, target names in the score strip and mouse skip. Captured a deep lunge and a flèche through the replay camera. Checked the first-person view with a right-hand pistol grip and a left-hand French grip. Corrected the deep-lunge view so the scoreboard cleared the mask in the test at default FOV.
- A muted 48 kHz mixer capture registered a steel impact in live and replay positions. No listening comparison was performed. The signed Mac game launched in a Metal window. A timed forced exit with the dummy sound driver reported two remaining WAV playback objects. Loading the exported pack with the normal mixer muted and using the menu Quit button exited cleanly. The Windows archive passed integrity verification. Windows play and human evaluation are pending.

## Blade stiffness and manual parries, 2026-12-22

- Ran `tools/godot --headless --script tests/run.gd` and `tools/check`. Both passed all 518 simulation checks. Integration passed 1,408 assertions. B vs C finished 8–15 at tick 53,717. Median times for 16, 24 and 32 spans were 28, 38 and 49 µs.
- Both grips and both directions measured 0.90 m from guard to button. The simulated m.15 static fixture measured 50.01 mm. The assumed BF D target and damping coefficients require bench measurements. The static test alone cannot establish dynamic response, lateral rigidity or the stiffness of a bow supported by a jacket.
- With the original thrust, the open and late cases both scored on tick 68. The timely case made blade contact on tick 57 and moved the opposing point 0.268 m sideways relative to the control on tick 68. It stayed out through withdrawal. Sweeping the start tick from 0 to 68 by twos kept 25 of 35 attacks out, up from 23 in the previous build. This compares one geometry and one chosen motion. The pistol and French flicks still reached the forearm with the original inputs.
- In Attack drill, three successive lunges hit an idle player. With a raised point and a 0.10 s linked sweep, starts at ticks 290, 300, 310 and 320 prevented the incoming hit with either hand and either grip. Starts at 280 and 330 let it through. This exercise can include guard contact after the first blade contact. The separate straight-thrust fixture checks interception by the blade alone.
- Inspected the Settings option and first-person drill in Metal. Repeated the input sequence against the exported Mac pack. A right-handed hand-only sweep conceded the touch. A linked right-handed pistol sweep caught the blade 0.263 m from the guard and a linked left-handed French sweep caught it 0.210 m from the guard. Neither conceded the touch. The verification harness advances several physics ticks between renders, so its on-screen FPS does not measure playing performance. Normal menu quit, strict Mac signature verification and Windows ZIP integrity passed. Human timing and Windows play remain untested.

## Controlled linked sweeps, 2026-12-22

- Ran `tools/godot --headless --script tests/run.gd` and `tools/check`. Passed 529 simulation checks and 1,409 integration assertions. The B vs C bout finished 8–15 at tick 53,717. Median costs for 16, 24 and 32 spans were 27, 37 and 47 µs.
- Replayed six evenly spaced mouse events totaling 215 pixels over 0.10 s at sensitivity 1.0, starting with the point raised and no opposing blade. The prior instantaneous aim change produced a peak tip speed of 8.49 m/s and about 0.22 m of overshoot in the right-handed pistol fixture. At the 1.50 m/s hand setting, tip speed peaked at 4.43 m/s and overshoot was 0.045 m with the same 0.519 m settled lateral travel. Across both hands and grips peak speed stayed below 4.43 m/s and overshoot below 0.058 m.
- The repeatable attack still scored against no input. Starts on ticks 290, 300 and 310 prevented the hit with either hand and grip. Tick 320, successful with the previous fast sweep, now came too late. Checks cover reversals, input batching, centering, pause, reset and speed persistence. These controlled examples do not measure a player's success rate.
- Ran the exported Mac pack in a muted Metal window with scripted mouse events. The speed slider appeared only for Hand + point. The left-handed pistol and right-handed French trials at 1.50 m/s made first contact at 0.257 and 0.215 m from the guard. A left-handed 1.20 m/s trial started on tick 288 and caught the blade at 0.250 m. All three kept the touch out and centered on middle-click. Strict Mac signature verification, menu quit and Windows ZIP integrity passed. Windows execution and hands-on mouse testing remain open.

## Linked default and mask lights, 2026-12-23

- Ran `tools/godot --headless --script tests/run.gd` and `tools/check`. Both passed 539 checks. Integration passed 1,427 assertions. The seeded B vs C bout finished 8–15 at tick 53,717. Median costs at 16, 24 and 32 spans were 27, 37 and 47 µs.
- Checked the linked default, profiles without a movement setting, saved Hand only and custom speeds. The quick forearm flick worked with both grips and both hands in both movement modes. The slow linked motion did not close the tip switch.
- Tested the masks and scoring posts for lockout, annulment, 14–14 doubles, practice expiry, restart, skipping, disabling and completing replay, return to fencing and home. A physical double in the exported Mac pack lit neither mask in the lead-in, only green on the first recorded contact, and both on the second. Reviewed front and temple panels close up, both replay quality levels and the first-person reflection at 71° field of view. Very small or oblique panels blend into a patch of light.
- Strict Mac signature verification and normal menu quit passed. The Windows ZIP passed integrity verification. No Windows runtime or physical hardware comparison was available.

## En garde, arm speed and noise removal, 2026-12-23

- Ran `tools/godot --headless --script tests/run.gd` and `tools/check`. Both passed 576 checks. Integration passed 1,428 assertions. The seeded bout finished 10–15 at tick 64,344. Median costs for 16, 24 and 32 spans were 26, 37 and 45 µs.
- Compared the side view at Allez in Metal with the supplied photograph. The model’s projected elbow-to-palm angle changed from 21.3° to 14.7° and the bell-to-tip angle from 0.3° to 22.0°. The glove moved 0.0585 m farther forward and 0.0285 m lower. The elbow moved 0.0426 m forward. Checked both sides, grips and hands, including a new weapon and the guard after a scored touch. A single photo cannot establish exact 3D joint positions.
- At 240 Hz with no fatigue or obstruction, full button strokes in either direction took 80 ticks (333 ms), previously 86 ticks (358 ms). From the new guard to full reach took 57 ticks (238 ms), previously 70 ticks (292 ms) from the shorter guard. A single wheel increment reached within 0.005 of its requested extension in 33 ticks (138 ms), previously 35 ticks (146 ms). An immediate reversal at either hard stop went from 30 stationary ticks in the first speed trial to zero.
- The close-range parry fixture sets both arms short and places the defending bell above the thrust. Withdrawal on tick 90 left the point clear after timely sweeps. With withdrawal on tick 85 a sweep on tick 32 made blade contact on tick 48 and still conceded a graze on tick 93. In the exported Attack drill a horizontal Shift sweep from the new guard caught the blade 0.236 m from a right-handed pistol guard and 0.186 m from a left-handed French guard. Both kept the point out. Control trials without the sweep still conceded a touch.
- Ran the exported Mac pack in muted, non-focusing Metal windows. Inspected en garde from the side and first person, extension, withdrawal, a Precision hit and both parries. Logged no one-shot cues in 6.25 s of idle and free arm movement. Precision produced one tip and box pair. The attack trials produced movement, steel, slide and guard events. These checks verify audio triggers. No recording of the reported sound was available for a listening comparison.
- Normal menu exit, strict Mac signature verification and Windows ZIP integrity passed. Windows execution and hands-on evaluation of mouse feel remain untested.

## Shift drags and blade retention, 2026-12-25

- Ran `tools/godot --headless --script tests/run.gd` and `tools/check`. Both passed 607 checks. Integration passed 1,428 assertions. The seeded bout finished 10–15 at tick 64,344. The benchmark completed at 16, 24 and 32 spans.
- Tested both release orders, no arm activation or early start, fresh ordinary clicks, overlapping drags, the opposite saved preference, centering, remapping and pause. The Attack drill regression sends actual Shift and mouse events for each grip and hand.
- Inspected Controls, Settings and the Attack drill in a muted Metal window using the exported Mac pack. Both scripted drags moved the hand 0.301 m. The left drag moved the aim reference 0.602 m and the right drag left it fixed. Releasing Shift on tick 324 and the mouse on tick 400 left extension at 40% throughout. The next ordinary presses requested 100% and 0% respectively. The Mac signature and Windows ZIP passed verification. Physical mouse feel and Windows execution remain untested.
- In that right-handed pistol drill, the linked sweep first met the attacking blade 0.236 m from the guard and prevented the touch. Hand-only motion met it 0.246 m from the guard. The solver recorded blade force for one tick and the attack scored 16 ticks (67 ms) later.
- For a separate comparison, repeated the same straight lunge with right-handed pistol and left-handed French defenders. Each used five inward horizontal left-button drags (100 to 220 screen units in steps of 30) at eight start ticks (275 to 345 in steps of 10). Each drag comprised six equal reports over 0.10 s. Sweep speed was 1.50 m/s throughout. Each row below covers the same 80 trials. Parameter changes were confined to the test process.

| Trial | Blade contact before or at touch | Contact followed by no touch | Touch more than 25 ms after last blade force | Touch within 25 ms of last blade force |
| --- | ---: | ---: | ---: | ---: |
| Current settings | 34 | 13 | 12 | 9 |
| Friction coefficient 0.44 instead of 0.22 | 34 | 13 | 12 | 9 |
| Mouse sensitivity 1.50 instead of 1.00 | 42 | 27 | 7 | 8 |

The remaining trials conceded a touch without blade force. The time buckets show how recently the blades exerted force. They cannot establish that every gap was a physical separation. Results apply only to the scripted drill.
