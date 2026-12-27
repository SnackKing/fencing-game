# Mechanics

[Requirements](REQUIREMENTS.md) sections 3–10 and 22 are normative. [Material Book, December 2026](https://static.fie.org/uploads/42/213678-NEW%20Material%20Book%20December%202026%20ang.pdf) m.14–16 sets a 0.90 m blade limit, assembled mass below 0.770 kg, triangular section, 135 mm guard gauge and 30–55 mm guard depth. Test vertical flex by clamping 700 mm from the button, applying 200 g 30 mm from the button and measuring 45–70 mm at the button. m.20 requires more than 750 g force and over 1 mm pre-travel, under 0.5 mm further travel and over 1.5 mm total. Use a 1.2 mm switch and 1.6 mm stop. See RULES.md for timing.

Prototype a reduced cantilever model with tapered flexural rigidity, transverse modes and a compliant wrist. Compare 16, 24 and 32 spans at 240 Hz. Use swept distances for collision and sample the deformed blade for display. Estimated inertia, damping, effective moving mass, friction, joint limits and fatigue require physical calibration. Validate the approximation against instrumented blades before treating it as representative of a competition weapon.

## Implemented model

The editable defaults live in simulation/parameters.gd and simulation/default.tres. Both grips use the full 0.90 m from the front of the guard to the end of the uncompressed button. For coordinate x along the blade, EI(x) = 15.9 (1 − 0.75 x / L)³ N m². Estimate lateral EI at 1.38 times vertical EI. Integrate (load − x)(readout − x) / EI with 128 midpoint samples. Normalize the unit tip-load shape and lump the 174 g blade with decreasing density plus 9 g button to compute modal mass and hand inertia. The grip reference is 65 mm behind the blade root for pistol and a fixed 115 mm for French. These estimates are independent of the regulatory limits. The hilt's remaining inertia is lumped. An assembled weight measurement is still required.

[Blaise Frères](https://blaise-freres.fr/lames-epees-maraging/) describes medium and hard maraging épées with different bend profiles. The BF D preset uses a 50 mm design target toward the stiff end of the FIE range. This is an estimate. The manufacturer page gives no numeric D-grade calibration. For the vertical test, integrate compliance from x = 0.20 m to 0.87 m with readout at 0.90 m and multiply by 1.96133 N. The result is 50.01 mm. The 45–70 mm regulatory range applies to this fixture only.

Each roll-frame component integrates one generalized oscillator with semi-implicit Euler and base/angular excitation. The estimated lateral and vertical damping ratios are 0.15 and 0.085 respectively. They reduce lateral rebound after a beat while allowing vertical tip travel in a flick. Neither ratio is a measured BF value. Arc reconstruction normalizes each of 24 segments. One integration per 1/240 s, with no rigid link chain. Static calibration is analytic quadrature, separate from the dynamic solver. Limits on velocity and displacement protect against numerical runaway. This is a first bending mode approximation. Torsion, higher vibration modes, plastically bent blades and full nonlinear buckling are unresolved.

Swept AABBs prune four-span blocks. The previous solved curve is copied before integration. Each pair uses a relative parallel test on the squared cross product, scaled by the squared lengths of both spans. Conservative advancement bounds closure along the current separating normal using the two most rapidly approaching endpoints, with 20 μm proximity tolerance and a 24-iteration cap. Separating pairs with no residual penetration do not block a later impact.

The earliest closing contact applies one bounded equal-and-opposite impulse with Coulomb-limited tangential friction (μ = 0.22). Moment arms and interpolated mode weights distribute the response between wrist and beam. Up to four sweeps project remaining penetration into wrist angle and elastic deflection, rebuilding a fixed-length curve each time. Only the first sweep applies an impact impulse so later projections do not count the same incoming velocity twice. Multiple simultaneous contacts, the rounded guard proxy and very fast grazing events can be inaccurate.

## Fast blade work

The wrist servo estimates angular demand from the change in point aim divided by the hand-to-reference distance plus the change in requested wrist angle. An 18 ms low-pass filter smooths the rate. Velocity feedback increases progressively between 1.1 and 2.8 rad/s of demand and is bounded at 5 rad/s, with an estimated gain of 1.4 N m s/rad. It feeds the same torque and speed limits for both athletes. No opponent state enters this calculation. A fast start and abrupt end excite the flexible beam. A beat transfers momentum through the swept contact solver.

The button direction comes from the last free span before the contact constraint is applied. On a bent blade it can point into a surface while the hilt points away. Project the normal indentation onto this direction and cap the result by the larger of lost guard-to-button reach and displacement from the supported point along the final span. This allows elastic motion to press the switch and limits grazing contact where neither displacement is available. The same preload, dwell and grounding rules apply to every body touch.

## Point pressure

Sweep the 4 mm radius button from its last solved position to the unconstrained tip against the current anatomical capsules. Store the first contact in capsule coordinates. The point follows the moving surface until the fencer withdraws or clears the target. Only axial loading can operate the switch. Blade contact or a grounded point cannot score on its own. Linear interpolation estimates the instant of circuit closure at 240 Hz. A 5.8 N preload and 1550 N/m spring against 1500 N/m tissue give a 7.66 N switch load.

Once the guard moves closer than the straight reach, fit a bow between guard and contact. Span tangent angles follow an antisymmetric sine distribution. Bisection selects the amplitude that gives the required chord while preserving 0.90 m of blade along the curve. A near-axial hit bends in the rolled blade frame. On oblique hits the transverse reaction directs the bow away from the body. A blade impact can turn a loaded bow about its chord. The renderer uses the solved spans, with shared cross-sections and a button aligned to the final span.

At 0.18 m of lost reach, stop further extension and correct closing motion along the piste. The feet plant and the fencer can retract or retreat. A 0.5 mm release margin prevents tremor from starting a fresh step. The shortening limit, slip thresholds and cloth friction are tuning estimates. This model supports a single tip contact per weapon. Moving capsules are sampled once per tick, and simultaneous contacts with other limbs or the side of the blade can still be inaccurate. Fabric, button and blade response under load need physical calibration.

## Footwork

Foot paths preserve stance endpoints and use smooth weight shifts, two-link reach limits and a bounded pelvis height. This is a kinematic approximation with estimated center of mass, without dynamic ground-reaction forces or full joint torque limits. Head and foot targets are simplified. Test with measured foot tracks, grip rotation and instrumented blade contacts before tuning for competition.

Flèche travel interpolates center position with cubic Hermite curves across the crossover, run and braking step. Nominal durations are 0.225, 0.180 and 0.220 s. The first two plants carry 3.8 and 3.5 m/s of forward velocity. Tick rounding, fatigue and the distance from an advancing rear foot affect duration. A second same-direction press during a step rescales the remaining motion without moving either foot instantaneously, then requests one further stride. For a 0.36 m step, the second stride ranges from 0.19 to 0.32 s with the timing of the second press. All these timings are gameplay estimates.

## Weapon arm and starting guard

For normalized extension e, the neutral palm is 0.30 + 0.39e m forward and 0.26 − 0.16e m below the shoulder before hand offsets, recoil, attack compensation and the arm length limit. At e = 0.40 the hand is 0.456 m forward and 0.196 m down. Both athletes use the same geometry and elbow solver. The guard command requests a point on the 1.56 m forward reference plane at a height of 1.65 m. Aim stays independent of extension.

The estimated extension controller requests 26 times the remaining fraction per second, capped by the command. Human buttons request up to 4.10 s⁻¹ and wheel adjustments 1.28 s⁻¹. Each wheel increment is 0.085 of full travel. Both athletes share the 24 s⁻² acceleration limit before fatigue. The joint stops at zero and full extension absorb residual motion immediately. Blade support can still arrest forward travel sooner.

## Extending in opposition and fast first contact

With the hand set laterally, allocate the remaining arm reach to the vertical and forward components of the command before applying recoil. Blend into this constraint over the first 0.04 m of lateral placement. Both arms retain the same length limit.

Estimate pressure near the guard using each weapon’s own transverse steel impulses, filtered over 0.040 s. Weight the force by (1 − s)², where s is the fractional contact distance from the guard. A bell hit alone cannot establish this load. The estimate builds at low extension rates and can be sustained by continued pressure during extension. During a forward stroke, interpolate wrist bracing from 0.35 to 2.0 N of filtered force. At maximum bracing the extra angular damping is 2.0 N m s/rad. Reduce rate feed-forward away from pressure by up to 90% and along the tangent by up to 85%. Preserve the requested point, direct spring drive and physical torque bounds. No contact force is applied across a gap.

For a fast first impact on a body, integrate a linear ramp of transverse reaction over the part of the tick following swept contact. Blend from quasi-static support to the ramp between 0.8 and 2.4 m/s of normal closing speed. The tip switch, axial travel, physical blade length and stiffness are unchanged. These response values and pressure thresholds are estimates for playtesting.
