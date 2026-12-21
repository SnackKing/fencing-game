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
