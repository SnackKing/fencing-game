# Project Épée — First-Person Competitive Fencing Simulator

You are the lead software engineer, physics engineer, game designer
and technical artist responsible for building Project Épée.

Build a complete, playable V1 of a realistic first-person competitive
épée fencing simulator.

This is a sports simulator. Realism is the highest priority, even
when it increases the difficulty of mastering the controls.

The intended audience includes experienced competitive épée fencers.
A real fencer should be able to apply their existing tactical
knowledge, distance management, point control and understanding of
blade mechanics within the simulation.

The project may eventually be commercially released on Steam.

## 1. Technology

Use:

- Godot 4, latest stable compatible release
- GDScript for primary gameplay development
- C++ through GDExtension where profiling demonstrates a need
- Godot Mobile renderer initially
- Git version control
- Blender for procedural asset creation and asset processing

Target platforms:

- macOS Apple Silicon
- Windows x86-64

Primary development and testing hardware:

- Apple M1 Mac mini

Performance target:

- 1920x1080 resolution
- Stable 60 FPS
- Low input latency
- Independent fixed-timestep physics simulation
- Benchmark 240 Hz weapon simulation initially

Avoid unnecessary dependencies, paid services and runtime cloud
APIs. The single-player simulator must run entirely offline.

## 2. Development instructions

Before implementing gameplay:

1. Inspect the development environment.
2. Identify and configure required dependencies.
3. Create the complete Godot project structure.
4. Create the following persistent documentation:

   - AGENTS.md
   - README.md
   - docs/GAME_DESIGN.md
   - docs/TECHNICAL_DESIGN.md
   - docs/PHYSICS_SPECIFICATION.md
   - docs/CONTROLS.md
   - docs/RULES.md
   - docs/ROADMAP.md
   - docs/DECISIONS.md
   - docs/PROGRESS.md
   - docs/TESTING.md

5. Persist all requirements from this prompt in those documents.
6. Record assumptions, implementation decisions and unresolved
   engineering questions.
7. Begin implementation immediately after documentation.

Do not stop after generating a plan.

Work incrementally through the development milestones. Validate
each milestone before proceeding. Maintain a runnable project
throughout development.

Update PROGRESS.md after each milestone so another Codex session
can resume development without losing context.

Do not silently remove difficult requirements or substitute arcade
mechanics for simulation mechanics.

Use reasonable engineering judgment when requirements are
underspecified. Document those decisions.

## 3. Fundamental simulation philosophy

The player controls the fencer's body and weapon.

Fencing actions should emerge naturally from the physical
simulation wherever possible.

There must be no dedicated buttons for individual parries, beats,
disengages, binds or flicks.

For example:

- A parry results from physically displacing the opposing blade.
- A disengage results from maneuvering around the opposing blade.
- A beat results from rapid blade contact.
- A flick results from wrist acceleration and blade elasticity.
- A riposte results from an attack following a successful parry.
- Opposition results from sustained blade contact during extension.

The player should be capable of discovering physically valid
fencing actions that were never explicitly programmed.

Prohibit:

- Aim assistance
- Automatic parries
- Homing attacks
- Random accuracy cones
- Artificial attack cooldowns
- Uninterruptible canned combat sequences
- AI access to player inputs or future actions
- Damage, health bars or RPG statistics
- Artificial physical advantages based on difficulty

Use real-world units throughout the simulation.

## 4. Weapon simulation

Implement a realistically proportioned competitive épée.

Research and use current official FIE equipment specifications
where applicable. Document sources and distinguish regulation
values from estimated physical parameters.

Model:

- Blade length and geometry
- Blade mass distribution
- Rotational inertia
- Elasticity
- Variable stiffness along the blade
- Directional bending stiffness
- Elastic recovery
- Blade oscillation
- Damping
- Blade-to-blade friction
- Sliding contact
- Guard collision
- Spring-loaded scoring tip
- Grip geometry
- Wrist and hand compliance

Investigate a custom flexible rod simulation using XPBD,
discrete elastic rods or another suitable numerical method.

Initially evaluate 16–32 blade segments with appropriate substeps.
Validate stability, accuracy and performance before committing
to the final solver.

Implement continuous collision detection or an equivalent
reliable solution for high-speed blade interactions.

Thin blades must not routinely pass through one another.

The forte should naturally provide greater mechanical advantage
against the foible.

External blade forces must influence the weapon's orientation,
arm stability and point position.

Avoid relying on independent rigid-body chains if they introduce
unacceptable instability or unrealistic energy.

Both fencers must use the same weapon simulation.

## 5. Grip selection

Support:

- Pistol grip
- French grip

The player selects their grip through Settings.

The opponent's grip is randomized at the beginning of each bout.

Implement meaningful but subtle physical differences through
grip geometry, hand position, leverage, rotational inertia,
wrist mechanics and grip compliance.

The French grip should generally provide less leverage and more
demanding point control than the pistol grip without exaggerated
artificial penalties.

Use a fixed, documented French grip hand position in V1.

Allow future support for adjustable hand positions and pommeling.

## 6. Point control

Mouse movement controls the intended weapon point.

The actual point must result from simulated weapon and arm
movement rather than snapping directly to the requested position.

Simulate:

- Inertia
- Limited acceleration and deceleration
- Overshoot
- Blade oscillation
- Subtle physiological instability
- Extension-dependent stability
- Footwork disturbances
- Wrist configuration
- Physical blade contact
- Subtle fatigue effects

Rapid, poorly controlled movements should be more difficult to
execute accurately than deliberate movements.

Point control must be learnable, consistent and skill-based.

Avoid excessive random noise.

Do not display a permanent crosshair during competitive bouts.

Support optional diagnostic point visualization in practice mode.

## 7. Weapon arm controls

The player must be able to independently manipulate:

- Horizontal and vertical point position
- Horizontal and vertical hand position
- Arm extension
- Extension speed
- Retraction speed
- Wrist angulation
- Forearm pronation and supination

Use anatomically constrained inverse kinematics and physically
limited joint movement.

The player must be able to maintain opposition while keeping
the point threatening the opponent.

Prototype the following initial controls:

- Mouse movement: intended point position
- Scroll forward: incremental extension
- Scroll backward: incremental retraction
- Left mouse button: rapid extension
- Right mouse button: rapid retraction
- Mouse modifier: hand positioning
- Separate modifier: wrist angulation
- Q/E: forearm rotation

Arm extension should remain at the achieved position when the
player releases the applicable controls.

Allow variable extension speeds and partial extensions.

Treat these bindings as provisional. Implement a configurable,
fully remappable input system.

Resolve input conflicts and document the chosen bindings.

Prioritize simultaneous weapon manipulation and footwork.

## 8. Footwork and biomechanics

Implement realistic fencing footwork with independent arm control.

Required movements:

- Advance
- Retreat
- Continuous advance
- Continuous retreat
- Variable-length steps
- Variable-speed steps
- Half steps
- Bouncing footwork
- Short lunge
- Deep lunge
- Advance-lunge
- Forward recovery
- Backward recovery
- Reprise
- Flèche
- Lateral movement
- Ducking
- Forward torso inclination
- Backward torso inclination

Initial movement controls:

- W: advance
- S: retreat
- Hold W/S: repeat individual steps
- A/D: lateral movement
- Space + directional movement: bouncing footwork
- Shift: explosive footwork modifier

Provide separate configurable inputs for lunging and flèching.

Lunge depth must be dynamically controllable during gameplay.

Prototype a suitable mechanism for independently controlling
step length, step speed and lunge depth.

Avoid requiring a long pre-attack charging animation to execute
a deep lunge.

Model:

- Individual foot placement
- Ground contact
- Center of mass
- Weight distribution
- Balance
- Momentum
- Acceleration
- Deceleration
- Leg extension
- Physical commitment
- Recovery

Characters must not slide unrealistically across the piste.

Every movement must have realistic initiation, commitment,
execution and recovery characteristics.

Prevent action spam through biomechanical constraints.

A player cannot immediately execute another full lunge while
still physically committed to the previous lunge.

After lunging:

- S initiates backward recovery.
- W initiates forward recovery.
- No recovery input allows the player to remain lunged.
- Weapon manipulation remains available.
- Remises and renewed attacks remain possible when physically
  feasible.

Do not automatically recover the player during active fencing.

Holding the lunge or flèche input must not repeatedly initiate
new attacks.

Support realistic continuation and passing during a flèche.

## 9. Athletes

Both athletes have standardized physical attributes in V1.

Support fully functional left-handed and right-handed fencing.

The player selects handedness through Settings.

Opponent handedness is randomized for each bout.

Correctly mirror:

- Stance
- Weapon arm
- Footwork
- Guard placement
- Joint constraints
- Blade interaction
- Animation
- Collision geometry

Structure athlete attributes as configurable data to support
future character creation, height, reach and physical differences.

## 10. Fatigue

Implement subtle physical fatigue.

Repeated explosive movements, prolonged arm extension and
intense blade work contribute to fatigue.

Fatigue may slightly influence:

- Point stability
- Movement explosiveness
- Arm acceleration
- Recovery duration
- Fine motor control

Allow realistic recovery during periods of reduced exertion
and between periods.

Fatigue must remain a secondary mechanic.

Do not implement a conventional stamina bar or prevent actions
using arbitrary stamina thresholds.

## 11. Camera

Implement an immersive first-person camera.

Requirements:

- Automatic, smoothly limited opponent tracking
- Physically plausible head movement
- Visible weapon arm and guard
- Visible player body when looking downward
- Subtle visible fencing mask interior
- Adjustable field of view
- Reduced camera movement accessibility setting
- Natural behavior during close-distance fencing and passing

Mouse movement must primarily control the weapon rather than
the camera.

Avoid excessive camera shake, motion blur, artificial depth
of field and visual effects that compromise distance perception.

Provide an optional mask overlay setting.

## 12. Competitive rules

Implement a separate, independently testable rules engine.

Research the current official FIE technical, organizational and
material rules applicable to individual direct-elimination épée.

Use authoritative FIE publications as the source of truth.

Record the exact rules edition and relevant article references
in docs/RULES.md.

Implement:

- Individual 15-touch bouts
- Three three-minute periods
- One-minute period breaks
- Skippable period breaks with equivalent simulated recovery
- Regulation piste dimensions and markings
- Regulation starting positions
- Entire-body valid target
- Single touches
- Double touches
- Regulation electronic scoring timing
- Regulation scoring-tip activation requirements
- Grounded guard and piste behavior
- No right of way
- Correct 14–14 double-touch handling
- Time expiration
- Priority assignment
- One-minute priority overtime
- Piste boundary rules
- Corps-à-corps
- Passing
- Non-combativity
- Annulment of touches
- Applicable yellow cards
- Applicable red cards
- Applicable black cards
- Applicable P-cards
- Correct penalty escalation and scoring

Implement a data-driven penalty registry covering the applicable
official offense table.

Distinguish automatically detectable offenses from offenses
requiring equipment systems or subjective referee judgment.

Do not invent detection for events the simulator cannot observe.

Document any unsupported rule triggers.

Do not treat simple blade intersection with a body hitbox as
a valid scoring touch.

Use physical tip activation and accurate contact timestamps.

Develop automated tests for all scoring edge cases.

## 13. Referee

Implement a referee controller governing the complete bout.

Use French referee voice commands:

- En garde !
- Prêts ?
- Allez !
- Halte !

Include subtitles and audiovisual scoring feedback.

Use a bout state machine governing:

- Initialization
- Salute
- Automatic positioning
- En garde
- Readiness
- Allez
- Active fencing
- Halt
- Referee decision
- Penalty administration
- Repositioning
- Period break
- Priority overtime
- Bout completion
- Final salute

After Halt:

- Stop the competition clock appropriately.
- Resolve any legally relevant ongoing action.
- Apply scoring and referee decisions.
- Temporarily take control of both characters.
- Naturally decelerate and recover.
- Lower and retract weapons.
- Walk to the correct restart positions.
- Assume the en garde stance.
- Resume the referee command sequence.

No teleportation or loading screens between touches.

Support correct restart positions for interruptions that do
not result in an awarded touch.

Use small, realistic timing variations between referee commands.

## 14. AI opponents

Implement six difficulty levels inspired by USA Fencing ratings:

U — Novice
E — Beginner
D — Intermediate
C — Experienced
B — Advanced
A — Highly skilled

AI must control the exact same physical simulation as the player
through the same standardized fencer command interface.

AI must never directly manipulate physical state to gain an
advantage.

AI must not access:

- Raw player input
- Future player commands
- Hidden player intentions
- Instantaneous perfect information unavailable to a human

Model perception latency, decision-making, execution errors
and realistic reaction times.

Difficulty should affect:

- Point control
- Distance judgment
- Tactical repertoire
- Footwork quality
- Reaction time
- Pattern recognition
- Timing
- Deception
- Risk assessment
- Adaptability
- Score awareness
- Unforced errors

Support opponent archetypes such as:

- Aggressive attacker
- Counterattacker
- Defensive technician
- Absence-of-blade fencer
- Distance-oriented French grip fencer
- Tactical opportunist

Higher-level AI should recognize repeated player behavior
and adapt within the bout.

Use utility AI, behavior trees, state machines or another
appropriate explainable architecture.

Do not require an LLM or external API for opponent behavior.

## 15. Main menu

Implement a polished, minimal sports-simulator menu.

Main menu:

- Start
- Practice
- Settings
- Quit

Start:

- Select opponent difficulty: U, E, D, C, B or A.
- Randomize opponent handedness, grip and compatible style.
- Begin a regulation bout.

Settings:

- Player handedness
- Grip selection
- Mouse sensitivity
- Control bindings
- Footwork configuration
- Field of view
- Mask overlay
- Camera movement
- Graphics quality
- Resolution
- Audio volume

Persist all settings locally across application restarts.

Include a pause menu and bout completion screen with results,
rematch and return-to-menu options.

## 16. Practice mode

Provide a selectable practice environment containing:

- Stationary precision targets
- Moving precision targets
- Stationary fencing mannequin
- Opponent performing predefined fencing actions
- Unscored AI sparring partner with selectable difficulty

Include optional diagnostic overlays for:

- Intended point position
- Actual point position
- Point trajectory
- Blade deformation
- Blade contact forces
- Arm extension
- Foot placement
- Balance
- Distance
- Touch activation
- Physics performance

Allow practice exercises to be reset quickly.

Use this mode as the primary physics testing environment.

## 17. Graphics and art direction

Target realistic, optimized sports graphics.

The visual reference is the dramatic atmosphere of an Olympic
épée final, with an original arena design.

Create:

- Bright cool-white overhead competition lighting
- Darkened spectator stands
- A raised illuminated competition platform
- Metallic conductive piste
- Physically based materials
- Subtle reflections
- Soft shadows
- Restrained bloom
- Realistically proportioned athletes
- White fencing uniforms with fabric detail
- Metallic mesh masks
- Detailed gloves
- Detailed guards and grips
- Flexible metallic épée blades
- Electronic scoring apparatus
- Red and green scoring lights
- Minimal broadcast-inspired HUD

Prioritize visual quality in the player's weapon arm, opponent,
piste and immediate competition environment.

Use simplified background spectators and optimized static
environment geometry.

Use baked lighting, reflection probes, level-of-detail systems
and other appropriate performance optimizations.

Avoid cartoon graphics and exaggerated stylization.

Do not reproduce protected Olympic branding, logos or an exact
existing venue.

## 18. Asset creation

Generate original assets using procedural modeling, Blender
scripts and available AI generation tools.

Use procedural geometry for objects requiring exact dimensions,
including the weapons and piste.

Use AI-generated assets where appropriate for:

- Human character meshes
- Fencing uniforms
- Equipment
- Textures
- Arena details
- Voice assets

Retain commercial usage rights and document asset provenance.

Do not purchase assets or subscribe to paid services.

When AI asset generation is unavailable, generate original
procedural substitutes and maintain a clear replacement pipeline.

Do not block gameplay development on final art assets.

Develop a functional humanoid rig with anatomically constrained
inverse kinematics.

Weapon and body animations must follow the physical simulation.
Avoid canned animations that override gameplay physics.

## 19. Audio

Implement positional audio for:

- Blade contact
- Blade sliding
- Guard contact
- Tip activation
- Footfalls
- Lunges
- Flèches
- Uniform movement
- Breathing
- Scoring apparatus
- Referee commands
- Arena ambience

Vary contact sounds based on impact speed and strength.

Use original, generated or appropriately licensed audio.

## 20. Multiplayer-ready architecture

Multiplayer is deferred until after V1.

However, design the underlying simulation to accommodate future
online competitive multiplayer from the beginning.

Requirements:

- Fixed-timestep simulation
- Standardized timestamped fencer commands
- Separation of simulation and rendering
- Separation of input devices and athlete control
- Serializable simulation state
- State snapshots
- Input history
- Reproducible seeded randomness where applicable
- Headless simulation support
- Replay recording infrastructure
- Authoritative scoring logic
- Future server-authoritative networking compatibility
- Future client prediction and reconciliation compatibility

Implement separate command producers for human input and AI.

Ensure a future remote command producer can be introduced
without rewriting the fencer simulation.

Do not assume cross-platform floating-point determinism.

Document the proposed networking strategy and its limitations.

Do not build matchmaking, account systems, production servers
or ranked multiplayer in V1.

## 21. Suggested architecture

Organize the source code into modular systems such as:

- core/
- simulation/
- simulation/biomechanics/
- simulation/weapons/
- simulation/collision/
- simulation/fatigue/
- controllers/
- input/
- ai/
- rules/
- referee/
- rendering/
- animation/
- audio/
- ui/
- practice/
- replay/
- assets/
- tools/
- tests/

Keep physical parameters in editable configuration resources.

Avoid monolithic scripts and excessive global state.

Use typed GDScript, descriptive names and documented interfaces.

## 22. Testing

Build automated headless tests where possible.

Include tests for:

- Weapon geometry
- Blade deflection
- Elastic recovery
- High-speed blade collision
- Blade sliding
- Forte versus foible leverage
- Point stabilization
- Arm extension limits
- Joint constraints
- Movement commitment
- Lunge recovery
- Prevention of action spam
- Left-handed mirroring
- Grip differences
- Fatigue and recovery
- Single and double touches
- Electronic scoring timing boundaries
- Invalid touches
- Penalty escalation
- Non-combativity
- Period transitions
- Priority overtime
- 14–14 scoring
- Automatic repositioning
- AI physical constraints
- Settings persistence
- State serialization

Provide a physics benchmark and performance diagnostics.

Never claim a test passed unless it was actually executed.

Clearly distinguish automated validation from manual playtesting.

## 23. Implementation milestones

Milestone 0 — Project foundation

- Godot project
- Documentation
- Configuration
- Input abstraction
- Fixed-timestep simulation
- Test infrastructure
- Runnable development scene

Milestone 1 — Weapon laboratory

- First-person camera
- Visible weapon arm
- Flexible épée
- Point control
- Independent extension
- Wrist manipulation
- Stationary targets
- Physical tip activation
- Diagnostic visualization

Milestone 2 — Blade interaction

- Second simulated weapon
- Blade contact
- Deflection
- Friction and sliding
- Beats
- Parries
- Opposition
- Flick mechanics
- Grip differences

Milestone 3 — Athlete biomechanics

- Full-body rig
- Footwork
- Bouncing
- Lunges
- Flèches
- Manual recovery
- Body positioning
- Fatigue
- Handedness

Milestone 4 — Complete fencing sandbox

- Two simulated fencers
- Regulation piste
- Full-body target detection
- Complete practice mode
- Basic sparring opponent

Milestone 5 — Competition engine

- Official rules
- Scoring
- Penalties
- Referee
- Automatic repositioning
- Complete 15-touch bouts

Milestone 6 — Competitive AI

- All six difficulties
- Opponent archetypes
- Tactical decision-making
- Adaptation
- Realistic perception constraints

Milestone 7 — Presentation

- Main menu
- Persistent settings
- Realistic arena
- Improved character models
- Lighting and materials
- Audio
- HUD
- Results screen

Milestone 8 — V1 stabilization

- Automated regression tests
- Performance optimization
- macOS export
- Windows export configuration
- Gameplay tuning
- Bug fixes
- Installation and launch documentation

## 24. Definition of done

V1 is complete when a player can launch the simulator, configure
their weapon and handedness, enter practice mode or select an
AI difficulty, fence a complete regulation épée bout, experience
realistic physical weapon and body interactions, receive scoring
and referee decisions, finish the bout and return to the menu.

The project must be runnable locally without external services.

All major features must be implemented and tested to the extent
possible in the available environment.

Document remaining issues, unverified performance targets,
unsupported rule triggers and assets requiring improvement.

## 25. Execution

Start now.

Inspect the environment, create the project, persist this
specification and begin Milestone 0 followed by Milestone 1.

Continue through subsequent milestones as resources permit.

Do not sacrifice simulation quality to complete milestones faster.

Prioritize the weapon physics and control system above graphics.

Maintain a runnable build and accurate progress documentation
at every stage.