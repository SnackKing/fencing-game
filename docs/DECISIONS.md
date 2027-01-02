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

## 2026-12-25 · Blade pressure and disengagement

Separate sweep distance from both the fine mouse sensitivity and the sweep speed cap. Use an independent default sensitivity of 1.50 for linked hand and point motion. Leave the 1.50 m/s command cap and the physical limits of both athletes intact. The control mapping uses only mouse movement.

Steel impacts previously displaced the grip by 0.045 m per N·s at the next step. At 240 Hz that jump could reopen a loaded contact. Apply the impulse to grip velocity using the same effective inverse mass of 0.5 kg⁻¹ as the solver. Integrate the damped response with a decay rate of 16 s⁻¹. Resolve penetration by position correction. Apply compressive impulses only for closing motion, with a restitution estimate rising smoothly from zero at 0.6 m/s to 0.15 at 2.5 m/s. Friction stays at 0.22. There is no force pulling separated weapons together and no minimum engagement duration. These are tuning estimates. The shared 0.90 m blade, flex model and scoring thresholds are unchanged.

In bouts and free sparring, opponents above novice can try to change lines when their own loaded point has been pushed aside over multiple observations. Queue that observation with their delayed view of the weapons. The opponent can misjudge the line or react too late. It uses normal aim, extension and movement commands with its usual execution error. Keep the novice's committed attack and the repeatable Attack drill intact.

Only practice reads the contact summary. Display cumulative time with positive normal force and both arc positions on the user's blade. A 0.10 s gap between exchanges resets the readout on the next contact outside the Attack drill. The display never changes the physical response.

## 2026-12-25 · Left-handed quarte

Mirror forearm roll and lateral tremor with the weapon arm. A transverse impact now also changes the grip angle in proportion to the angular impulse about the hand. Use an estimated 0.45 rad per N·m·s, limited to 0.10 rad, with a 0.125 s exponential recovery time. This gives pressure near the opposing point more leverage. Either fencer can still release pressure or move around the blade. The same model applies to both weapons regardless of the command or fencing line.

The first span inside the bell could be shallow while another span penetrated deeply. Resolve the deepest point across all spans against the existing spherical approximation, with an effective radius of 0.068 m and center 0.032 m behind the socket. Account for the direction of bending and wrist motion when resolving an oblique impact. Recheck bell and blade constraints together up to five times per tick, applying each impact impulse once. These are modeling estimates. Blade dimensions, friction, input sensitivity and scoring criteria are unchanged by this correction.

## 2026-12-26 · Sustained opposition

Use the transverse impulse on each weapon to estimate load in its bending mode. Weight the force by the existing beam shape at the contact point. The same push loads the foible more than the forte and the bell contributes zero to this estimate. Limit each force sample to 9 N before weighting and filter with a 0.040 s time constant. This cap applies only to the grip response estimate. The solver still transfers the full collision impulse.

Between 0.40 and 1.00 N of filtered load, progressively slow grip recovery by up to 80% and reduce the component of wrist spring torque returning against that load by up to 75%. Continuing pressure in the same direction can raise angular compliance from 0.45 to 1.80 rad per N·m·s and the deflection limit from 0.10 to 0.20 rad. Let existing deflection recover smoothly as pressure falls. These are tuning estimates. The blade length, flex calibration, friction, commanded wrist drive, physical torque limits and scoring remain unchanged.

The response uses each weapon's own contact history. It has no knowledge of the attacker, defender, target or command being attempted. The load estimate decays freely and applies no force between separated blades. Both fencers can still slide, withdraw or change lines.

## 2026-12-26 · Local blade flex and nine parries

Keep the 0.90 m blade and the existing BF D estimate. Rigidity along the blade is `EI(x) = 15.9 (1 − 0.75 x/L)³ N·m²` on the more flexible axis, with a factor of 1.38 on the other axis. “Forte” and “foible” describe a continuous change in leverage and flexibility. Crossing the midpoint has no special effect on a collision.

For a load at distance a, integrate `(a−x)(b−x)/EI(x)` from the guard to the nearer of a and b to get the displacement per newton at b. Precompute this symmetric response at the span endpoints. Retain the dynamic tip mode and subtract its contribution from the table to avoid counting it twice. Interpolate between neighbouring rows for contact within a span. Two damped stages with an estimated time constant of 0.020 s each approximate local bending and recovery. Rebuild each span at its original length. This approximates higher modes without modelling every vibration of the steel.

Use the change in angular velocity after wrist drive, external impulse and speed limiting for inertial flex. Bound the base excitation of the tip mode by the wrist torque limit divided by rotational inertia. Apply the contact impulse separately after damping. A steady balancing torque then contributes no extra acceleration. Retune the estimated angular compliance to 0.30 rad per N·m·s at first contact and up to 1.20 under sustained pressure. Hand recoil decays at 28 s⁻¹. This supersedes the earlier grip estimates. There is no sustained force across a gap.

The impulse accounts for hand recoil. Instantaneous position corrections keep the hand fixed and use only the motion available to wrist rotation and local bending. A supported point restricts the arch to rotation about its chord. Bound the inverse mass used for positional correction below by 0.1 kg⁻¹ to avoid singular corrections. These rules apply equally to both weapons.

Allow 0.20 m of extra upward hand travel above the existing 0.32 m command radius. The shoulder-to-hand reach limit still applies. As the raised arm pronates, the elbow opens outward. Its solved position drives both the sleeve and the target capsules. The reference chart determines the nine test positions. Only the tests know their names or issue their input sequences.

## 2026-12-26 · Attack partner, Shift clicks and en garde

Use a remappable H shortcut while the mouse is controlling the weapon, plus a clickable button in the Attack drill pause menu. Start a fresh repetition when switching. Recreate both athletes so the new partner has the correct weapon, joints, footwork and contact geometry. Keep the player's grip and hand, practice totals and opponent appearance. T preserves the selected hand and clears the totals. A new visit to the drill starts with a matching partner. Blade work and competitive opponents keep their own selection rules.

The Attack drill uses the shared neutral guard command and clock for both fencers. Start with a bent elbow, 40% arm extension and a raised point. Lower the partner's point onto the drill line over 0.65–0.90 s, extend after 1.0 s, lunge at 1.21 s, then recover to guard. The mixed-hand partner stands 0.04 m to the player's non-weapon side to clear the overlapping blade lines at the 2.60 m starting measure. This is a fixed placement at setup. The command producer has no access to the player's aim or timing.

The new shifted extension gesture uses a 0.060 s decision window and 3 screen pixels of motion. Crossing the movement threshold first commits a linked drag with the accumulated motion. A stationary release gives one 0.085 arm increment. A stationary hold uses rapid extension with the same minimum increment. Releasing the modifier first cancels an undecided press. A committed drag stays a drag through release. The existing secondary drag still moves only the hand.

Relax the off hand near the rear hip in guard and keep the extended counterarm on a drive. Round the garment profiles at mesh creation, bend the sleeves and breeches tangentially around each hinge and blend them into the jacket and seat. The visible sleeve and glove follow the same joint positions as the scoring volumes. The surface detailing is visual only.

## 2026-12-26 · Guided practice

Run each lesson in a new practice world. Only the course completion marks travel between attempts. Use the ordinary human controller, athlete commands and scoring path. A lesson can observe solved motion, contact and switches, or supply the partner's fixed practice commands. The HUD markers never feed into the player's controls. Pause at the sweep and riposte cues and slow selected phases by scheduling fewer whole 1/240 s ticks for both fencers. The shared simulation time step and athlete parameters stay unchanged.

The partner uses the same hand as the learner. Set distance once at setup, including grip allowance at the board and half-step distance in the flick. Parry cues account for the player's configured sweep speed. Check roll, guard, point, loaded contact within 0.45 m of the guard, displacement of the attacking point off its requested line and a clean defense. A riposte also needs a scoring extension. These are coaching estimates for specific lines in this simulation. They are neither FIE judging requirements nor an exhaustive definition of valid fencing form.

Freeze successful attempts until the player chooses to continue. Leaving a drill without passing never increments progress. Keep this record in memory for one course and preserve existing key bindings. A bound arrow remains available to its original action, with navigation available from the pause menu.

## 2026-12-26 · Coaching lines, grading and gym

The general Attack drill takes a fixed mark at the defender’s starting weapon shoulder. Both athletes hold the same en garde commands until the coach extends. The partner projects the mark onto the aim plane using the planned lunge, with no observation of the player’s later motion. For opposite hands the coach starts 0.18 m to the side to keep the neutral blades clear. Repetitions remain open to any defense.

For the guided lessons use the French-school line pairs in [Zbigniew Czajkowski, Fencing Actions, table 1](https://usfca.org/wp-content/uploads/2023/09/Fencing_Actions.pdf#page=3). Prime and quarte defend high inside, tierce and sixte high outside, seconde and octave low outside, quinte and septime low inside. Inside and outside are relative to the defender’s weapon hand. The ninth varies by school. The player’s reference shows the guard high and the blade across the top of the mask. Use a mask attack for this version, consistent with the high targets described in the [Belgian fencing academy épée guide, §18.9](https://www.arab-ksab.be/Documents/ARABKSVB-R%C3%A8glementTechniqueEpee-Edition2024.pdf#page=23). These are teaching choices. The drill timings, distances and thresholds are simulation estimates, without regulatory standing.

This revision replaces the earlier strict catch and final pose checks. Preparation still teaches roll, aim and guard. For a stationary parry the solver must report compressive blade contact, the attacking point must move over 0.035 m away from its intended line in the taught direction, and the player must avoid a touch through withdrawal. A brief effective catch can pass. The upper-right drawing mirrors an illustrative finish and has no input into gameplay. Success holds the frame for 1.25 s of unpaused time before advancing automatically.

Practice and tutorials share a locally generated club gym and a black coaching uniform. Competitive bouts and their replays keep the stadium and white kit. Group static gym props by material for instancing. Keep the lower-left instrument panel opt-in and retain the independent blade-contact timing display.

## 2026-12-26 · Rotation, coaching and opposition

Use an automatic roll command by default. In ordinary fencing it reads the player’s own hand offset and requested point. The named parry lessons specify the starting palm orientation since two grips can cover the same line. Manual Q/E takes precedence until centering or the next exchange. No rotation code reads the opponent or issues an aim, guard or footwork command.

Use separate permanent setup dials with initial radii of 0.105 m on the aim plane and 0.072 m at the hand. Allow a 20% exit margin once a dial is set. Require a stable preparation for 0.38 s. Keep the physical parry check. The high feint now teaches a mask threat at 53–80% extension, followed by a change of line and a real jacket touch.

Choose the coach hand independently of the player. Default to right, save changes from Settings and allow temporary changes through H or the pause menu. In Blade work, move the opposite-handed coach across by the shoulder spacing to offer the same blade line. The exposed forearm changes side behind the guard, so the guided flick has its own starting distance and visual reference for this pairing. Adjust the coach’s approach distance for cross-body attacks and the stationary quarte riposte. These values are fixed before the exercise. Competitive opponents still use the bout seed.

Preserve the set guard position during extension and filter pressure near the forte to damp a rapid unloading stroke. Use swept impact time for the first transverse reaction on fast touches. See PHYSICS_SPECIFICATION.md for tuning estimates. The shared athlete commands and scoring thresholds remain in force.

## 2026-12-27 · Cross-body extension and free sparring

Keep the hand where the player set it in quarte. With a fixed shoulder, a wide guard consumed too much of the shorter pistol grip's forward reach. Let the shoulder turn into the extension and account for the lever arm of pressure when bracing the wrist. Both athletes use their own solved pose and loads. There is no hand-pairing test, grip-specific bonus, automatic return line or force holding separated blades together. Turning the shoulder moves the visible jacket and the scoring capsules together.

Free sparring has no bout referee to break prolonged contact. A pinned point could reach its mechanical stop, then every advance by the other athlete displaced the wielder. Stop the practice exchange at 0.15 m of blade shortening, allowing 0.03 m before the hard limit. Also stop for chest separation below 0.345 m, passage or a foot placement within 0.05 m of a side or end. Show the reason for 0.85 s, then reset the poses and controls. Keep the partner, fatigue and practice counts. These are practice settings and biomechanical estimates. Competition rulings are unchanged.

## 2026-12-27 · Private bouts over LAN and internet

Keep the solo game offline. Use one simulation and referee per two-player room so different frame rates or floating-point results cannot give the two players conflicting hits. Both clients submit the same control fields. Only the server advances the bout. This preserves opposition, flex, footwork and double touches. A player with higher latency sees their own input later. There is no rewind or correction to give either fencer a hit.

Encode the IPv4 endpoint, port offset, random 32-bit room value and typo check in the 16-character invitation. This avoids a central directory and lets LAN players fence offline. The code discloses the server address. Direct internet hosting requires inbound UDP connectivity. A standalone host can run the same simulation for two outbound clients. This is a private game for trusted players. No public service was provisioned.

Bind readiness to the current guest. A departure clears both votes, and a delayed vote from a previous pairing cannot start a bout. The clock continues if a player opens the menu. Both players must agree to skip a break. Keep instant replay and the last-bout recording in solo play so neither client pauses the other.

## 2026-12-27 · Automatic internet lobbies

Make Internet the default. Remove the public address field and the direct-host port forwarding workflow. Use the [public noray prototype instance](https://foxssake.github.io/netfox/latest/hosting/) for rendezvous and fallback. Try a direct connection first to minimize input delay. Reuse the same ENet packet protocol through the relay when the direct attempt fails. Neither player has to operate a server or change router settings. Keep the LAN and privately managed server options independent of this service.

Use a separate case-sensitive invitation format so guests can join without selecting a network type. The clipboard is read only when the guest clicks Paste and join. Keep the registration secret out of the invitation. A public relay can add noticeable latency, and control or UDP filtering can still prevent connections. A production deployment needs managed infrastructure with regional coverage and monitoring.

## 2026-12-27 · Direct connections, prediction and referee timing

Keep the invitation and both Ready votes. Prefer a verified local peer, then try direct UDP in both directions, then fall back to a relay. A local challenge lets two computers with the same public address avoid a relay even if their router cannot loop traffic back to them. Keep offline LAN available when there is no directory. Show the actual connection type and measured round-trip time before Ready and throughout play.

Keep hosting costs at zero for the prototype. Direct peers carry their own game traffic. Internet invitations still need rendezvous and some routers still require forwarding via a relay. Select among an operator's known sites at lobby creation and encode a stable site index in the invitation. Only the existing prototype service is configured. No paid region was provisioned.

Use protocol version 2. Predict local movement, arm drive and blade contact with the existing physical solvers. Restore the last confirmed state and replay outstanding commands on each update. Bound this history to 80 ticks. This can correct a visual prediction when an opponent acts unexpectedly. Both clients must run compatible builds.

The host can recompute both blades and bodies during a short pending interval. Limit each player's input age using measured latency and cap the interval at 100 ms. Score and play effects only after the relevant inputs settle. Keep the existing double-touch interval in simulation time. This trades some confirmation latency for a chance to register a late parry. The history limits and ping colors are engineering estimates.

## 2026-12-28 · Two-fencer rollback and direct connection upgrades

Use a host referee with client rollback for both fencers. Replay the physical blades and bodies together whenever new information arrives. This allows opposition to change on either side of the contact without requiring identical floating-point output across platforms. Keep all scoring, blade sounds and lights on settled time. Use the existing physical attack startup and referee halt to preserve timing. Adding a freeze to an ordinary blade contact would interrupt pressure, disengagement and riposte.

Buffer two 240 Hz ticks of online input for each seat. Repeat six commands per packet, deliver action edges reliably and adjust each client's room clock gradually. Smooth only small opponent corrections for display. These buffer sizes, timing limits and distances are engineering estimates. Offline play and the referee's double-touch interval remain unchanged.

Keep the join code and both Ready votes. When a guest needs the relay, try a separate WebRTC path over public IPv4 or global IPv6 in the background. Keep the ENet connection for reliable messages and fallback. No new paid service was provisioned. The existing prototype relay and IPv4 bootstrap remain dependencies for those connections. Bundle the native extension in downloads and keep its binaries out of Git. Both players need protocol 3.

Fit each sleeve to the moving jacket opening. Join the breeches along one curved central seam and anchor the lower jacket to the pelvis independently of shoulder tilt. Use the same lighter complexion for both fencers and the coach. These changes affect presentation only. Reach, target capsules and pressure are unchanged.

## 2026-12-28 · Optional cosmetics

Use a single game per platform and a $5 individually priced offline unlock. Keep all modes and equipment physics available to every player. A transferable file avoids accounts and a verification server. Its tradeoff is that any copy works. Keep the original out of the source tree and archives, pin its fingerprint and document private backups. Leave checkout unconfigured until there is an actual itch.io page.

Send only bounded appearance fields when joining or refreshing the lobby. Render the opponent independently of local ownership. Preserve the light banks over the painted grille and keep coach clothing separate. Use the game meshes for the rotating preview and thumbnails. Keep all shoe designs original and unbranded. See [design references and distribution steps](SUPPORTER.md).

## 2026-12-28 · Automatic Supporter Pack confirmation

This supersedes the manual unlock above. Keep a single installation and use a separate paid itch.io project for the cosmetics. A project ownership result cannot distinguish the pack from other contributions to the free game. Use the narrow game ownership scope, an authorization code with PKCE and a temporary loopback callback. Check before opening checkout so an owner skips payment. Keep the callback tab for checkout and poll itch.io while the game runs. Only a positive response for the correct paid project can complete a purchase. Save the selected preview automatically when the buyer requested it.

The local game retains an offline decision and appearance. Do not store OAuth tokens, ask for a receipt or scan download folders. Already activated development profiles keep access. A fresh installation, an interrupted check or a purchase outside the game may need Restore purchase. This design needs an itch.io account before payment, with no separate game account or hosted backend. It allows offline play at the cost of automatic refund revocation. See [release configuration and limits](SUPPORTER.md).

## 2026-12-29 · Double Touch

Use Double Touch as the public game title. Keep the existing Mac bundle ID, desktop user directory and ownership marker so returning players retain settings, recordings and outfits. The original brief retains the working title. No protocol or game rules changed.

The menu and store covers share one vector wordmark. Render the covers with the actual athlete meshes, fencing commands, kit shaders and scoring lights in Godot. The poses, framing and lighting are staged for the artwork. Keep this tool separate from gameplay and the exported game, and keep its PNG outputs outside source control.

## 2026-12-29 · Store artwork contact marks

The action cover uses a staged torso touch and a mask touch. Each point stays on its mark while the poster renderer turns the guard to follow the base of the loaded blade. The renderer uses a circular bend and enlarges the polished bells by 10% for thumbnail legibility. These visual choices, the point flashes and the stylized piste are confined to the cover tool. They have no effect on weapon geometry, scoring or athlete controls in a bout.

## 2026-12-30 · First launch and gameplay polish

A local display name, chosen hand and grip belong to the player profile. Nicknames do not change paid jacket text, ownership or the network roster. Existing installations retain their settings. Each course stores its own marks and lesson index. The current drill always restarts from its physical setup. Keep the Basic and Advanced lesson lists in order or migrate those indices when changing the lists. Continuing from Basic is an explicit choice even with the checkbox selected.

G is an edge, A/D steer future plants and the retreat command requests braking. Either plant can start a stop. Running and recovery use the shared athlete, including the same fatigue and foot placement rules for either seat and the bot. A halt or switch closure stops the forward drive without ending the referee's 45 ms scoring window early. The nominal 0.155 s running step, approximately 0.54 m travel, 0.26 s brake, subsequent balance recovery and drill tolerances are gameplay estimates, not FIE requirements. The coach bout uses the same referee with a goal of five. Count awarded doubles once and keep single touches separate from penalties.

Novice can try a sideways step after conceding and perceiving a threatening blade. The decision uses delayed observations and the score margin. No interpretation of the player's inputs is involved. Beat and forte setup use a 0.020 m guide and 0.30 s dwell. Impact, pressure, deflection and scoring still come from the physical solver.

Multiplayer protocol 5 carries the running phase, pending stop, confirmed contact type and quantized level. Only confirmed frames trigger sound. Rematches need two reliable votes. Keep the frame clock and advance the referee sequence across restarts so delayed poses and inputs cannot enter the new bout. End statistics are five additional bytes in the finished frame. A solo deciding-touch replay reuses the recorded exchange while the referee and recorder stay frozen. Online replays remain disabled.

## 2026-12-30 · Player settings and local ratings

Require confirmation of the initial display name, hand and grip. Keep tutorial entry optional. Preserve completed profiles. If writing fails, offer an explicit session-only confirmation and ask again next launch. Keep the career file separate from player settings, cosmetics and tutorial progress.

Use a local Elo rating for small groups playing over the existing connection. The host chooses Rated or Friendly before creating a room. Protocol 7 adds one placement count per fencer to the lobby alongside the mode and starting ratings. Players see each other’s placement progress or rank before voting Ready. Provisional Elo is hidden in the UI but shared between clients. No name or record is added to the wire. The lobby and each peer trust the other player's rating. Direct, relayed and dedicated connections use the same messages. There is no public ladder, matchmaking, identity check or rating service.

Use a 1,000 starting value and the standard Elo expectation scale of 400. Derive placement progress from rated wins plus losses, capped at five. This lets earlier profiles keep their totals, history and points without a separate migration. A fresh player's first five results use K = 80, then K = 40 from bout six. Each player's own placement count determines the adjustment. The changes can differ in magnitude when only one player is placing. Round to whole points with a minimum adjustment of one subject to limits of 1–3,000. Only show a peak after placement. A rank never changes the simulation.

Use the U, E, D, C, B, A sequence familiar from [USA Fencing](https://www.usafencing.org/news/2024/february/22/ten-essential-tips-for-navigating-usa-fencing-national-tournaments). USA Fencing uses U for unrated. Double Touch displays Unrated during placements and treats U as the lowest of six game ranks afterward. Each letter has five divisions V through I. Each step spans 40 points, with extended bands at U V and A I. The game does not confer official ratings.

Each client applies the referee's winner once on the transition to Finished and carries both updated ratings into a rematch. A disconnect before receiving that result leaves the local record unchanged. A disconnect during final delivery, a modified file or an unsaved profile can leave records inconsistent. This is a deliberate tradeoff for offline storage without a central authority.

## 2026-12-31 · Flèche stride and recovery

Keep G as a single launch. The crossover leads into a catch step, then alternating 0.71 m steps lasting 0.20 s at low fatigue. These replace the shorter running steps described on December 30. The moving foot, hip turn and free arm follow the same stride. Keep the weapon under player control throughout. A retreat input shortens the current running step at an estimated 8 m/s², then the landing leg supports a 0.22–0.26 s brake and a longer return to guard. These are simulation estimates. The scoring window and physical limits are unchanged.

A blocked run plants the raised foot first and gathers the other foot around the stopped pelvis. During a practice break only the interrupted attack can finish moving. No additional input or scoring is accepted. A switch closure, a pass and a physical obstruction remain distinct reasons for ending the run.

Protocol 8 carries brake time and the running arm blend for both athletes. Both peers need the new build. Treat a motion that ends within 0.1 microsecond of the intended footfall as landed so a restored float32 clock cannot add an extra tick to the stride.

## 2026-12-31 · Hold G to run

This supersedes the earlier flèche stop control. A press launches one attack. Holding G sustains the run in open space. Releasing G cancels a queued launch or starts slowing an active run on the next simulation tick. Once airborne, the fencer still has to land and regain balance. S requests a retreat after recovery. A touch, pass, obstruction or halt can end the run independently. The next attack requires a fresh press.

Keep the attacking crossover distinct from the running follow-through. The front shoe rolls off the piste, the trailing heel folds up and the free shoulder counterbalances the stride. The player controls the weapon arm throughout. The visual references were [Fortune Fencing’s demonstration](https://www.youtube.com/watch?v=Hgs92PakRY8&t=13s) and [Fencer’s Edge’s lesson](https://www.youtube.com/watch?v=771TCmbu2eA). The distances and timing are gameplay estimates.

Protocol 9 sends the launch and hold separately. Both peers need the updated build. Send changes to the held state immediately and include that state in the redundant input history so that one dropped packet cannot leave the opponent running.

## 2026-12-31 · Free arm during the flèche

The attack has one rearward reach. Keep the elbow outside the ribs as the arm opens, then let the bent arm swing slightly beside the waist during the run. This interpretation follows the [slow shoulder and hand demonstration](https://www.youtube.com/watch?v=771TCmbu2eA&t=162s) and [running follow-through](https://www.youtube.com/watch?v=Hgs92PakRY8&t=13s). Individual fencers vary.

Solve the free arm from shoulder rotation and elbow bend. The previous wrist target could pull the elbow inward during the fold. Using the elbow plane to orient the palm also avoids sudden rolls when the forearm passes through vertical. Derive finger curl from the recorded shoulder-to-hand span so live play, replay and remote poses agree without another network field.

## 2026-12-31 · Free arm follows weapon reach

Keep the opening crossover. After that, let the actual weapon extension determine when the free elbow folds or opens again. A player can retract, hold a partial reach or renew the threat during a single run. Ease only the free arm, leaving the player's weapon and footwork controls unchanged. The shorter swing during a sustained reach keeps the trailing hand from pumping with each stride.

Protocol 10 includes the smoothed reach value in each athlete's rollback state so resuming in the middle of a withdrawal preserves free-arm motion and target locations. Both players need this build. Recorded replay poses already include the solved elbow, wrist, palm orientation and fingers.

## 2026-12-31 · 9:16 social replay director and WebGL2 browser demo

Keep replay capture and presentation completely free of `ffmpeg` or external video encoders. Clone each awarded touch's `244`-frame `TouchReplay` pose buffer (`<= 300 KB` per touch, `< 4 MB` for a typical bout) into `bout_replays` during solo, coach and online bouts so players can browse every touch from `Results`. Online clients infer the scored capsule region locally when a settled `FRAME` lights a lamp without a local switch closure, leaving protocol 10 unchanged and keeping live online exchanges uninterrupted.

Prioritize a full-frame `9:16` sequential cut (`608 × 1080` centered in the `1920 × 1080` canvas) that plays the exchange at `1×` in first-person mask POV, holds `0.38 s` on the mask light, then hard-cuts `0.50 s` back into a `¼×` `3/4` diagonal close-up rotated `28°` off pure side-on (`tan⁻¹(|Δz|/Δx) = 28°`). Measure both athletes' solved head, feet, hands and blade endpoints in camera space so masks, bowed blades and tip trails fit full-height inside `9:16`. Keep `9:16` 50/50 dual-POV split-screen as an optional mode using two `SubViewport` cameras sharing `World3D` with head/jacket visual layers (`2` and `4`) culled per viewer. Tuck all in-frame `9:16` HUD elements inside `[676..1176] × [96..828]` (clearing the bottom `23.5%` caption zone and right `14.5%` button strip) and keep all interactive buttons in the side pillarboxes outside the `608 × 1080` capture stage.

Support one-click `9:16` file export with synchronized 48 kHz blade-contact, tip-switch and scoring-box audio mixed directly from the in-memory `AudioStreamWAV` bank (`replay/clip_exporter.gd`) so macOS and Windows creators do not need screen-recording software or virtual audio loopback drivers. On macOS, compile a small `AVFoundation` (`AVAssetWriter`) helper from `tools/encode_mac.swift` into `.tools/epee-encode` and `Double Touch.app/Contents/MacOS/epee-encode` at package time (keeping compiled binaries out of Git) with concurrent `requestMediaDataWhenReady` video and audio queues to avoid multi-track interleaving stalls on `>1.5 s` clips, outputting `720 × 1280` 60 fps H.264 + AAC `.mp4`. On Windows, use `ffmpeg` when present on `PATH` and otherwise write a self-contained QuickTime `.mov` (`jpeg` + `sowt` 48 kHz PCM) in pure GDScript with no extra DLLs. On WebGL2, record the `9:16` canvas region via HTML5 `MediaRecorder` and trigger a browser download. Since desktop browsers forbid pre-attaching local files to `<input type="file">`, reveal the exported file in Finder/Explorer (`OS.shell_show_in_file_manager`) and open `https://www.tiktok.com/tiktokstudio/upload` or `https://www.instagram.com/` simultaneously for a single drag-and-drop upload.

Target Godot 4.8 `gl_compatibility` and single-threaded WASM (`variant/thread_support=false`) for the itch.io `"Play in Browser"` demo to avoid `SharedArrayBuffer` COOP/COEP failures on Safari and standard itch.io embeds, excluding `addons/webrtc_native/*` desktop binaries from the web `.pck`. In `browser_mode` (`OS.has_feature("web")`), ship full solo bouts, practice, tutorials, touch replays and the 3D fitting room; detect HTML5 pointer-lock exit (`Escape` / tab blur) to auto-pause cleanly; and route Multiplayer, Home exit and Supporter Pack `$5` CTAs directly to the itch.io desktop and Supporter Pack listings instead of opening raw UDP/TCP or loopback `127.0.0.1` OAuth sockets. Ready `DirectLink.available()` for future WebRTC browser P2P.

## 2026-12-31 · 1-key Replay Studio grace window, online touch bookmarking and Multiplayer rank consolidation

Keep the ~3-second automatic mid-bout `16:9` instant replay completely uncluttered—showing only `Open Studio  R` and `Skip replay  Enter` rather than a multi-button toolbar that disappears before a player can move the mouse. Extend a post-touch `[R]` grace window across `Halt`, `Decision`, `Walk`, `Break`, `Guard` (`En garde !`) and `Ready` (`Prêts ?`) right up until `Allez !` (`Fence`) begins, consuming `KEY_R` before `human.event` so pressing `R` during `Prêts ?` never triggers an `initiated` false-start card (in continuous partner practice drills where `R` is `lean`, use `K` for a 5 s post-touch grace window alongside `Esc → 9:16 Highlight`). Pressing `R` in solo opens the looping `9:16` Replay Studio (`Space` play/pause, `B` bookmark, `Esc` resumes directly onto the piste). In live multiplayer (`online != null`), mid-bout playback stays strictly disabled; pressing `R` during the post-touch grace window instead toggles a local `★` bookmark on the touch (`Touch #N saved for Results`) and promotes that `★` touch onto the primary `9:16 Highlight  [R]` CTA on `Results` once the bout finishes.

Remove the standalone `Career` button from `Home` so players do not mistake local 1v1 rated history for a solo campaign. Display the player's current rank or placement badge (`Placements N/5` or division) directly on `Home → Multiplayer` and fold the `Multiplayer rank` screen inside `Multiplayer → Ranked record` alongside the `MATCH TYPE (WHEN YOU HOST)` (`Rated` / `Friendly`) selector.

## 2026-12-31 · Unified Export Studio, YouTube-style timeline scrubber and clip attribution

Unify `16:9`, `9:16 Cut` and `9:16 Split` inside one consistent **Export Studio** layout (`LEFT_PANEL_W = 348`, `RIGHT_PANEL_X = 1572`, centered `PREVIEW_16_9 = Rect2(384, 216, 1152, 648)` and `PREVIEW_9_16 = Rect2(708, 92, 504, 896)` with exact FOV projection scaling) so switching aspect ratios never changes sidebar UX or collides buttons. Move the in-video score strip flush to the bottom edge of the active video frame so it never obscures the athletes in `9:16 Cut`, `9:16 Split` or `16:9`. Replace text playback buttons with a player-only YouTube-style scrubbable timeline and icon transport bar (`▶/❚❚`, `|◀`, `▶|`, `↻` + `elapsed / total` timecode) positioned below the preview frame and hidden during `export_mode` so player controls never enter exported videos. Provide vector-branded **Upload to TikTok**, **Upload to Instagram**, **Upload to YouTube** (`https://www.youtube.com/upload`, supporting `9:16` Shorts and `16:9` widescreen) and **Save Video** actions; burn a compact top-right `DOUBLE TOUCH · snackking.itch.io` watermark into exported clips only; and automatically copy a ready-to-paste game link + hashtag caption to the OS clipboard on social upload.

## 2026-12-31 · Padded mask bib and torso-aware draping

Replace the closed cylindrical `bib` loft with a double-sided, rounded-edge 3D padded U-apron (`~0.011 m` nominal thickness, `~0.015 m` piped perimeter band and three concentric quilted throat channels) covering the front and lower-cheek sides of the mask shell while leaving the rear neck collar uncovered (`rendering/fencing_mask.gd`). Tuck the top-front attachment behind and beneath the lower rubber binding so the chin rim remains unbroken, and roll the top of the jacket's stand-up collar inward (`rendering/uniform.gd`). Under FIE m.25.3 / m.27 the bib protects the throat below the mask mesh; the sculpted dimensions, quilting relief and thickness are visual estimates, not certified FIE equipment measurements.

When worn by an athlete (`rendering/athlete_view.gd`), pass the mask-to-jacket transform, torso twist, breath and upper-arm endpoints to `rendering/textile.gdshader` (`kind == 3`, `bib_drape = true`). Deform the bib midsurface smoothly against a 3D upper-torso/clavicle dome, stand-up collar cylinder and upper-arm capsules, then rotate the local thickness offset and normal with an analytical orthonormal frame so the bib hinges cleanly over the chest and shoulders across guards, lunges, flèches and high parries without squashing its thickness or altering any physical target capsule, weapon or command state. Standalone mask thumbnails keep `bib_drape = false`. Remove the procedural `skin` face silhouette behind `rendering/mesh.gdshader` so both the classic dark-steel grille and painted custom/flag masks render over a clean dark interior.

## 2026-12-31 · Desktop release packaging

Windows x64 is the primary download. Cross-export on the Mac, check the actual executable resources and WebRTC DLL architecture, then qualify the release on Windows hardware. Use Double Touch for the title and SnackKing for the publisher metadata. The executable has no publisher certificate. Both platforms use the project version for filenames, app metadata and the in-game footer. Network compatibility remains a separate protocol number. Preserve the existing profile location.

Distribute the Mac app with an ad hoc signature and no Apple notarization. Include the app-specific macOS approval steps and Apple's warning guidance in both downloads. A successful local launch cannot reproduce a quarantined browser download. Keep backups, release ZIPs and checksums outside Git.

Feedback is a player-written, local draft. Copying includes the version, OS, architecture and network protocol. Opening the store page is a separate action. No background submission is involved. Keep the purchase acknowledgment separate from ownership and show it at the next menu so a bout remains uninterrupted. The lobby's 60 ms and 100 ms round-trip thresholds are presentation choices. They have no effect on matchmaking, fencing or scoring.

## 2026-12-31 · Contour-fit modular mask shell and 3D wire grille

Rebuild `rendering/fencing_mask.gd` after a modern modular contour-fit épée mask (modeled on the Leon Paul X-Change Contour profile using unbranded procedural SI geometry with no protected marks): an elongated vertical-oval central structural rib (`~0.186 m` wide × `0.296 m` tall at `z = 0.043 m`), a sleek `~0.084 m` front steel mesh dome with tighter horizontal bridge curvature so 3/4 views stay oval rather than spherical, an open-backed side mesh cage bounded below by a continuous U-curved `34°` diagonal bib track (`y = -0.143 m` at the chin rising to `y = -0.052 m` at `z = -0.088 m`), a full 360-degree internal brow/cheek/chin-cup liner, a curved matte-black occipital retention disc (`z ≈ -0.097 m`) with dual black elastic straps and low-profile side clips, and a matte-black cranial lining inset `0.0055 m` inside the side mesh (`head_cap`, hidden in standalone thumbnails).

Slide the top of the padded U-bib into the inner slot of the `34°` diagonal lower channel (`~0.0055 m` behind the outer chin rim), detail its outer weave with the double-stitched top reinforcement band, `0.0085 m` bound perimeter piping and vertical center-front dart seam, and taper its width (`rx = 0.069–0.074 m`) inward around the neck into a compact rounded-bottom front U-tab (`y = -0.232 m` at the front throat tip). To match a lean Olympic fencer's build and give realistic throat clearance beneath the chin without altering any simulation landmark or scoring target capsule, slim the visual torso and armhole widths (`rx = 0.152–0.169 m`), sleeve radii (`0.052–0.060 m`) and visual shoulder sleeve origins (`14.5–15.5%` toward `chest` in `rendering/athlete_view.gd`), lower the shoulder/armhole transition (`u ∈ [0.388, 0.590]`, keeping all 10 sleeve-stitch spans intact), sculpt an anatomical front suprasternal-notch hollow, and center a slender cylindrical stand-up neck collar over the cervical spine (`zc = -0.019 m`, `rx = 0.058–0.064 m`, `rz = 0.053–0.056 m`) in `rendering/uniform.gd` and `rendering/tailoring.gd`, with matching collar and chest envelopes in `rendering/textile.gdshader`. Under FIE m.25 / m.27 an épée mask has an electrically non-conductive bib and punch-tested mesh (`<= 2.1 mm` opening); all shell radii, wire pitches, channel angles, garment sections and padding thicknesses here are visual estimates and leave physical target capsules, weapon geometry and athlete commands unchanged.

Render an orthogonal `0°/90°` FIE-pitch (`~0.0031 m`) woven stainless-steel grille in `rendering/mesh.gdshader` with real alpha-cutout (`ALPHA_SCISSOR_THRESHOLD`) square perforations up close, alias-free LOD transition at thumbnail/arena distance, and 3D half-round wire-strand bevel normals while keeping all 253 mask designs and the brow/temple scoring LED banks.


## 2027-01-01 · Mask and jacket fit

The current model uses the supplied front, side and three-quarter photos and [Leon Paul's X-Change Contour mask](https://www.leonpaulusa.com/x-change-fie-contour-epee-mask.html) as visual references. All dimensions and the wire spacing are artistic estimates. The grille has separate wire coordinates on the dome and cheek screen, while the paint and scoring lights still use mask coordinates.

The edge of the cheek screen, the base of the rail and both skins of the bib share 57 stations under the jaw. In the fitting room the loose bib hangs from that rail. On a fencer, the upper collar follows the mask and the lower hem follows the clavicles. Constrain the final padded surface at the rail after bending the fabric. Checking only the centre of the padding can miss penetration by the lining. Shared geometry keeps thumbnail generation inexpensive. Each fencer has independent shader parameters, and the simulation still owns the mask centre and scoring volume.

Cut the lower jacket with a straight horizontal side/back hip hem (`u = 0.024–0.028 m`) and a monotonic double-stitched front triangular V-apron (`p.y -= hem * 0.128 * v_front` in `rendering/uniform.gd` and `rendering/textile.gdshader`) so rows never invert into a lateral hip flange. Tuck the high-waisted breeches rim (`y = 0.050 m`, `rx = 0.136 m`, `rz = 0.098 m`) inside the pelvis-anchored lower torso while keeping a continuous `C1` inner saddle seam (`y = -0.123 m`), drape the jacket skirt monotonically over medial-to-knee thigh axes without lengthwise femur stretch (`drape_thigh` in `rendering/textile.gdshader`), move the body-cord clip beneath the rear hip hem, and add a `0.027 m`-wide Catmull-Rom **croissard** leg strap (`Uniform.croissard` in `rendering/uniform.gd`) looping from behind the front V-apron tip cleanly beneath the crotch saddle to a rear buckle (`#181b21` webbing on the black coaching uniform). Under FIE m.25.4 a fencing jacket includes a croissard passing between the legs; all hem profiles, thigh radii and strap coordinates are visual estimates and leave physical target capsules, reach and commands unchanged.

## 2027-01-01 · Natural en garde leg alignment and relaxed rear arm

Raise the en garde hip-socket center by `0.047 m` (`y = 0.902 m` in guard, blending smoothly into the existing deep-lunge pelvis height as `balance.lunge` rises while keeping `torso_base` at `0.855 m` so chest, shoulder, weapon and `Torso` capsule heights stay unchanged), narrow the en garde acetabular half-spacing from `0.143 m` to an anatomical `0.096 m` (`lead = 0.076 m`), and separate the rear-knee IK hinge direction (`(-lateral * 0.74 + forward * 0.67)`) from the `~80°` rear-shoe plant (`(-lateral * 0.985 + forward * 0.17)`) in `simulation/biomechanics/athlete.gd` and `animation/balance.gd`. This eliminates the bow-legged `0.256 m` lateral knee overrun so both shins stand nearly vertical under the knees in en garde while preserving exact femur/tibia lengths (`0.478 m` / `0.465 m`) and full lunge/flèche reach. Slim the overly thick thigh, knee, breeches-cuff and calf/sock lofts by `~15%` with a tighter `0.074` knee hinge fillet (`rendering/tailoring.gd`, `rendering/textile.gdshader`, `ui/fitting_room.gd`).

Lower the en garde rear-arm shoulder angle from `1.12 rad` (`64°`) to a relaxed `0.46 rad` (`26°`) beside the ribs with a `1.46 rad` elbow bend, slight `0.18 rad` forward-hip forearm angle and softer finger curl (`animation/balance.gd`, `rendering/free_hand.gd`). Both athletes share this solved posture and its `Free arm`, `Free forearm` and `Free hand` target capsules, narrowing the exposed rear-arm silhouette by `~0.14 m` in guard while still opening behind the body during lunges and flèche crossovers. These joint angles and garment sections are biomechanical and visual estimates, not FIE requirements.

## 2027-01-01 · Profiled en garde alignment and preview camera angles

Rotate the en garde shoulder and pelvis lines away from the previous open `24.8°` chest posture into a classic profiled stance (`~50°` shoulder line, `~64°` hip line) in `animation/balance.gd` and `simulation/biomechanics/athlete.gd`. Pivot `joints.free` around the fixed weapon shoulder (`0.366 m` bi-acromial span) and leave `pelvis` (`torso_base`), `chest`, `shoulder` and weapon kinematics untouched so both athletes consume identical commands and preserve existing reach, blade contact and parry geometry while presenting a realistically narrower rear-shoulder target. Align the visual and target ankles heel-behind-heel (`fankle` at `+0.073 m` lateral directly under `fhip` at `+0.068 m`, `bankle` at `+0.040 m` lateral with an `~83°` rear shoe and `~57°` rear-knee hinge plane), keep the jacket collar concentric with the cervical spine (`rendering/athlete_view.gd`) and wrap the padded bib sides around the profiled neck (`rendering/textile.gdshader`).

Open `Customize Fencer` (`ui/fitting_room.gd`, `yaw = -0.04 * hand`) and frame the `Home` screen showcase (`core/main.gd`) down the piste rather than perpendicular to the chest so menus and live first-person bouts show the same profiled stance for right- and left-handed fencers. All posture angles, heel offsets and camera positions are biomechanical and presentation estimates rather than FIE rules.

## 2027-01-01 · Tapered FIE blade buckling curve and solo opponent handedness

Replace the full-cycle `sin(2π s/L)` loaded blade profile in `simulation/weapons/compression.gd`—which behaved as a double-clamped cosine wave with two inflection points and a reverse fishhook at the tip—with the fundamental single-arch buckling mode of a tapered maraging épée blade (`EI(s) ∝ (1 − 0.60 s/L)³` up to the rigid `0.025 m` barrel/button, moment-free at the pinned button) closed onto the guard-to-contact chord via exact polar rotation (`θ_i = A w_i − atan2(∑ sin, ∑ cos)`). Every span preserves its exact `0.90 m / n` length without stretching. Keep the clamped onset profile below `0.012 m` of shortening and blend to the tapered single-arch mode by `0.052 m` so sub-centimetre button compression during parries, bell-clearance sweeps and opposition ripostes retains identical contact geometry while every visible touch bend (`0.05–0.18 m`) curves smoothly through the foible with zero inflection points. Under FIE m.15 / m.16 an épée blade clamped `0.70 m` from the button must deflect `0.045–0.070 m` under a `0.200 kg` weight; the `0.60` wire-groove taper ratio, onset blend thresholds and `0.18 m` shortening stop remain simulation estimates and leave `Beam` free-blade stiffness, parries and multiplayer protocol 10 unchanged.

Fix the pre-bend buckling plane check in `simulation/collision/body_hit.gd` (`w.beam.bend.y > 0.025` instead of `< -0.012`): a negative tip coordinate in `w.up` corresponds to a downward-trailing tip (upward belly), so lowering the point onto the torso now arches upward along `+w.up` unless a strong upward tip whip (`> 0.025 m`) or oblique surface normal directs the bow outward. During post-touch `Halt` and `Walk` recovery (`referee/director.gd`), hold `c.aim = body.w.last_aim` until `load_contact.part < 0` before lowering the point to `0.65 m`, and orient the rendered bell guard, socket, handle, glove and forearm sleeve end coaxially with the forte root tangent `(w.points[1] − w.points[0]).normalized()` (`rendering/weapon_view.gd`, `rendering/glove.gd`, `rendering/athlete_view.gd`) so the blade never kinks at the guard socket.

Set solo-bout opponent handedness in `core/main.gd` (`SOLO_LEFT_HAND_CHANCE = 0.20`, `solo_opponent_hand`) to an `80%` right-handed / `20%` left-handed random draw, an empirical estimate of competitive épée demographics rather than an FIE rule. Practice drills, tutorials and Coach bouts continue to use `Settings → Coach hand`.

## 2027-01-02 · Fallible physical AI parries and opposition ripostes

Extend `ai/opponent.gd` above Novice (`E` through `A`) with calm engaged guard postures, delayed kinematic attack recognition (`seen` and `history` aged by the existing `[138, 87, 74, 62, 52, 42]`-tick visual latency), delayed tactile blade-load sensing on the opponent's own weapon (`feel_history` aged by `[48, 32, 22, 17, 12, 9]` ticks), human-rate 240 Hz parry sweeps (`PARRY_SWEEP_SPEED = [0.95, 1.05, 1.32, 1.44, 1.54, 1.65] m/s`, within `Human.MIN_SWEEP_SPEED..Human.MAX_SWEEP_SPEED`), and braced opposition ripostes using the identical `Command` contract as a human player.

Choose among all nine physical parries (`Prime`, `Seconde`, `Tierce`, `Quarte`, `Quinte`, `Sixte`, `Septime`, `Octave`, `Neuvième`) by projecting the delayed blade ray and tip velocity to the `0.54 m` forte plane with level-scaled Gaussian line error (`σ = 0.14..0.015 m`), adapting mid-stroke to low-line drops (`Quarte → Septime`, `Sixte/Tierce → Octave/Seconde`) or high-speed flèche sprints (`> 2.65 m/s`), adjusting outside-line guard offset (`+0.11` vs `+0.17 m`) for same- vs opposite-hand pairings visible from the delayed guard position, and tracking intra-bout direct-attack habits (`direct_habit`, `line_bias`) across `begin_exchange()`. Keep athlete capabilities, weapon mechanics and FIE 40 ms lockout rules untouched; all sensory latencies, sweep speeds, line noise values and measure goals are sensorimotor and tactical estimates rather than FIE rules.
