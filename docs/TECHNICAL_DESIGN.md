# Architecture

See [requirements](REQUIREMENTS.md) sections 1, 20–22. Use 240 physics ticks/s independently of display rate. Keep world coordinates in metres, Y up, player forward along negative Z. Commands carry tick, movement requests, desired point, offsets and extension. Human and AI producers are interchangeable. Render from solved joints and blade nodes. The referee owns stoppages and feeds the independent rules model.

## Private multiplayer

The optional two-player mode extends the original offline scope. See [connection setup](../README.md#fence-a-friend). An embedded or standalone `network/room.gd` instance owns both athletes, contact, the scoring box and the referee at 240 Hz. The embedded host also plays through a client socket. The second player sees the strip from the opposite end. Both use body-relative commands. Solo games create no sockets.

The ENet connection separates lobby traffic, commands and poses. A new guest invalidates earlier ready votes. Each client must confirm the current pair and load the bout before the salute clock advances. The server accepts bounded control fields for the current referee phase and increasing serials. Continuous input is sent at up to 120 Hz, with reliable messages for action edges. Stale held controls return to neutral after 0.25 s. Every command goes through the same movement and blade solvers.

Both clients receive complete poses at 60 Hz plus reliable phase changes. Half-millimetre position samples include the joints and both flexible blades. Packets carry the score, lights, clock, cues and sound events. Clients discard older frames. The protocol reads explicit numbers and length-limited text. No objects are decoded from the network. There is no client prediction, rollback or latency compensation. Input-to-display time therefore includes the round trip to the server. Use a nearby server for both players when possible. Disconnects end live bouts. Solo recordings and touch replays remain separate from network state.

## Components

core/main.gd connects the menu, settings, human producer, delayed opponent, referee, world, pose views and positional mixer. simulation/world.gd advances identical Athlete instances. The standalone lab remains available as practice/lab.tscn. AI observes queued chest, guard, tip and motion samples. The six levels use delays of 138, 87, 74, 62, 52 and 42 ticks plus decision intervals. A decaying estimate of repeated threats influences counterattacks. No player input is supplied to the policy.

replay/recorder.gd stores pairs of commands and one-second state samples with a version header in user://last_bout.epee. The last chunk is flushed at completion. Use FileAccess.get_var with object decoding disabled, then bytes_to_var on chunk bytes. These snapshots support diagnostics. They omit parts of controller memory, contact caches, RNG state and gait transitions. Full recording playback, restoration and reconciliation remain future work. The in-memory recording grows with bout time.

The balance solver runs on both athletes at the simulation rate before the target capsules are built. It supplies the trailing arm, fingers and mask landmarks. The camera uses the eye position. The renderer fits a sleeve and each trouser leg to the joint chains, deforms the jacket between the hip and shoulder axes, and uses the free-hand frame for finger flexion. Appearance selection has no effect on the solver.
