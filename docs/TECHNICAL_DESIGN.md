# Architecture

See [requirements](REQUIREMENTS.md) sections 1, 20–22. Use 240 physics ticks/s independently of display rate. Keep world coordinates in metres, Y up, player forward along negative Z. Commands carry tick, movement requests, desired point, offsets and extension. Human and AI producers are interchangeable. Render from solved joints and blade nodes. The referee owns stoppages and feeds the independent rules model.

Future servers should validate timestamp windows, advance both bodies and the scoring box, and send snapshots with last acknowledged input ticks. Clients can predict their weapon, rewind on disagreement and interpolate remote poses. Record commands and periodic authoritative checkpoints. Floating-point integration, AI sampling and collision ordering can diverge across builds. Replays need versioned corrections before network use. No matchmaking or servers in V1.

## Components

core/main.gd connects the menu, settings, human producer, delayed opponent, referee, world, pose views and positional mixer. simulation/world.gd advances identical Athlete instances. The standalone lab remains available as practice/lab.tscn. AI observes queued chest, guard, tip and motion samples. The six levels use delays of 138, 87, 74, 62, 52 and 42 ticks plus decision intervals. A decaying estimate of repeated threats influences counterattacks. No player input is supplied to the policy.

replay/recorder.gd stores pairs of commands and one-second state samples with a version header in user://last_bout.epee. The last chunk is flushed at completion. Use FileAccess.get_var with object decoding disabled, then bytes_to_var on chunk bytes. These snapshots support diagnostics. They omit parts of controller memory, contact caches, RNG state and gait transitions. Playback, restoration, reconciliation and transport remain future work. The in-memory recording grows with bout time.

The balance solver runs on both athletes at the simulation rate before the target capsules are built. It supplies the trailing arm, fingers and mask landmarks. The camera uses the eye position. The renderer fits a sleeve and each trouser leg to the joint chains, deforms the jacket between the hip and shoulder axes, and uses the free-hand frame for finger flexion. Appearance selection has no effect on the solver.
