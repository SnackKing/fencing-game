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

## Pressure, separation and practice feedback, 2026-12-25

- Ran `tools/godot --headless --script tests/run.gd` and `tools/check`. Both passed 631 checks. Integration passed 1,429 assertions. The seeded bout finished 5–15 at tick 57,901. The 24-span benchmark measured 37 µs median and 195 µs p99 for its paired weapon workload.
- At 16, 24 and 32 spans, steady pressure lasted all 120 ticks of the final 0.50 s hold. The opposing point then went underneath and returned on the other side while the pressing command stayed fixed. The fixture also checks span lengths and blade ordering. Beat, flick, late contact, withdrawal and physical scoring checks passed.
- In the close thrust fixture, a sweep on tick 32 with withdrawal on tick 85 now deflects the point through withdrawal. Keep that case as a successful hold. A sweep on tick 26 with earlier withdrawal on tick 72 still conceded a graze on tick 80 after blade contact on tick 42.
- Repeated the two sets of 40 attacks described above with the new grip response. At sweep sensitivity 1.00, 34 attacks met the blade and 15 were stopped. At 1.50, 42 met the blade and 31 were stopped (15 right-handed pistol, 16 left-handed French). Of the 11 remaining contacts followed by a touch, five ended more than 25 ms before scoring and six had force within 25 ms of scoring. The initial input and physics stopped 13 of 80. The same 1.50 sensitivity with the old physics stopped 27. These comparisons cover one repeatable attack and a grid of mouse inputs.
- In the exported Mac pack, inspected Settings, a hold, a graze and a change of line in a muted, non-focusing Metal window. A 215-unit linked drag at tick 300 accumulated 846 ms of pressure from 0.236 m to 0.063 m along the blade. Hand-only movement produced a single 4 ms contact at 0.246 m before a touch. In the seeded free-sparring case the pressure reading reached 746 ms. The opponent dipped below the player's blade, crossed and lifted on the other side. The display retained the release position at 0.53 m from the player's guard.
- Verified the Mac app signature and Windows archive integrity. Graphical checks used scripted inputs. Physical mouse feel, human fencing calibration and execution on Windows remain untested.

## Left-handed quarte, 2026-12-25

- Ran `tools/godot --headless --script tests/run.gd` and `tools/check`. Both passed 659 checks. Integration passed 1,429 assertions. The seeded bout finished 6–15 at tick 60,261. The 24-span paired workload measured 29 µs median and 294 µs p99.
- The mirrored cases in `tests/parry.gd` compare incoming point paths within 0.0001 m and check clearance at the bell for both weapon hands. Tests cover both grip types, roll, a low starting point, late contact, and the practice timer. Existing pressure, disengagement and graze checks passed.
- Compared the previous and updated Mac game packs in 192 identical left-against-left Attack drill trials per build. Used both player grips, 40% extension, initial aim heights of 1.32, 1.50 and 1.65 m, and rightward Shift + left drags of 100, 120, 160 or 215 screen units. Each drag used six equal mouse events over 0.10 s starting at ticks 275 through 345 in steps of 10. The default sweep settings were unchanged.
- Both builds registered pressure in 106 trials. Of those, 39 avoided a touch before the change and 51 after. At the lowest starting height the count rose from 2 to 10 of 32. Peak measured overlap with the spherical guard approximation fell from 58.21 mm to under 0.01 mm in this sample. This grid measures one repeatable attack and does not predict win rates.
- Ran the exported Mac pack in a muted 1280 × 720 Metal window. A rightward 215-unit sweep at tick 295 held pressure for 867 ms as contact slid from 0.713 m to 0.080 m from the guard. A French grip sweep at tick 305 held for 463 ms. Both stopped the attack. A late sweep conceded a touch 4 ms after separation and a hand-only drag conceded one 71 ms after separation.
- Verified the installed Mac signature and Windows archive integrity. Window inputs were scripted. Physical mouse feel and Windows execution remain untested.

## Sustained opposition, 2026-12-26

- Ran `tools/godot --headless --script tests/run.gd` and `tools/check`. Both passed 672 checks. Integration passed 1,429 assertions. The seeded bout finished 11–15 at tick 92,199. The final 24-span paired benchmark measured 28 µs median and 178 µs p99.
- In the new forte fixture the attacker extended from 25% to 82% while the defender held one command. Over the last 0.50 s, all 120 ticks carried pressure within 0.11 m of the defender's guard and beyond 0.52 m of the attacker's guard. Relative to identical commands in free space, the attacking point moved about 0.100 m sideways on average. The defender's average point displacement fell from 0.021 m to 0.017 m at 24 spans.
- Tested the same hold with two exits at 16, 24 and 32 spans. Dipping underneath removed pressure on the first tick of the change and allowed the point to cross and rise on the opposite side. Withdrawing while maintaining aim slid along the blade before releasing. At 24 spans the last loaded tick was 573 after withdrawal began on tick 480. The final point returned within 0.005 m of the free motion. The 24-span cases and mirrored shorter sweeps are regression tests.
- Repeated the preceding 192-trial grid on the exported game. Both packs had 106 trials with blade pressure. Successful defenses rose from 51 to 57. The counts by initial aim height were 10, 25 and 22, previously 10, 21 and 20. Peak measured overlap with the spherical guard approximation was 0.012 mm. These results cover one scripted straight attack.
- In a muted, non-focusing 1280 × 720 Metal window, a 120-unit rightward linked sweep at tick 295 accumulated 300 ms of pressure with the pistol grip and 325 ms with the French grip. Both stopped the attack. The pistol grip first met the blade 0.233 m from the guard. A 100-unit sweep made the same first contact but conceded a touch after 25 ms of accumulated pressure. A 160-unit sweep stopped the lunge with 817 ms of pressure. Also watched the free-sparring opponent lower the point, clear the blade and lift on the other side while the player's command stayed fixed.
- Verified the installed Mac signature and Windows archive integrity. The graphical runs used scripted input. Physical mouse feel, human fencing calibration and Windows execution remain untested.

## Local blade flex and nine parries, 2026-12-26

- Ran `tools/godot --headless --script tests/run.gd` and `tools/check`. Each passed 1,282 checks. Integration passed 1,429 assertions. The seeded bout ended 11–15 at tick 62,944. The 24-span paired benchmark measured 31 µs median and 199 µs p99.
- The vertical fixture gave 50.01 mm for the 0.90 m BF D estimate. In `tests/weapon.gd`, applied transverse loads of 1.0 and 0.5 N together on the two blade axes at 25%, 50%, 75% and 100% of length. At 16, 24 and 32 spans, all sampled displacements were within 1% of the tapered cantilever calculation. Checked arc length and free recovery after unloading. These compare the implementation with its mathematical model. No production blade was measured.
- With a movable wrist under a steady 1 N lateral load, mean tip flex relative to the unloaded blade was 1.16, 5.27 and 13.68 mm at the three interior load stations. The previous values were 6.02, 13.76 and 25.61 mm. Existing pressure, disengagement, withdrawal, beat, flick and blade crossing checks passed.
- The close-range sweep on tick 26 now holds through withdrawal on tick 72. Kept that input and checked that the earlier sweep on tick 24 still permits a graze after withdrawal. A sweep on tick 52 now meets the bell after a touch. Also checked that a sweep on tick 100 contacts steel alone after the touch. Both preserve the original scoring tick.
- Repeated the 192 left-on-left quarte trials described above with the final Mac pack. There were 106 blade contacts. Of those, 57 held through the attack, equal to the previous total. By initial height the counts were 12, 23 and 22 compared with 10, 25 and 22 previously. Individual outcomes changed. The largest measured overlap with the spherical bell approximation was 0.0634 mm. The French grip trial at tick 285 with 120 units of travel at 1.50 m is now a mirrored regression test for simultaneous bell and torso contact.

### Parry validation

`tests/parry_lines.gd` runs prime, seconde, tierce, quarte, quinte, sixte, septime, octave and neuvième using the supplied chart. The defender prepares a position at 40% extension using Q or E, Shift + right drag and mouse aim, then executes a Shift + left drag. The opponent advances and lunges on a preset line. The test sets distance and attack height for each line, with 0.05 m more distance for an attacking French grip. The test creates the two athletes independently so it can cover mixed hands. The regular Attack drill keeps its same-handed partner and single straight attack.

| Defender / attacker | Pistol / pistol | Pistol / French | French / pistol | French / French |
| --- | --- | --- | --- | --- |
| Right / right | 9/9 | 9/9 | 9/9 | 9/9 |
| Right / left | 9/9 | 9/9 | 9/9 | 9/9 |
| Left / right | 9/9 | 9/9 | 9/9 | 9/9 |
| Left / left | 9/9 | 9/9 | 9/9 | 9/9 |

Each control scores without touching the defending weapon. Repeating the attack with the final drag must produce pressure on at least three ticks before the control touch, with the first contact on the near half of the blade before any bell contact. At the control touch tick, check the solved guard, wrist rotation, blade direction and at least 0.10 m of incoming point displacement in the required direction. Neuvième uses upward displacement. Neither athlete may score throughout the 570-tick defended exchange.

Across the 144 successful pairs, initial contact was 0.128–0.381 m from the defender's guard and displacement was 0.156–0.496 m. In left-on-left quarte, the incoming point moved 0.234–0.250 m across the four grip pairings.

Ran the exported Mac pack in a muted 1280 × 720 Metal window without focus or mouse capture. Repeated the 36 pistol/pistol cases, viewed the exchanges from the side and captured the defender from the front at the control touch tick. The front views hide the attacker and mark the defender’s tip for comparison with the chart. Verified the installed Mac signature and Windows archive integrity. Inputs were scripted through the normal controls. These are examples of achievable parries against prepared attacks. Physical mouse feel, performance against arbitrary attacks and Windows execution remain untested.

## Attack partner, Shift clicks and en garde, 2026-12-26

- Ran `tools/godot --headless --script tests/run.gd` and `tools/check`. Both passed 1,318 checks. Integration passed 1,437 assertions. The seeded bout finished 14–15 at tick 64,803. The 24-span paired workload measured 35 µs median and 319 µs p99 during validation.
- For each player hand and grip, exercised both partner hands through the normal Attack drill. Checked the first 150 ticks for mirrored stance, elbow, hand, off hand and mask to 0.0001 m, blade direction within 0.001 rad, and no initial weapon contact. Different grip inertias retain slightly different responses to tremor. The unopposed attack scored in all eight cases. Quarte deflected the opposite-handed attack using the normal Shift drag.
- The opening guard changed the timing of simultaneous contact at the bell and torso. Allowing up to 12 projection passes while a point is supported reduced measured bell overlap below 0.1 mm in the mirrored French grip regression. Impact impulses are still applied once. The nine-parry test keeps its original separate short-arm preparation at 18% extension during the additional approach step. All 144 paired trials passed.
- Tested click jitter, taps between ticks, a continuous hold, release immediately after the hold threshold, slow drags, both release orders, pause, and a profile with H already bound. Integration exercised the shortcut and pause button, retained practice totals, T reset, score lights, and isolation from Blade work.
- In a muted, non-focusing 1280 × 720 Metal window with the exported Mac pack, switched from a left to a right-handed partner and back. A 72-pixel linked drag followed by Shift-first release left extension at 40%. T retained the right-handed partner. A short click reached 48% after 33 ticks and a hold reached 100%. The pause button returned to a left-handed partner whose unopposed lunge scored. Checked the guard and lunge from multiple angles and ran all 36 pistol-grip parries in the exported pack. The inspection harness suppressed mouse capture and sent scripted inputs. Physical mouse feel and Windows execution remain untested.
- Verified the installed Mac signature and Windows ZIP integrity. Visual captures and the parry log are in the local build folder. The uniform uses fitted garment surfaces, so seams and some overlap can remain at extreme joint angles.

## 2026-12-26 · Guided tutorials

- The initial regression run passed all 1,318 existing checks. After adding the lesson tests, the full suite reported 1,461 checks and 1,456 integration assertions, all passing. The seeded bout finished 14–15 at tick 64,803. The 24-span benchmark reported 32 µs median and 249 µs p99 on this run.
- The tutorial suite drives the human controller with key, mouse and wheel events. It exercises all 14 basic and 19 advanced drills. It covers both hands and both grips for the feint, blade work, each of the nine parries, sustained pressure and the riposte. The partner matches the player's hand. The separate prepared parry matrix passed 144 of 144 trials across all four handedness pairs and all four grip pairs.
- Negative trials include waiting without input, slow beat and flick motions, a wrong-way parry, an ordinary held extension in the wheel lesson and a held advance in the double-tap drill. Integration checks cover the home menu, remapped arrows, pause, previous, skip, retry, summary, early and valid continue, retained marks, fresh courses and restoration of normal practice settings.
- During tuning, a French-grip touch could land before the reach threshold. Moved the board 0.05 m farther away for that grip. Probed all nine right-handed guided parries using a matching partner, both player grips and sweep speeds of 0.75, 1.2 and 1.75 m/s. All passed after adjusting the cue timing. Flick timing and distance remain sensitive to placement. The player can lift the point to repeat the snap without retaking the step.
- Inspected the menus, target, paused catch, quarte result, snap guide, actual curved tip on the forearm, pause, drill list and review at 1280 × 720 in a muted Metal game window using the exported Mac pack. The harness left mouse capture off and supplied scripted events. Verified the Mac signature and Windows ZIP integrity. Physical mouse feel, assessment by fencers and Windows execution still need manual testing.

For a manual pass, try **Tutorial → Basic** with a non-default binding. Skip a lesson, go back, pass it and check the review. In **Advanced**, change the player hand between courses. Try taking quarte in the wrong direction, blocking only on the guard and letting the point slip back after contact. Check that a successful parry turns the point clear. Try a slow press versus a beat, then a straight touch versus a flick. Repeat in full-speed practice to compare timing.
