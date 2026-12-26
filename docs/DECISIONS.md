# Engineering log

2026-12-20. Empty Git repository on Apple Silicon, macOS 26.6.2. Downloaded the official Godot 4.8 arm64 release and templates locally with SHA-256 verification. Blender 5.3.1 is an offline authoring tool. No C++ without a profile. Use typed GDScript and procedural art. Prefer a calibrated low-order beam over independent rigid links to bound cost and avoid unstable high-frequency modes. Open questions include mode count for flicks, torsion, full-speed deflection against cloth, hand positioning and human calibration of AI and input. Target 1080p60 on M1. Treat headless throughput separately from graphical performance.

## Asset provenance and release

The jacket, sleeves, forearms, breeches, socks, bib and visor come from original lofts in tools/kit.py, exported with Blender 5.3.1. Rebuild the same named meshes to replace them. The original icon is assets/mark.svg. The remaining geometry, shader patterns and noise/oscillator sounds are generated in project code. No downloaded characters, recordings, venue logos or licensed sporting marks are bundled. The local speech facility invokes the OS at runtime and redistributes no voice data. Its output is not spatialized. Godot engine and third-party notices are generated from the runtime and included with the builds. A formal commercial licensing review and release signing are pending.

Godot 4.8 Mobile on M1 selected Metal. Project-local dependencies are ignored by Git. The first export with accented internal paths failed codesign verification. tools/sign-mac normalizes the executable and pack names, retains the accented display name and ad hoc signs the bundle. Release distribution will require developer signing and notarization.

## Point pressure, equipment and controls

Use a fixed-length loaded curve for sustained point pressure and keep the free vibration model for an unsupported tip. Both athletes use the same contact and movement limits. A tap of G can wait for a foot plant, with the referee clearing pending requests at Halt. The fencer remains responsible for aim, arm extension, line and lunge recovery.

The guard is a surface of revolution with a 134 mm diameter, 47 mm overall depth, rolled lip and inner pad. The collision proxy remains spherical. The original glove model takes its color blocking, long cuff and textured grip from the [allstar Gripstar](https://allstar.de/en/gripstar-glove/akh-gs-10.5-rh). All geometry and the grip shader are generated locally. No brand artwork or product photography is included.

Shift is easier to hold during continuous hand adjustments. Ctrl becomes the intermittent acceleration modifier. Update only the previous default pair so personal remaps survive. Wheel polarity is selectable because OS scrolling preferences change the events delivered to the game.

## Exchange reset and tempo

Keep Shift adjustments in place by default so the player can maintain opposition while aiming. Middle-click resets only the hand offset. The optional release setting supports players who prefer centering whenever they let go of Shift. Preserve existing bindings and fall back to a free keyboard key if middle-click is already assigned.

Discard previous movement and weapon requests at Halt and the handoff to live fencing. Keep the referee’s physical walk and recovery. The AI clears its delayed pose queue between exchanges while retaining its style and learned habits. The double step uses a signed press edge in the shared command. A held key alone continues at normal cadence.

The Blade work partner presents a repeatable line and mirrors the player's handedness. Beats and flicks arise from wrist dynamics, flexible displacement and physical contact. No action button, target selection or scoring exception is involved.

## Novice timing and athlete rendering

U uses the same fencer and weapon commands as E through A. Its delayed view is 138 ticks old at minimum, about 575 ms. The bot estimates horizontal distance, waits between steps, presents its point for 90–132 ticks, then finishes on the line selected during preparation. A missed attack leaves 170–242 ticks to regroup after the finish. These are gameplay estimates. An advancing opponent can still run onto the point during preparation. No change to scoring, contact or athlete capability.

The original Blender jacket, bib and visor remain in use. The sleeve, forearm, breeches and sock OBJ files are retained as source references. Their runtime replacements in rendering/tailoring.gd are continuous sections skinned around the simulated elbow and knee positions. The shaders only change the display. The shoes, glove cuff, steel shading, lighting, boards and rails are also original procedural work.

The first spectator bank and the white cloth detail in assets/fabric.png were created specifically for this project with OpenAI image generation on 2026-12-21. Only the fabric remains in the game. The fabric texture was generated without a branded reference. There are no network requests at runtime.

## Fencer posture and anatomy

Use the supplied side-on competition photo as a pose and tailoring reference. The masks, exposed hands, jacket and fastenings are original meshes built in Godot. The photo and its venue marks are not included in the game. Two cosmetic variants share all physical dimensions. The bout seed selects the opponent appearance independently of the AI's command stream.

Solve the free arm at the physics rate. Derive its reach from foot separation, lean and forward velocity, then use the same two-link inverse kinematics as the weapon arm. Move the mask, toe and free-hand scoring targets with their respective landmarks. Keep the camera on the eye landmark and preserve weapon-arm control. Suppress idle breathing on the stationary mannequin and Blade work partner. The jacket twists between the shoulders and pelvis, and the head inclines during a drive. All these offsets and timings are artistic or biomechanical estimates.

## White kit, wrist rotation and short footwork

Use the supplied close-up as a reference for the neutral leather, folded edge, wrist seams and long gauntlet. Build the glove in the weapon frame. Rotate the wrist sections progressively onto the forearm and leave the grip end fixed. The fingers sweep around the handle, with a different hand angle on a straight French grip. This replaces the earlier colored glove. The weapon, scoring targets and contact rules are unchanged. The arena now draws static, softly lit silhouettes, rows of seats and aisle lamps in a shader with no faces or audience image.

The [Olympic replay around 8:51](https://www.youtube.com/watch?v=j8BWUpctZX4&t=531s) informed the short probing step, low changes of direction and quick return to guard. Durations, distances and the knee dip are gameplay estimates. The timing was not extracted using motion capture and is independent of FIE requirements.

Use the same 240 Hz motion model for both athletes. The default 0.36 m step takes 63 ticks at rest. A reversal brakes on the supporting leg, then follows the existing path back to guard. The last 0.024 s of a step is committed to the plant. Carry speed between same-direction steps when the next command is known before deceleration. Space produces a low bound over half the configured step distance. A direction pressed during flight selects the next push-off. A lunge or flèche takes precedence at landing.

## Referee replay, appearance and blade contact

The home screen and most drills previously selected the tied hairstyle directly. All modes now use a covered mask backing, a straighter jacket waist and broader shoulders. Skin tone remains cosmetic. The rig, scoring volumes, reach and capability are unchanged.

Keep the last 244 solved poses per athlete in a circular buffer during live fencing when instant replay is enabled. Capture each accepted switch closure with its blade shape, contact anchor and scoring capsule. After Halte, play up to 0.95 s of lead-in, slowing the last 0.25 s and any subsequent double-touch interval to quarter speed. Hold the last contact for 1.2 s. These durations and the camera angle are presentation choices. The scoring box still decides the result. Pause simulation, perception, match time and command logging until review ends. Practice, cards and annulled lights do not trigger review. This short review is independent of saved bout recordings.

Use original, locally synthesized 48 kHz contact samples. A short noise burst and two sets of damped, inharmonic modes model a blade hit or a guard. A sliding contact excites softer, intermittent resonances. Use normal speed, force, tangential speed, guard impulse and separation time to choose an event and level. Cache the resulting sound, location, pitch and volume per event so slow motion plays each once. The audio parameters are estimates. Neither recordings from the linked video nor a network connection are needed.

## Lunge, flèche and replay traces

The two supplied photos informed the body angles and weight transfer. The timing and distances are gameplay estimates. Both fencers solve the same moving joints and target volumes. The opponent and player still decide when to extend and where to aim. The attack raises a fully extended hand relative to the falling shoulder. A bent arm can remain back. No opponent position enters this calculation.

- A lunge keeps the rear foot planted. Limit forward hip travel by the available leg reach and lower the hips with the physical stance width. A depth change within the first 45% moves the proposed landing gradually. Hold the pose until the existing recovery command. Level the first-person camera a little as the hips sink to keep the mask clear of the scoreboard.
- A flèche pitches the trunk forward over the front support. The rear heel lifts and the leg trails before crossing. The front foot rolls over the ball as the support changes. The crossover and following step take about 0.26 s and 0.146 s from rest before the braking steps. Scale the crossover with the starting stance. A mechanical stop lets the trunk recover gradually while the feet plant.
- Mark both points using the scoring colors. Project a 0.25 s history of each tip through the current replay camera and stop its path at its own scoring instant. Keep body-region text in the score strip, away from the blades.

## Blade calibration and inside parries

Use one 0.90 m BF D estimate for both fencers and both grip positions. The maker lists several bend profiles and provides no numeric D-grade target on its [maraging épée page](https://blaise-freres.fr/lames-epees-maraging/). Choose 50 mm in the [FIE m.15 fixture](https://static.fie.org/uploads/42/213678-NEW%20Material%20Book%20December%202026%20ang.pdf#page=20). Tune the two damping ratios separately. With only the rigidity increase, a displaced point rebounded onto the jacket and the established pistol-grip flick fell short. Preserve the original parry and flick inputs as regression cases.

Keep hand-only Shift movement as the default. The optional linked control adds twice the hand displacement to the aiming reference. The player supplies the direction, distance and timing. It emits the usual hand and aim commands, with the same reach, speed and torque limits. The control has no information about the opponent. Centering removes the linked component.

The Attack drill uses a repeatable same-handed partner with a pistol grip at 2.56 m separation. The previous 2.96 m start allowed the lunge to fall short three times in a row against a stationary player. Report first blade contact along the solved arc, guard contact and actual incoming touches separately. Stop recording contact at a touch and retain the result through recovery. No inference about the cause of a miss is needed.

## Controlled linked sweeps

In the first linked control, a quick drag sent the full aim change to the wrist while the arm was still traveling. This excited the blade and caused the point to overshoot. Accumulate linked mouse displacement for each 240 Hz physics tick and move the hand and aim references together. Keep the same final reach and 2:1 reference ratio. Limit hand command speed to 1.50 m/s by default, adjustable from 0.75 to 1.75 m/s. These are input tuning choices. The underlying athlete, blade and contact models are unchanged.

Use the same limit when centering. Drop pending travel on a reversed axis before applying the new delta so the player can check a motion. Clear pending travel on pause, control-mode change and exchange reset. Preserve ordinary aim, hand-only and wrist input.

## Default hand movement and scoring masks

Use Hand + point at 1.50 m/s for a new profile or a profile with no hand movement setting. Preserve explicit Hand only selections and custom speeds. A linked lift already raises the point, so the flick drill can start with a horizontal adjustment.

Use the supplied photograph as a visual reference for a brow panel and two split temple panels. Draw the LED pattern in mask coordinates, blend small dots at distance and let the grille attenuate the light. The wearer sees a faint red reflection inside the top corners when the mask overlay is on. Panel size, spacing, intensity and reflection are artistic choices.

Use the scoring box signals for both the post and masks. Each fencer lights in their own scoring color. A point awarded by penalty has no switch signal. A double at 14–14 has two signals and no awarded point. Replay reads the recorded closure tick for each side, shared with the tip markers. Returning to the live decision restores the box signals. The lights have no effect on contacts, rules or AI.

## 2026-12-23 · Starting guard, arm travel and sound

Use the supplied side-view photo to estimate a relaxed starting arm. The two fencers carry their hands at different heights, with the elbow below the glove and both points inclined about 22° above horizontal. This is a visual reference for a default stance. Fencers can vary it freely. The posture and rates are tuning estimates, with no claim of an FIE requirement.

Use the same neutral command for both athletes, the referee’s guard and each new exchange. Start at 40% extension with a 1.65 m aim height. The initial wrist angle follows the requested line so a new weapon does not swing up from horizontal. All subsequent changes use the ordinary torque and contact model. Lowering the point for a torso attack requires mouse input. Keep aim, roll, hand offsets and footwork independent. Set the practice lunge distance to 2.60 m between body centres and raise the Blade work partner’s hand offset by 0.034 m to preserve the presentation of the forearm.

Remove the synthesized breathing swell and uniform hiss at the player’s request. Both fencers emitted filtered noise together every 3 s. A second cue sampled arm speed every 0.4 s. Retain the continuous crowd, event-driven footwork, blade and scoring sounds, referee calls and visible breathing motion.

## 2026-12-25 · Choosing the hand motion during a phrase

Determine each button's role when it goes down. Holding the hand modifier turns the retract binding into hand-only movement and the extend binding into a linked sweep. Keep these presses out of the arm and start-of-action inputs through release. The most recently pressed drag takes priority while both buttons are held. Releasing the modifier restores plain aim. A fresh click is required for arm travel.

Apply the linked turn only to new hand travel. Switching from hand-only movement to a sweep leaves the previous hand offset out of the turn. Keep independent aim as the return target. Preserve the existing preference for movement with the modifier alone, and expose sweep speed for both preferences because both support the linked drag.
