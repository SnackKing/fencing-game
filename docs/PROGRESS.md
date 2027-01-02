# Progress

Environment and specification captured before implementation. See REQUIREMENTS.md for the complete acceptance contract. Each entry below records a checkpoint, not certification.
M0. Booted the main scene for five frames with Godot 4.8 and passed 2/2 foundation checks at 240 Hz. Sandboxed launches could not create the macOS user folder, so verification used normal Godot data access.
M1. Lab scene booted for 20 frames. 8/8 checks passed. Initial estimated root rigidity 8 N m² gave 99.40 mm fixture deflection. At 14 N m² the integrated static result is 56.80 mm. Dynamic modes and real control feel still require validation.
M2. 13/13 checks. Swept span test at 24 m/s, tangential component, inertia and inverse effective mass ordering, finite paired run. One dominant contact per tick, approximate guard volume. Sustained contact, multi-contact stability and flick fidelity remain open.
M3. 18/18 checks. Planted-step model, two-link IK, mirrored stance, manual lunge recovery and effort model integrated. Weight transfer and torso balance are kinematic approximations. Deep lunges and crossing steps need visual inspection.
M4. All five drill modes stepped headlessly and both the disc and mannequin registered physical contacts. 25/25 checks. The disc now rearms after 8 cm withdrawal to avoid repeated counts from spring rebound. Mannequin counts individual activations. The partner policy and presentation are tracked below.
M5. 43/43 checks covering lockout, cards, periods, passivity, overtime and restart walking. Registry supports external rulings. Boundary and passing use sampled geometry and do not yet adjudicate every immediate continuation. No automated intent or equipment rulings.
M6. Seeded B vs C finished 13–15 in 44,644 ticks using shared commands. AI samples delayed visible pose history. Difficulty, style and adaptation remain heuristics awaiting fencer review.
M7. Native Metal Mobile frames inspected for home, settings, mannequin and bout. Adjusted camera pitch, light levels and glove detail. Blender authored kit, procedural arena, local speech and synthesis, menus and HUD integrated. Integration suite exercised menu state, practice mouse input, scoring through results, rematch, preferences and snapshots. French voices enumerated, pronunciation and physical controls have not been human-tested.

M8. Expanded to 58 unit/scenario checks and 1,329 integration assertions, all passing. Final headless B/C run reached 13–15 in 44,170 ticks after boundary handling changed. Native 1080p offscreen render benchmark p99 9.024 ms over 360 frames. Confirmed strict ad hoc macOS signature and headless standalone boot from outside repository. Windows executable identified as PE32+ GUI x86-64 and untested on Windows.

## Resume here

This is a playable engineering build. Competitive realism and all V1 criteria have not been established. First work through the manual matrix in TESTING.md with an experienced fencer. Instrument blade pressure, sustained binds, vibration and point stability. Revisit multi-contact response, passing continuations, near-line restarts, fatigue and IK limits. Improve torso and hand mesh deformation, mask interior, audience detail, shading and audio. The current scene uses procedural lights, instanced spectators and original garment parts without a baked probe or dedicated LOD pipeline. The score lights and subtitles are functional. System speech depends on installed language support. Complete replay restoration and cross-platform checks before treating recordings as reproducible. See RULES.md for unsupported triggers.

## Blade contact follow-up

Reproduced a missed parry on the original build. The prior-frame array aliased the live curve, and the closest-point helper missed interior intersections at the simulated segment scale. Preserved independent history, added scale-aware swept span tests and applied constraint corrections to wrist and bending state. The new tests cover moving contacts, sustained opposition, fixed arc length, unopposed thrust, successful deflection and late defense. Native suite passed 77 checks and 1,329 integration assertions. Updated the local signed Mac build and verified independent headless boot. Rebuilt and integrity-checked the Windows archive without running it on Windows. Human playtesting and real-world calibration of contact strength remain open.

## Flèche, point pressure and equipment

A flèche tap now survives a step, bounce or recovery. Shift moves the hand and Ctrl accelerates by default. Wheel reversal is configurable, including for existing macOS settings. Replaced the conical guard with a round shell and modeled a padded red, white and gray glove. The pressure model keeps the point on the contact surface and bends the blade at fixed arc length. Forward travel stops at the estimated 0.18 m shortening limit. Retraction and retreat unload the blade.

Native validation passed 282 simulation checks and 1,332 integration assertions, including 32 pressure trials and a mid-step G tap. The seeded match completed 10–15. Inspected native views for both hands and measured 8.804 ms p99 in the short 1080p test. The refreshed Mac app passed signature verification and an independent startup check. The Windows archive passed its integrity check. Windows execution, physical control feel and instrumented validation of the bend limit remain open.

## 2026-12-21 · Exchange reset, tempo and blade work

Middle-click centers the hand and Settings optionally centers it on modifier release. The input controllers start each exchange with fresh commands. The flèche carries speed through both footfalls and can start from the leading foot plant. W/S double taps preserve the timing of the second press. A bounded wrist response now drives fast swings. The switch uses the final blade segment and available axial travel. Practice → Blade work presents a repeatable opponent with peak speed and impact measurements.

The native suite passed 317 simulation checks and 1,336 integration assertions. Both grips and both hands produced physical beats and forearm flicks in controlled trials. The seeded bout finished 10–15. The updated signed Mac build started independently. Windows was cross-exported and archive-tested only. Next, playtest different mouse sensitivities, double-step timing, blade response and the new drill with a fencer. See TESTING.md for measurements and limitations.

## 2026-12-21 · Novice pacing and visual detail

Novice now takes measured steps, prepares visibly and leaves openings after an attack. It uses the same physical commands as the other five ratings. In 24 seeded openings against an idle player, median time to first contact that closed a tip switch increased from 3.55 to 6.09 seconds. Human difficulty calibration is still needed.

Continuous sleeves and breeches deform with the existing joints. The kit has fabric, stitching, mask wire, fitted shoes and glove details. The arena adds a static generated audience, boards, lighting and floor materials. The visual model retains a few visible intersections at the shoulders and hips in extreme poses. Clothes follow the rig without a separate cloth simulation.

Native validation passed 323 simulation checks and 1,372 integration assertions. The B vs C bout still finished 10–15 at tick 32,725. On the M1, 360 frames at a 1920 × 1080 render target with VSync off took 5.44 ms median and 6.11 ms at p99. Reviewed home, bout, Blade work and lunge views in Metal. The local Mac build passed strict ad hoc signature verification and a standalone headless start. The Windows ZIP passed its integrity check. Windows play remains untested.

## 2026-12-21 · Fencer proportions and balance

Replaced the spherical mask backing and rigid jacket with a layered mask, padded bib, sculpted garment and two appearance variants. Articulated fingers open as the free arm extends, then relax in guard. Breathing, shoulder rotation, head inclination and foot roll respond to the moving stance. The menu fencer also moves in guard. The mask, free hand and feet have corresponding moving targets.

The native suite passed 330 simulation checks and 1,372 integration assertions. The seeded B vs C bout ended 11–15 at tick 34,579. Reviewed first-person and side views through guard, lunge and recovery. The 1080p Metal benchmark ran at 8.415 ms median and 9.558 ms p99. The ad hoc signed Mac build launched independently. The Windows ZIP passed an integrity check. Windows play and human assessment remain open. The garment sections can still overlap in deep poses, and the fingers use a shared contact volume.

## 2026-12-22 · White uniforms, glove and footwork

Replaced the segmented glove with a shaped hand and gauntlet, curved fingers, leather reinforcement and a wrist that turns with the forearm. Removed the colored panels, wristbands and shoe stripes. Replaced the crowd image with defocused, faceless spectators and dim aisle lights.

A W/S reversal can check the step on the support leg. Consecutive steps carry speed through the plant. A low bounce travels half a step, accepts a new direction for landing and can lead into an attack. A default step takes 63 ticks and a standard bounce takes 46 ticks at 240 Hz. These are playtest values. Both athletes use the same model.

The final headless run passed 405 checks and 1,376 integration assertions. The seeded match finished 10–15 at tick 53,776. Inspected both grips, both hands and a side-view sequence through check, rebound, double advance, lunge and retreat. The Mac app passed strict signature verification and launched independently. The Windows archive passed integrity checks. Windows gameplay and feedback from an experienced player remain open. The glove uses a fixed finger pose and a shared hand target. The crowd stays still. Tail frame times varied more than on the prior build. See TESTING.md.

## 2026-12-22 · Referee replay and blade sounds

Removed the exposed hairstyle and adjusted the white jacket silhouette. Bouts now show a short side-view replay after a valid touch. The opponent’s point is highlighted, the final approach slows down and the scored area is labeled for each accepted hit. The player can click Skip replay, press Enter, or disable instant replay in Settings. Practice stays live.

Replaced the repeating contact tone with distinct light taps, stronger strikes, sliding steel and hollow guard contacts. Slow motion reuses the recorded strike events. The new sounds are original estimates. The YouTube reference audio was unavailable for listening comparison.

Passed 447 headless checks and 1,407 integration assertions. Inspected 16 scoring frames. The seeded bout finished 10–15 at tick 53,776. The rebuilt Mac app passed signature verification and a silent headless launch. The Windows archive passed its integrity test. Windows play, listening evaluation and occasional visual occlusion of a scoring point remain open. See TESTING.md.

## 2026-12-22 · Attack posture and replay paths

Changed the lunge to lower the hips progressively over the planted rear leg and settle with the lead knee near the ankle. The flèche now drives the torso and counterarm forward and back respectively, lifts the trailing heel, rolls off the leading foot and crosses into the runout. Extension remains independent. A posture-based camera adjustment keeps the opponent visible in deep lunges. Both tips have colored markers and fading traces. The scored region appears beneath the decision in the score strip.

Passed 491 simulation checks and 1,407 integration assertions. The B vs C fixture finished 8–15 at tick 55,292. Inspected the movements from the side, in 16 replay decisions and in first person. The signed Mac build launched and the Windows ZIP passed verification. See TESTING.md for the forced-exit audio warning, normal menu exit and remaining limitations.

## 2026-12-22 · BF D estimate and parry practice

Confirmed the shared 0.90 m blade includes the button with either grip. Increased estimated forte rigidity to 15.9 N m². Static vertical flex under the FIE test load fell from 56.80 to 50.01 mm. Separate lateral and vertical damping preserves the tested parries and flicks. A measured BF D sample is still needed to calibrate these values.

Added optional Hand + point movement and a repeatable Attack drill with contact and touch feedback. Passed 518 simulation checks and 1,408 integration assertions. The seeded B vs C bout finished 8–15 at tick 53,717. Verified both hands and grips in the exported Mac game data in a Metal window. The rebuilt Mac app passed strict signature verification. The Windows archive passed its integrity check. See TESTING.md for timing results and limitations.

## 2026-12-22 · Sweep control

Hand + point now moves both references together at a selectable speed. In the same 0.10 s drag, peak tip speed fell from 8.49 to 4.43 m/s and overshoot from about 0.22 to 0.045 m in the right-handed pistol test. The sweep still reached the original position. Slower sweeps need an earlier start.

Passed 529 simulation checks and 1,409 integration assertions. The seeded bout finished 8–15 at tick 53,717. In a Metal window, checked the speed slider, contact and return in the rebuilt Mac pack. The Mac signature and Windows archive passed verification. Hardware mouse feel and Windows play remain open.

## 2026-12-23 · Default linked sweep and mask lights

Hand + point is now the default at 1.50 m/s. Existing hand movement and sweep speed choices survive. The player’s red and opponent’s green scoring panels illuminate across the brow and at both temples. In first person the player’s light reflects off the inner rim. The two replay masks follow each recorded touch separately.

Passed 539 simulation checks and 1,427 integration assertions. The seeded bout finished 8–15 at tick 53,717. Inspected the Mac pack in Metal through a double touch, replay at both quality levels, the live decision and return home. Mac signature and Windows archive verification passed. Windows play and physical mask light measurements remain untested.

## 2026-12-23 · En garde, extension and sound

Removed the periodic breathing and arm movement noise. Raised the starting point and moved the glove slightly forward and down to match the side-view reference. The elbow stays bent beneath the hand. Button and wheel movements are faster, and a reversal at full reach starts immediately. Updated practice guidance for the new guard.

Passed 576 simulation checks and 1,428 integration assertions. The seeded bout finished 10–15 at tick 64,344. Verified the exported Mac game in Metal with scripted mouse input, measured the pose and stroke times, and logged sound triggers with output muted. The Mac signature and Windows archive passed verification. See TESTING.md for the measurements and the remaining listening, mouse feel and Windows limitations.

## 2026-12-25 · Shift drags

Hold Shift and right-drag to move the hand independently, or left-drag to sweep the hand and point together. Each button keeps its role until released. Ordinary clicks still control extension and retraction. Shift with no button uses the saved setting. The controls page and Attack drill show the current bindings.

Passed 607 checks and 1,428 integration assertions. Inspected the exported Mac pack in Metal with scripted drags, Shift-first releases and fresh clicks. Verified the Mac signature and Windows archive. See TESTING.md for the separate parry measurements. Blade physics and default sensitivity are unchanged.

## 2026-12-25 · Parry control and pressure

Added independent sweep sensitivity, damped recoil for steel contact and a guard-to-tip practice display with first and last contact locations and elapsed pressure time. Opponents above novice can attempt to go around a held blade after their usual perception delay. Players can still beat, slide, withdraw and disengage manually.

Passed 631 checks and 1,429 integration assertions. The new defaults stopped 31 of the same 80 scripted attacks, up from 13. Verified the practice display and a free-sparring disengagement in a muted Metal window using the exported Mac game pack. Rebuilt both local distributions. See TESTING.md for the parameters and limitations.

## 2026-12-25 · Left-handed quarte

Corrected mirrored forearm roll and lateral tremor. Both grips now give under blade pressure and recover gradually. Reworked contact at the bell so a blade sliding down the forte stays outside the guard. The Attack drill distinguishes a touch under pressure from a touch after separation.

Both builds made blade contact in 106 of 192 scripted left-on-left attacks. The updated build stopped 51 of those attacks, up from 39. Short or late catches can still concede a touch. Passed 659 checks and 1,429 integration assertions. Verified the exported Mac game in a Metal window and updated both local distributions. See TESTING.md for scope and limitations.

## 2026-12-26 · Sustained opposition

A strong catch now holds the opposing point off line more effectively as the attacker extends. Sustained pressure on the foible makes the grip yield and slows wrist return. A disengagement under the blade or a withdrawal still frees it.

Passed 672 checks and 1,429 integration assertions. The shorter left-handed quarte that previously conceded a torso touch stopped the attack with both grips. Across the same 192 scripted lunges, 57 of the 106 blade contacts kept the point out, up from 51. Observed the shorter catch, an insufficient sweep and a bot disengagement in the exported Mac game. Rebuilt both local distributions. See TESTING.md for limitations.

## 2026-12-26 · Local blade flex and nine parries

Blade contact now bends the steel according to where the blades meet. Corrected excess flex under steady wrist pressure and the response when the tip is supported by a target. High hand positions now allow prime and neuvième within the same arm reach. Added a nine-parry guide to CONTROLS.md.

All nine prepared parries worked for right/right, right/left, left/right and left/left, with each pairing of pistol and French grips. Each of the 144 defenses was paired with the same attack scoring unopposed. The wider left-on-left quarte grid held 57 of 106 contacts, matching the previous total. Timing and blade position still matter.

Passed 1,282 checks and 1,429 integration assertions. Replayed all 36 pistol-grip combinations in a muted Metal window with the exported Mac game pack. Rebuilt the local Mac and Windows distributions. See TESTING.md for measurements and limitations.

## 2026-12-26 · Switch practice hands and match the opening guard

Added H and an Attack drill pause button to switch the opponent’s weapon hand. Both athletes now start in the same mirrored guard before each practice attack. Shift + left click extends, a stationary hold continues extending and a drag sweeps. Smoothed the shoulder, elbow, hip and knee transitions, matched the fabric across the breeches and relaxed the free arm in guard.

Passed 1,318 simulation checks and 1,437 integration assertions, including all 144 prepared parry trials. Inspected the controls, models and attack in the exported Mac game. Updated the local Mac and Windows builds. See TESTING.md for the test conditions and limitations.

## 2026-12-26 · Guided tutorials

Added Basic (14 drills) and Advanced (19 drills) to the home menu. Lessons wait for physical outcomes, show the next control and give feedback on missed attempts. Previous, skip, retry, a drill list and a course review are available. The advanced course includes all nine parries, a quarte–riposte, sustained pressure, changes of tempo, a feint, a disengage, a beat and a scoring flick. The game keeps completion marks within the active course.

The full suite passed 1,461 checks and 1,456 integration assertions. Inspected the exported Mac game with scripted inputs including a complete quarte and a flick touch. Replaced the local Mac and Windows builds after checking the Mac signature and the Windows archive. Human playtesting is still needed to assess ease of execution. See TESTING.md for the conditions and limitations.

## 2026-12-26 · Coaching gym and parry feedback

Moved tutorials and practice into a fencing club with a black-clad coach. The Attack drill holds en garde until extension toward the starting weapon-side shoulder. Removed its fixed quarte prompt and made the lower-left info panel opt-in. Guided parries now use line-specific attacks, mirrored finish drawings and a physical deflection check. Passing a lesson automatically opens the next one after 1.25 s, or the review after the last drill.

The final run passed all 1,491 simulation checks and 1,462 integration assertions. Verified automatic progression and the return to the competition arena in a muted Metal window with the exported Mac pack. Updated local builds and verified the Mac signature and Windows archive. Physical playtesting and Windows execution remain open.

## 2026-12-26 · More forgiving lessons and opposition on the return

The high feint now marks a partial mask threat, the lower line and the scoring extension. Parry setup has two stable guides and broader acceptance ranges. Forearm rotation is automatic by default, with a Q/E override and a Manual setting. Coach hand defaults to right independently of the player. H and the pause menu switch sides for a session. Corrected the coach distance and presentation for mixed hands. A loaded forte now steadies the wrist as the arm extends. Fast tip impacts account for the time remaining after contact.

Passed 1,652 checks and 1,474 integration assertions. In the comparison grids, clean flicks increased from 54 to 106 in 192 trials and clean ripostes increased from 56 to 66 in 96 trials. Results vary by pairing. See TESTING.md for the same-hand pistol exception. Verified the new guides, switch and scoring actions in the exported Mac pack and refreshed both local distributions. Human testing and Windows execution remain open.

## 2026-12-27 · Same-hand pistol ripostes and free sparring

Let the shoulder rotate into cross-body extensions while preserving the lateral hand and aim commands. Wrist bracing now responds to the moment of the load along the forte. The fixed same-hand pistol comparison improved from 4 to 10 clean returns out of 12 on each side. In a separate 90-trial left-on-left test with automatic rotation, clean ripostes with sustained blade or bell pressure rose from 34 to 79. Free sparring now breaks and returns both athletes to guard at deep blade compression, close quarters or a strip edge. The seeded opponent that forced a stationary player backwards 5.24 m caused no displacement on retest.

Passed 1,707 checks in the standalone runner and again in tools/check, plus 1,478 integration assertions. All 144 parry cases passed. The seeded bout finished 12–15 at tick 54,950. At 24 spans the benchmark measured 32 µs median and 209 µs p99. Verified the exported Mac game in a real window and refreshed the local Mac and Windows builds. See TESTING.md for the scripted conditions and remaining human and Windows validation.

## 2026-12-27 · Opposition coverage

Passed 1,707 existing checks and 144/144 new paired opposition trials. Each of nine parries scored under pressure against each hand and grip pairing, including both attackers' grips. The permanent matrix in tools/check verifies positive pressure on the scoring tick. Exercises use chosen lines, manual roll, timing and distance. See TESTING.md for the unopposed controls and limitations.

## 2026-12-27 · Private 1 v 1 multiplayer

Added **Multiplayer → Create lobby / Join lobby** with a copyable invitation, two seats, both kits and mutual readiness. A guest change requires fresh confirmation. Play on LAN, by direct IPv4 with reachable UDP 28746, or through the included standalone game server. See the [setup instructions](../README.md#fence-a-friend). Offline modes remain available.

Passed 1,707 checks in the standalone runner. The final tools/check run also passed all 1,707 checks, 144 opposition cases, 1,478 integration assertions and 52 network checks. The seeded solo bout finished 12–15 at tick 54,950. The 24-span benchmark measured 34 µs median and 317 µs p99.

Two game windows on the same Mac agreed on touches by either fencer. A complete 0–15 socket test delivered the same winner to both clients and released both seats. Verified both local ZIP archives and the extracted Mac app signature. No external server was deployed. Separate internet connections, Windows execution and play under network lag remain unverified.

## 2026-12-27 · Internet play by invitation

Internet is now the default connection. The host creates a lobby and copies the code. The guest can paste and join in one click. Both still confirm Ready. The game handles the direct connection attempt and relay fallback without public IP entry, port forwarding or account setup. LAN and the optional standalone server remain available.

Passed the standalone 1,707 checks and the full suite with 1,707 checks, 144 opposition cases, 1,478 integration assertions and 68 multiplayer checks. The seeded bout finished 12–15 at tick 54,950. At 24 spans the benchmark measured 32 µs median and 223 µs p99. Both exported Mac windows showed the same 0–1 result over the actual public relay. Verified both local archives and the Mac signature after extraction. See TESTING.md for the 253 ms relay measurement and the limits of single-machine testing. The third-party service is a prototype dependency.

## 2026-12-27 · Responsive multiplayer

Internet invitations now prefer a matching peer on the local network, retry direct internet connections and retain automatic relay fallback. Both fencers can see the route and ping before Ready and during the bout. Added automatic regional selection for builds with multiple approved endpoints. Only the original public prototype service is configured. No new hosting was purchased or deployed.

Each client predicts its own footwork, arm and blade locally, then reconciles with the host's acknowledged physical state. The host replays late commands within a bounded interval and confirms points once. Both players need the updated build. See the [network design](TECHNICAL_DESIGN.md#prediction-and-touch-decisions) and [test results](TESTING.md#2026-12-27--multiplayer-latency-and-correction).

The standalone physics runner passed 1,707 checks. The final full suite passed 1,707 checks, 144 opposition cases, 1,478 integration assertions and 96 multiplayer checks. The seeded bout finished 12–15 at tick 54,950. The 24-span benchmark measured 31 µs median and 199 µs p99. A 50 ms delayed quarte matched the on-time simulation. A simulated 250 ms round trip with periodic packet drops produced the same confirmed point on the host and guest.

Two Mac game windows agreed on 0–1 over local P2P. A separate public relay test measured 248 ms and both sides agreed on the touch. A standalone loopback match reached 0–15. Verified the Mac signature and both local packages. Direct traversal between separate households, Windows play and real multi-region routing remain untested.

## 2026-12-28 · Rollback, automatic direct upgrades and uniform fit

Both clients now restore and replay both athletes and their blades at 240 Hz. The room confirms touches once. Online inputs use a two-tick buffer, six-sample redundancy and clock correction. Only the opponent's displayed pose is smoothed. Both players need protocol 3.

A relayed room can move gameplay to a WebRTC data channel and back without a new invitation. The original relay still carries reliable control messages. Two clients on one Mac switched from the public relay to Direct P2P and confirmed the same result. No service was purchased. The test cannot establish home-to-home latency, IPv6 success or how often a direct route will be available.

The sleeves now share the jacket openings. The thighs meet along a curved seam, the hem follows the pelvis and the free hand rests with a softer curl. Both athletes and the coach use the requested lighter complexion. Inspected both guards, lunge and flèche in a Metal window. The clothing remains procedural and can overlap under extreme compression.

The final full run passed 1,707 checks, 144 opposition cases, 1,478 integration assertions and 111 multiplayer checks. The seeded bout finished 12–15 at tick 54,950. The 24-span benchmark measured 31 µs median and 188 µs p99. The standalone physics runner passed all 1,707 checks again after final fitting. A fresh source copy without the WebRTC extension passed all 105 applicable multiplayer checks. Both ZIPs and the Mac signature passed verification. Windows execution and play between different homes remain open. See [test details](TESTING.md#2026-12-28--prediction-route-changes-and-garment-fit).

## 2026-12-28 · Customize Fencer and the $5 Supporter Pack

Added a rotating, draggable 3D preview with close-ups, equipment thumbnails and searchable flag masks. The collection has 249 country and territory flags, four other mask designs including Classic, six guard finishes, nine shoe options including Club, twelve glove colours and optional jacket lettering. Everyone can preview the collection. An offline unlock enables saving a custom kit. Both peers see the saved appearance with protocol 4.

The full run passed 1,707 simulation checks, 144 opposition cases, 1,478 integration assertions, 37 supporter checks and 117 multiplayer checks. Verified both sides of a free and supporter match in two local windows and inspected the exported Mac data. Both free archives passed integrity and paid-file exclusion checks. See [validation](TESTING.md) and the [release guide](SUPPORTER.md). There is no live checkout yet. Windows execution, public sales and matches between separate homes remain unverified.

## 2026-12-28 · Automatic purchase unlock

Retired the manual activation screen. The in-game flow signs in to itch.io, checks for previous ownership, opens checkout for new buyers and automatically saves the requested kit when ownership is confirmed. A returning player can restore on a new computer. The current release stays in preview mode until the paid project and OAuth client are configured.

The full suite passed with 1,707 simulation checks, 144 opposition cases, 1,478 integration assertions, 60 supporter checks and 117 multiplayer checks. Verified automatic equipment and offline relaunch in a Metal window with exported Mac data and simulated ownership responses. Both ZIPs and Mac signature checks passed. Windows execution and live itch.io checkout remain untested. See [release guide](SUPPORTER.md).

## 2026-12-29 · Double Touch

Renamed the game, menus, arena signage, app icon, sign-in messages and desktop packages. Preserved the existing data directory on the Mac and confirmed offline restoration from a previous test profile. Rendered two store covers using the game's fencers and refreshed the first-person screenshot in the local store kit.

The required simulation suite passed 1,707 checks. The full suite also passed 144 opposition cases, 1,478 integration assertions, 60 Supporter Pack checks and 117 multiplayer checks. The seeded bout ended 12–15 at tick 54,950. Inspected source and packaged graphics on the M1. Verified both desktop ZIPs and the ad hoc Mac signature. Normal menu exit was clean. Timed shutdown with dummy audio still reports two WAV objects. Windows runtime, notarization, live checkout and publication remain unverified.

## 2026-12-29 · Refined action cover

Rendered the double touch in a muted, unfocused Metal window. Verified that both 0.9000 m blades ended at the staged contact marks and bowed by 0.0651 m and 0.0686 m. Inspected the guard profiles, contact flashes and perspective lines at 630 × 500 and at 238 pixels wide. The store ZIP passed integrity and file comparisons. Only the action cover and its 2520 × 2000 master changed in the kit. The required headless simulation suite passed 1,707 checks with zero failures. The rendered pose is promotional artwork and does not validate a live scoring exchange.

## 2026-12-29 · Supporter Pack store configuration

Configured the desktop game for the SnackKing Supporter Pack, project 5835804, with the supplied public OAuth client ID. Rebuilt both platform ZIPs and verified all three settings in the packaged Mac and Windows data. The required simulation suite passed 1,707 checks. The full run passed 144 opposition cases, 1,478 integration assertions, 63 supporter checks and 117 multiplayer checks.

In an unfocused Mac window with exported data and a local store fixture, the preview equipped after confirmation and persisted offline. A separate restore test kept a non-owner locked and unlocked an owner without sending either to checkout. The signed-out store URLs returned HTTP 404. Live consent, the seller's price, an actual payment and Windows execution remain unverified. No store settings changed. See [testing](TESTING.md) and the [release guide](SUPPORTER.md).

## 2026-12-30 · Double Touch gameplay review

- Added a remembered local profile with mirrored preview, two entry routes and separate course progress. The first pass had two focus errors during immediate page changes. Changed focus handling and rechecked the flow. Initial simulation suite passed 1,707 checks.
- Replaced the fixed two-step flèche with a continuous run and voluntary brake. Separated a pad hit from an open lane in the input tests and centered the retreating coach. The 1,722-check suite passed, including the new Basic finish. Later tests cover both braking feet, two fatigue levels, blocked lanes, clean passes, a scoring pass and physical counters during braking and settling.
- Added a first-to-five practice bout, first-bout explanations, saved tutorial navigation, technique feedback and the Novice response to repeated danger. Practice and coaching milestones each passed 1,722 simulation checks and 1,487 integration assertions.
- Added explicit control swaps and defaults, restart notices, display and HUD options, distinct replay trails, results and deciding-touch playback. Both clients can rematch without reconnecting. The first network pass cleared 122 checks. Recording isolated contact sounds exposed a zero pitch for the bell, now fixed and regression tested.
- Final full tools/check run passed 1,756 simulation checks, 144/144 opposition trials, 1,501 integration assertions, 63 supporter checks and 138 multiplayer checks. All four 36-case parry matrices passed. The Novice review then exposed a repeated sidestep. Released the lateral command on the first step and reran tests/run.gd with two new regressions, 1,758 checks and zero failures. The seeded match finished 12–15 at tick 54,950. See TESTING.md for timings and limits.
- Recorded nine muted-window review clips on Metal with isolated profiles and automated inputs. Synced game samples to captured events. Combined review decodes in full, 4,251 frames at 30 fps with nine chapters. A separate preview export used explicit local templates without replacing the existing published-candidate files. Mac signature and startup passed. Both ZIPs passed integrity checks. Generated builds and videos remain ignored.

## 2026-12-30 · Player Settings and P2P career

- Made the first profile confirmation mandatory, including the Escape path. The initial name is Another Unrated fencer, the right hand is selected and the name is ready to replace. Completed profiles retain their selections. The onboarding milestone passed 1,758 simulation checks, 1,505 integration assertions and 63 supporter checks. A separate read-only profile test verified recovery through the explicit session-only confirmation.
- Added Rated and Friendly hosts, rank display before Ready, per-result rating changes and a local Career view with five recent bouts. Ratings persist independently of name edits. Local socket tests covered both seats, replacement guests, priority, a direct route, relay fallback, dedicated play, repeat final frames, rematches, disconnects and friendly play. Final scores for rating edge cases were injected through the test referee.
- Full tools/check passed with 1,758 simulation checks, 144/144 opposition trials, 1,523 integration assertions, 63 supporter checks and 169 multiplayer checks. The seeded bout finished 12–15 at tick 54,950. Benchmark medians were 23, 30 and 38 µs for 16, 24 and 32 spans.
- Inspected 1280 × 720 Metal frames with isolated test data for setup, Career, lobby settings, a two-player lobby and results. Compared the focused name field across frames and observed the caret change. The unselected field differed only at the caret. Godot reported window focus despite the no-focus flag. The preview harness muted audio and disabled gameplay mouse capture.
- Exported matching Player-Preview downloads with local templates. The Apple Silicon app passed ad hoc signature verification and headless startup. Both ZIP integrity checks passed. No native Windows run or two-home test was performed. Ratings are local, unverified and do not sync across devices.

## 2026-12-30 · Five placements and letter divisions

- Replaced the initial medal ranks with 30 game divisions from U V through A I. The first five rated results use an accelerated adjustment and reveal the first rank on the fifth result. Rematches maintain each player’s independent placement count. Earlier rated bouts count toward placement without a reset.
- Protocol 7 carries each player’s placement count before Ready. Career, the lobby, results and the main menu hide provisional ratings. The changes do not affect the physical simulation or add a service.
- The required simulation run passed 1,758 checks. An initial UI type inference error was fixed before rerunning integration. All 1,558 integration assertions and 191 multiplayer checks passed. Tests include every division boundary, six consecutive bouts, friends at different placement stages, and a priority decision after relay fallback. Four synthetic previous-profile cases with one, four, five and 37 results preserved ratings and history across reload.
- Reviewed 1280 × 720 Metal frames with temporary profiles at zero and four placements, the fifth-bout reveal, a mixed lobby and the top division. A test referee supplied the final score. The muted preview disabled gameplay input and mouse capture. Godot reported focus even when launched in the background. The Mac export passed signature and startup checks and both preview archives passed integrity checks. Windows gameplay and play across separate homes remain untested.
- Final tools/check passed the full suite, including 144/144 opposition trials, a seeded 12–15 finish at tick 54,950 and benchmark medians of 23, 31 and 38 µs at 16, 24 and 32 spans.

## 2026-12-30 · Onboarding in the installed preview

- Reproduced the old heading, disabled blink, Skip button and Escape bypass by loading the package from the running Gameplay-Preview app. Updated the main build and the Gameplay, Player and Ranked preview folders in place, retaining the previous files outside Git. All four Mac apps and their ZIP archives have matching game-data hashes. An already-running copy requires a relaunch.
- The Welcome screen now selects the right hand both at first launch and when replaying the introduction. Escape cannot skip first-run setup. On a completed profile, canceling a replay restores the original hand and grip. Edit profile still opens with the saved choices.
- Ran tools/godot --headless --script tests/run.gd with 1,758 checks and tests/integration.gd with 1,564 assertions, both with zero failures. Ran a temporary profile through the updated packaged game in a muted Metal window, including Replay introduction after saving a left-handed profile. The cursor was suppressed on initial macOS focus loss during background launch. On replay, sampled frames showed multiple visible blink cycles with and without selection. The 3.6 s review clip decodes successfully. Mac signature and both ZIP integrity checks passed. Native Windows behavior was not tested.

## 2026-12-31 · Held flèche and interrupted landings

- Reproduced the abrupt free-arm change, the loss of forward head speed after the crossover and the frozen pose on a close-quarters break. In the same straight run with a stop request at tick 110, the largest free-hand movement in one 240 Hz tick fell from 0.386 m to 0.035 m. Minimum forward head speed after the initial drive and before braking rose from 1.08 to 2.07 m/s. These are game measurements from a scripted input sequence.
- Checked held G and simulated key repeat through 330 ticks in a clear lane, then a tap of S with G still held. The fencer launched once, covered over 4 m and recovered without restarting. The eight braking cases took 0.704–0.825 s to regain guard. The comparison lunges took 0.454–0.479 s. The mannequin test also confirmed both feet landed inside the 0.85 s break without an extra touch or any push on the coach.
- Ran tools/godot --headless --script tests/run.gd and tools/check. All 1,768 simulation checks, 144 opposition cases, 1,566 integration assertions, 63 supporter checks and 193 multiplayer checks passed. The automated bout finished. The 32-span benchmark reported a median of 40 µs and a 99th percentile of 255 µs on this run. Multiplayer coverage used local sockets and simulated delay.
- Inspected first-person and side views in a muted Mac Metal window using temporary profiles. Also loaded the exported Gameplay Preview pack to verify a held run, braking and a clean pass. The 18.75 s review clip uses game frames at normal and half speed with control labels. Updated the local app and preview packages, checked Mac signatures and both ZIPs. Windows was exported but not run. No live internet bout or human playtest was performed.

## 2026-12-31 · Hold-to-run controls and video

- Changed flèche sustain and release for both athletes, updated the tutorial and checked taps between ticks, remapping, focus loss, cancellation before takeoff, release on either foot and a lost release packet. Limited shoulder counter-swing to the free side after a weapon-side adjustment altered a passing touch.
- Ran `tools/godot --headless --script tests/run.gd` and `tools/check`. All 1,779 simulation checks, 144 opposition cases, 1,568 integration assertions, 63 supporter checks and 195 multiplayer checks passed. The automated bout finished at tick 54,950. The 32-span benchmark returned 39 µs median and 273 µs at the 99th percentile.
- Captured scripted inputs in the exported Mac game on Apple M1 Metal. During the long run the fencer covered 5.98 m before release at 3.55 m/s. Speed began falling on the release tick. The fencer travelled another 0.64 m and regained guard 0.73 s after release. Also checked an early release, the other foot, a clean pass, the first-person lesson and a touch against the retreating coach. Both lessons completed.
- Reviewed the 22.27 s clip with real-time and half-speed views, input labels and distance measurements. All 1,336 frames decoded. Verified the Mac signature and both ZIP archives. Windows was exported only. Multiplayer tests used local connections and simulated network conditions. Human playtesting and an internet bout between homes remain unverified.

## 2026-12-31 · Flèche free arm

- Revisited the coaching demonstrations and stepped through the previous review clip. Measured the wrist relative to the free shoulder along the piste. In the same held run, fore-and-aft travel during steady strides fell from 0.550 m to 0.149 m. The largest single-tick palm rotation during those strides fell from 0.075 rad to 0.011 rad at 240 Hz. These are measurements of the game animation.
- Solved the shoulder and elbow together, kept the wrist aligned with the forearm and tied the fingers to the actual reach. Added checks for a release during takeoff, a blocked catch step and a long run, including mirrored target positions and wrist continuity. Ran `tools/godot --headless --script tests/run.gd` with 1,786 checks and zero failures.
- Recorded real Mac Metal windows with scripted inputs and the exported game pack. The long run, early release, opposite-hand release, pass and chasing touch matched their previous logs for sampled distance, velocity, key state, gait, stop request and score. The 16.97 s comparison uses synchronized game frames at real time, one-third speed and half speed. All 1,018 frames decoded. Verified Mac signatures and both ZIP archives. Windows and internet play between homes were not tested.
- The initial full suite exposed a race in the local Ready test. In one of 50 repeated trials the guest saw the first vote before the host, and the test asked the host to cancel based on its earlier state. The test now requires both acknowledgments at each step. All 100 repeated lobby cycles passed with 1,100 assertions. The game’s lobby behavior is unchanged.
- The final `tools/check` run passed 1,786 simulation checks, 144 opposition cases, 1,568 integration assertions, 63 supporter checks and 198 multiplayer checks. The automated bout finished at tick 54,950. The 32-span benchmark reported a median of 40 µs and a 99th percentile of 322 µs.

## 2026-12-31 · Extend and withdraw during a held flèche

- Made the free arm follow measured weapon reach after the crossover. The first capture showed a fast reversal. Added a 0.065 s time constant to ease the free arm only and included its state in protocol 10. Tested sustained, withdrawn, renewed and partial reaches with either hand, along with restoration during withdrawal for both multiplayer seats.
- Ran `tools/godot --headless --script tests/run.gd` and `tools/check`. All 1,790 simulation checks, 144 opposition cases, 1,568 integration assertions, 63 supporter checks and 200 multiplayer checks passed. The automated bout finished at tick 54,950. The 32-span benchmark reported 38 µs median and 223 µs at the 99th percentile.
- Captured the exported game in a muted Mac Metal window with scripted mouse buttons and G. At 0.90, 1.50 and 2.20 s in the left-handed run, weapon extension went from full to zero to full. The wrist moved from 0.636 m behind the free shoulder to 0.140 m ahead of it and back to 0.632 m behind it. Forward speed stayed at 3.55 m/s at those samples. The right-handed sequence started in guard and extended during the run. The review includes real time and one-third speed with sampled input and reach. All 915 frames decoded at 60 fps.
- Verified the local Mac signature and both ZIPs. Windows was exported only. Multiplayer used local sockets and simulated network conditions. The scripted recordings do not establish human playtest results.

## 2026-12-31 · 9:16 replay director, multi-touch browser and WebGL2 demo

- Added `9:16` sequential cut (`1×` first-person mask POV → hard cut to `¼×` `28°` `3/4` diagonal close-up) and optional `9:16` 50/50 dual-POV split-screen alongside `16:9` broadcast replay, with all `9:16` HUD elements tucked inside TikTok/Reels safe zones (`x ∈ [676, 1176]`, `y ∈ [96, 828]`) and all interactive director buttons isolated in the side pillarboxes outside the `608 × 1080` capture frame.
- Cloned each awarded touch's `244`-frame `TouchReplay` buffer across solo, coach and multiplayer bouts (`seat 0` and `seat 1`, protocol 10 unchanged) to power **9:16 Highlight / TikTok & Reels** and the post-bout **Touch replays** browser on `Results`.
- Configured `gl_compatibility` WebGL2 rendering and single-threaded WASM export (`export_presets.cfg`, `tools/install-web`, `tools/package-web`), plus `browser_mode` flows for HTML5 pointer-lock loss auto-pause and direct itch.io desktop / `$5` Supporter Pack conversion links.
- Added one-click **Export → TikTok**, **Export → Instagram** and **Save 9:16 Video** in the replay director (`replay/clip_exporter.gd`, `tools/encode_mac.swift`, `tools/build-mac-encoder`), mixing 48 kHz blade/tip/box audio directly into a `720 × 1280` 60 fps H.264 + AAC `.mp4` via macOS `AVFoundation` (with pure-GDScript QuickTime `.mov` fallback on Windows without `ffmpeg`, and `MediaRecorder` download on WebGL2), revealing the saved clip in Finder/Explorer and launching TikTok Studio or Instagram upload. Caught and fixed an `AVAssetWriter` video/audio interleaving deadlock on `4.57 s` clips during live Metal window testing by switching to concurrent `requestMediaDataWhenReady` queues.
- Ran `./tools/godot --headless --script tests/run.gd` and `./tools/check`. All 1,799 simulation checks, 144/144 opposition trials, 1,594 integration assertions, 69 supporter checks and 209 multiplayer checks passed with zero failures. The seeded bout finished 12–15 at tick 54,950, and 16/24/32-span benchmarks measured 23/30/38 µs median and 177/191/227 µs p99.
- Inspected unfocused Metal Mobile and OpenGL3 Compatibility windows and verified full video/audio stream decoding (`-6.6 dB` audio peak, zero decode errors) on both the in-game exported `720 × 1280` `.mp4` and the fallback `.mov`. Rebuilt and verified `build/Double-Touch-Web.zip` and both desktop archives (including `codesign --verify --deep --strict` with bundled `epee-encode`). Live browser hosting on itch.io, native Windows export testing and Phase 2 WebSocket/WebRTC browser P2P remain open.
- Unified `16:9`, `9:16 Cut` and `9:16 Split` into one consistent **Export Studio** sidebar layout with zero button collisions, moved the replay score strip to the bottom edge below the action across all formats, replaced text playback buttons with a player-only YouTube-style timeline scrubber and icon transport bar (excluded from exported videos), and added vector-branded **Upload to TikTok**, **Upload to Instagram**, **Upload to YouTube** and **Save Video** buttons with a burned-in `DOUBLE TOUCH · snackking.itch.io` export watermark and auto-copied clipboard caption (`1,617` integration assertions, all 7 `./tools/check` suites passing).

## 2026-12-31 · Mask bib geometry and jacket clearance

- Replaced the 360-degree lathed bib (which penetrated the upper jacket by up to `59.8 mm` across 98–125 of 440 vertices and occluded the lower chin binding) with a double-sided 3D padded U-apron featuring a rounded `15 mm` piped edge, quilted throat channels and live 3D torso/clavicle/arm draping in `rendering/textile.gdshader`, plus a rolled top lip on the stand-up jacket collar (`rendering/uniform.gd`).
- Measured `0` outer or inner bib-to-jacket vertex penetrations (`0.0 mm` worst depth) across right- and left-handed guard, lunge, flèche, `quarte`, `prime` and crouch/lean-back poses, removed the procedural face silhouette under the mask wire grille (`rendering/mesh.gdshader`, `rendering/athlete_view.gd`), and visually inspected close-up poses plus live `Home`, `Customize Fencer` (Classic and custom/flag masks, standalone thumbnails and back collar view) and `Practice` black-coach views in unfocused Metal windows. The draping envelope is a visual approximation rather than a physical cloth simulation, and scoring target volumes are unchanged.
- Ran `./tools/godot --headless --script tests/run.gd` (`1,799` checks, `0` failures), `tests/integration.gd` (`1,614` assertions, `0` failures) and `tests/supporter.gd` (`69` checks, `0` failures), and refreshed the local packaged builds.

## 2026-12-31 · Phase 1 desktop playtest, version 0.2.0

- The desktop menus now show version 0.2.0 and protocol 10. Added a local feedback draft and copy button, a persistent purchase acknowledgment, progress and recovery messages for invitations, and connection quality guidance. Added installation instructions and a Windows checklist. Preserved the existing profile location.
- Prepared a fixed pair of playtest downloads under `build/Playtest/0.2.0-5d3ad23/`. Two vertical replay layout assertions failed in a working tree that was being edited during testing. Used the committed game at `5d3ad23` plus the updated packaging and verification tools in an isolated folder. No later in-progress rendering or replay edits are in this pair. The versioned ZIPs have a matching checksum manifest, and each archive includes START HERE.txt.
- Checked the actual x64 EXE, DLL, embedded pack, six icon resolutions and version metadata. The Windows EXE and DLL matched staging. The verifier rejected a truncated DLL, an EXE substituted for a DLL and a wrong version. Rebuilding kept an unrelated file in the release folder. Both archive hashes passed. The extracted Mac app passed deep strict signature verification with its WebRTC framework and executable replay encoder. The signature is ad hoc and the app is not notarized.
- Ran `tools/godot --headless --script tests/run.gd` and the full `tools/check` suite. The isolated run passed 1,799 simulation checks, all 144 opposition cases, 1,614 integration assertions, 69 supporter checks and 209 multiplayer checks. The seeded bout finished 12–15 at tick 54,950. The 32-span benchmark measured 39 µs median and 236 µs p99. A WebRTC stream reset warning in an earlier local run did not recur in two repeats or the isolated suite.
- Started the extracted Mac executable outside the project with a fresh profile. It loaded the main scene and exited successfully after 36 frames. Verbose teardown reported 11 unclaimed string names. Inspected the actual packaged data in a muted 1280 × 720 Metal window with scripted input and simulated purchase and network states. First launch showed Player Settings, the WebRTC class loaded, and the menu, filled feedback form, unlock message, connecting, service error, relay and direct states fit. Despite the no-focus flag, the window reported focus during some checks. No physical mouse input was required.
- Native Windows play and export, browser-downloaded Mac installation, two-home connectivity and live payment remain unverified. No storefront changes or uploads were made.

## 2026-12-31 · Contour-fit modular mask model and 3D wire mesh

- Rebuilt `rendering/fencing_mask.gd` around a tall, narrow vertical-oval (`~0.186 m × 0.296 m`) modular contour-fit épée mask profile with a `0.084 m` non-spherical front mesh dome, slender vertical central structural rib, continuous U-curved `34°` diagonal lower bib channel, curved matte-black occipital retention disc with dual black elastic straps, full 360-degree internal brow/cheek/chin-cup liner and a `5.5 mm`-inset cranial lining (`head_cap`) with neck column on a single `MeshInstance3D` so first-person and `9:16 Split` dual-POV head-layer culling stay intact.
- Updated `rendering/mesh.gdshader` with an orthogonal `0°/90°` FIE-pitch (`~3.1 mm`) woven stainless-steel grille using alpha-cutout (`ALPHA_SCISSOR_THRESHOLD`) open perforations up close, distance/grazing LOD anti-aliasing for thumbnails and full-strip views, and 3D cylindrical wire-strand bevel normals while preserving Classic, custom patterns, all 249 flag designs and brow/temple scoring LEDs.
- Slimmed the visual torso, chest armholes (`rx = 0.152–0.169 m`), sleeve radii (`0.052–0.060 m`) and visual shoulder sleeve origins to match a lean fencer's bi-deltoid build (`rendering/uniform.gd`, `rendering/tailoring.gd`, `rendering/athlete_view.gd`), hollowed the front suprasternal notch, centered a slender `rx = 0.058–0.064 m` stand-up collar at `zc = -0.019 m` `~0.030 m` behind the mask chin, and detailed the neck-hugging `rx = 0.069–0.074 m` X-Change bib with a double-stitched top band, `8.5 mm` bound perimeter and vertical center-front dart seam (`rendering/fencing_mask.gd`, `rendering/textile.gdshader`). Measured `0` outer and `0` inner bib-to-jacket vertex penetrations (`0.0 mm` worst depth) across right- and left-handed guard, lunge, flèche, `quarte`, `prime` and crouch/lean-back poses, and visually inspected standalone 3/4 and side renders, `Home`, `Customize Fencer` (front, side, rear-3/4, full-body sleeve seams, black coach uniform, flag thumbnails and active score LEDs) and close-up lunge/flèche views in unfocused `--no-focus` Metal windows.
- Ran `tools/godot --headless --script tests/run.gd` (`1,799` checks, `0` failures), `tests/integration.gd` and `tests/supporter.gd` (`73` checks, `0` failures), and rebuilt and verified the local Mac, Windows and WebGL2 packages. Bib draping remains a visual shader envelope rather than cloth collision, and physical scoring geometry is unchanged.


## 2027-01-01 · Fencing socks

- Customize Fencer now previews matching knee socks in Classic white, Rose, Scarlet, Emerald, Violet, Royal blue, Onyx and Marigold. White stays standard. Supporters can save the other colors independently of shoes. The calf knit follows the leg mesh. Coach clothing, scoring and movement are unchanged.
- Kept previous outfits readable and tested offline restoration, purchase preview, reset and mixed shoe and sock selections. The optional NET 10 lobby message lets older builds join with white socks. Verified both hosting directions on loopback with the previous network code from 730c684.
- Ran `tools/godot --headless --script tests/run.gd` (1,799 checks), `tests/integration.gd` (1,624 assertions), `tests/supporter.gd` (92 checks) and `tests/multiplayer.gd` (215 checks). All passed. Inspected Metal and OpenGL compatibility previews in unfocused macOS windows and saw the opponent's royal-blue socks from a free profile in a local match. Native Windows, live payment and play across separate home networks were not tested for this change.

## 2027-01-01 · Mask, bib and collar

- Matched the cage profile, woven screen, rubber binding, sloping bib attachment and curved sewn hem to the three reference views. Reproduced the old collar breaking through the mask during a deep lunge. The attached bib and collar now bend in the same head and jacket frames.
- Ran a local Metal diagnostic using the production textile vertex equations and the real jacket and bib mesh inputs. Tested deformed triangle pairs across 784 samples of guard, lunge, flèche, backward lean with duck, high hand and cross-body reach, covering both hands and both grips. Including the flat underside of the rail exposed contact near the first two rows of padding. The final sweep found zero intersections between the bib, mask and jacket with a 0.0001 m tolerance at the attachment. This samples poses and does not exhaust all possible commands or test contact with the moving sleeves.
- Added integration checks for seating both layers on the rail, clearance of the loose bib, the shared pose transform and independent materials. Passed `tools/godot --headless --script tests/run.gd` (1,799 checks), `tests/integration.gd` (1,630 assertions) and `tests/supporter.gd` (92 checks). Inspected macOS Metal and OpenGL compatibility renders of the loose and worn masks, flag, lights, coach and fitting-room previews. Recorded an in-engine turntable and slow-motion lunge, recovery and lean. Windows hardware and exported builds were not tested for this change.
- Tailored the lower jacket into a straight-sided hip hem with a double-stitched front triangular V-apron, tucked the high-waisted breeches rim inside the pelvis-locked waist, draped the lower skirt monotonically over both raised and trailing thighs without lateral hip flare or lengthwise stretch (`rendering/uniform.gd`, `rendering/textile.gdshader`, `rendering/athlete_view.gd`), tucked the body-cord clip beneath the rear hip hem, and added a 3D **croissard** retention strap looping between the legs to a rear buckle. Visually verified guard front/rear close-ups, deep horizontal lunge full and pelvis close-ups, `Home` and `Customize Fencer` views in unfocused `--no-focus` Metal windows (`0` front breeches-through-jacket clipping), and re-verified `tools/godot --headless --script tests/run.gd` (`1,799` checks, `0` failures) and `tests/integration.gd` (`1,630` assertions, `0` failures). Skirt draping remains a visual vertex-shader approximation rather than cloth collision, and physical scoring geometry is unchanged.

## 2027-01-01 · Natural en garde leg alignment and relaxed rear arm

- Raised the en garde hip-socket center to `0.902 m` (preserving `torso_base = 0.855 m` and full deep-lunge pelvis drop), narrowed en garde hip-socket half-spacing from `0.143 m` to `0.096 m`, and aligned the rear-knee IK plane slightly forward of the `~80°` rear shoe (`simulation/biomechanics/athlete.gd`, `animation/balance.gd`) so both shins stand naturally upright in en garde instead of bowing outward past the ankles. Slimmed thigh, knee, breeches-cuff and sock cross-sections with a tighter `0.074` knee fillet (`rendering/tailoring.gd`, `rendering/textile.gdshader`, `ui/fitting_room.gd`).
- Relaxed the en garde rear arm from `1.12 rad` (`64°` rear flare) to `0.46 rad` (`26°` hang beside the ribs) with the forearm and softly curled hand resting clear in front of the rear hip (`animation/balance.gd`, `rendering/free_hand.gd`), narrowing the exposed rear-arm target capsules for both athletes while keeping full lunge and flèche counter-extension.
- Validated with `tools/godot --headless --script tests/run.gd` (`1,799` checks, `0` failures) and `tests/opposition.gd` (`144 / 144` opposition trials), visually inspected left- and right-handed `Customize Fencer`, `Home` and deep-lunge renders in unfocused `--no-focus` Metal windows, and rebuilt and synced all local desktop and web packages.

## 2027-01-01 · Less squared-off en garde profile and down-the-piste preview framing

- Rotated the en garde shoulder line from `24.8°` to `~50°` (`joints.free` pivoted around `joints.shoulder` with constant `0.366 m` span) and profiled the hip axis to `~64°` (`lead = 0.090 m`, `half_hip = 0.100 m`) with heel-behind-heel ankle alignment (`fankle` plumb under `fhip`, rear heel tucked behind the front ankle with an `~83°` rear shoe) while keeping the relaxed `0.46 rad` rear arm clear of the rotated jacket waist (`simulation/biomechanics/athlete.gd`, `animation/balance.gd`). Centered the jacket collar under the head and tapered the worn bib's lateral wrap (`rendering/athlete_view.gd`, `rendering/textile.gdshader`) so the `~50°` torso turn introduces no rear-neck flare or bib clipping.
- Updated the `Customize Fencer` opening turntable yaw (`-0.04 * hand` instead of `-0.55 * hand` in `ui/fitting_room.gd`) and `Home` showcase camera (`core/main.gd`) from chest-facing angles to down-the-piste views matching live first-person gameplay for both right- and left-handed fencers. Updated the deterministic novice seed in `tests/novice.gd` (`seed = 5`) after `seed = 2`'s `+0.170 m` high-outside shot missed the narrower profiled rear shoulder.
- Passed `tools/godot --headless --script tests/run.gd` (`1,799` checks, `0` failures), `tests/opposition.gd` (`144 / 144`), `tests/integration.gd` (`1,633` assertions, `0` failures) and `tests/supporter.gd` (`92` checks, `0` failures). Inspected right- and left-handed `Customize Fencer`, `Home`, rear-collar and live first-person opponent views in unfocused `--no-focus` Metal windows, and rebuilt and synced all local desktop and web packages. Native Windows hardware was not re-tested.

## 2027-01-01 · Pre-launch polish review

- Played every mode through a muted `--no-focus` Metal harness with an isolated profile and no mouse capture: menus, all Basic and Advanced drill types, the six practice modes, a coach bout to five with instant replays, results, the touch browser and Export Studio. Ranked findings against common r/aigamedev and r/Fencing criticism in [POLISH_REQUIREMENTS.md](POLISH_REQUIREMENTS.md).
- Fixed the quick items. Referee calls now have a dark outline. The scoreboard shows COACH or the rating name instead of "D / AI". The Results and Pause button reads "Highlight clip / Export video". The post-touch prompt reads "Replay touch N" in a fitted panel. Practice hides its HUD while paused. The Coach bout button and Advanced toggle match the rest of the menu. The Customize Fencer full-body preview fades at its sides instead of clipping the blade.
- Main open issue (P0): loaded blades form S-curves, hooks and guard kinks at touches. A seeded headless B vs C bout held shortening at the 0.18 m limit in 13 of 22 exchanges. The shape comes from the symmetric arch in `Compression.bend`, not from excess shortening. No physics values changed in this pass.
- Ran `tools/check` before the final prompt-panel tweak: 1,799 simulation checks, 144/144 opposition trials, 1,634 integration assertions, 92 supporter checks and 215 multiplayer checks, all passing. The seeded match finished at tick 67,369 and the 32-span benchmark measured 39 µs median and 238 µs p99. After the prompt-panel tweak, `tests/run.gd` (1,799 checks) and `tests/integration.gd` (1,634 assertions) passed again, and the fitted prompt, referee outline, COACH label, pause screen and Results were rechecked in Metal windows. Human playtesting, native Windows play and notarization remain open.

## 2027-01-01 · Tapered FIE blade bow and 80/20 solo handedness

- Replaced the `sin(2π s/L)` double-clamped loaded-blade profile in `simulation/weapons/compression.gd` (which introduced two inflection points and hooked the button back parallel to the chord) with the fundamental single-arch buckling mode of a tapered FIE maraging épée blade (`(1 − 0.60 s/L)³` up to the `0.025 m` barrel, moment-free at the pinned button) closed onto the chord by polar rotation with exact `0.90 m / 24` span lengths. Retained the clamped onset profile below `0.012 m` of button compression and blended into the single-arch tapered mode by `0.052 m` so parries, bell-clearance sweeps and opposition ripostes keep identical contact behavior.
- Fixed the inverted pre-bend plane check in `simulation/collision/body_hit.gd` (`w.beam.bend.y > 0.025` instead of `< -0.012`) so lowering the point onto the torso bows upward along `+w.up` instead of drooping belly-down, held post-halt recovery aim (`referee/director.gd`) on `last_aim` until `load_contact.part < 0`, and aligned the rendered bell guard, socket, handle, glove and forearm sleeve coaxially with the forte root tangent (`rendering/weapon_view.gd`, `rendering/glove.gd`, `rendering/athlete_view.gd`).
- Changed solo-bout opponent handedness selection (`core/main.gd`, `SOLO_LEFT_HAND_CHANCE = 0.20`) from `50/50` to `80%` right-handed / `20%` left-handed while leaving Coach bouts, tutorials and practice drills governed by `Settings → Coach hand`.
- Ran `tools/godot --headless --script tests/run.gd` and the full `tools/check` suite: `1,802` simulation checks (`0` failures), `144 / 144` opposition parry-and-riposte trials, `1,638` integration assertions (`0` failures), `92` supporter checks (`0` failures) and `215` multiplayer checks (`0` failures). The seeded match finished at tick `51,024` and the 32-span benchmark measured `38 µs` median and `232 µs` p99. Inspected live `--no-focus` Metal frames across Mannequin mask and torso touches (right-handed pistol and left-handed French grip), first-person bout halts, `16:9` side replays and `9:16` close-ups. Physical blade calibration against an instrumented BF D blade, human fencer playtesting and native Windows testing remain open.

## 2027-01-02 · Skilled AI physical parries and opposition ripostes

- Upgraded `ai/opponent.gd` for ratings `E` through `A` so opponents hold calm, style-specific guards (closing into an engaged `~1.37 m` `Sixte` threat inside `3.12 m` while closing measure against passive partners), check in-progress steps cleanly via `c.step_press` on footwork reversals, recognize incoming direct extensions, lunges and flèches strictly from matured delayed observations, sweep physical parries across all nine lines at human hand/wrist speed, confirm steel engagement through delayed own-blade contact/forte load, and return immediate braced opposition ripostes while adapting `line_bias` and `direct_habit` within a bout.
- Across a 48-trial direct-attack benchmark (`direct_chest`, `direct_outside`, `direct_low` and `direct_fleche` × 12 hand/grip/style seeds), direct-attack player single-touch rate against `C` / `B` / `A` dropped from `42%` / `46%` / `31%` (`0` / `1` / `0` AI single ripostes, `94%` of direct thrusts touching `A`) to `29%` / `23%` / `27%` (`22%` on non-flèche direct lunges against `A`, with `28` / `30` / `25` parried attacks and `7` / `8` / `9` clean AI single-light parry-ripostes), while a crisp `150 ms` (`36`-tick) feint-disengage deceived `A`'s committed physical `Quarte` sweep for `6 / 12` (`50%`) single touches. Close-range blind flèches launched inside `2.58 m` can still beat `175 ms` visual latency (`5 / 12` single, `7 / 12` double against `A`) when not preceded by distance retreat or blade contact, matching real sensorimotor reaction limits.
- Added `tests/opponent.gd` (`8` deterministic checks covering shared human command bounds, zero pre-latency parry reaction, `Quarte` and `Sixte`/`Tierce` physical parries and single-light opposition ripostes, `begin_exchange()` buffer reset with intra-bout habit retention, and feint-disengage deception) and registered it in `tests/run.gd`.
- Passed `tools/godot --headless --script tests/run.gd` (`1,810` checks, `0` failures), `tests/opposition.gd` (`144 / 144`), `tests/integration.gd` (`1,638` assertions, `0` failures), `tests/supporter.gd` (`92` checks, `0` failures), `tests/multiplayer.gd` (`215` checks, `0` failures), `tests/match.gd` (`Finished 1 at 47,490`) and `tests/benchmark.gd` (`32 spans`: `39 µs` median, `235 µs` p99). Inspected live `--no-focus` Metal 4.0 side and first-person frames of `A`-rated `Sixte` guard, `Quarte` forte deflection and single-light opposition riposte, and rebuilt local packages. Human fencer playtesting of the new parry cadence and native Windows verification remain open.
