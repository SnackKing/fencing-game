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
