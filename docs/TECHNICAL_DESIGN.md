# Architecture

See [requirements](REQUIREMENTS.md) sections 1, 20–22. Use 240 physics ticks/s independently of display rate. Keep world coordinates in metres, Y up, player forward along negative Z. Commands carry tick, movement requests, desired point, offsets and extension. Human and AI producers are interchangeable. Render from solved joints and blade nodes. The referee owns stoppages and feeds the independent rules model.

## Private multiplayer

The optional two-player mode extends the original offline scope. See [connection setup](../README.md#fence-a-friend). An embedded or standalone `network/room.gd` instance owns both athletes, contact, the scoring box and the referee at 240 Hz. The embedded host also plays through a client socket. The second player sees the strip from the opposite end. Both use body-relative commands. Solo games create no sockets.

Internet lobbies use the [noray protocol](https://github.com/foxssake/noray#protocol). The host resolves the directory asynchronously, registers over TCP 8890 and confirms a local UDP socket with the registrar on 8809. ENet reuses that source port. The guest first spends up to 700 ms looking for the invitation on loopback and the local IPv4 network. UDP 28748 carries a random challenge and a truncated HMAC computed with the code. The authenticated reply includes the host's game port. An unanswered local connection falls back to the directory after 1.5 s. This avoids sending game traffic out through the home router when the host is already nearby.

For remote guests the directory introduces the two registered sockets. Both send probes every 80 ms from their ENet ports. The guest retries the introduction after 850 ms and requests relay endpoints after 2.4 s without a connection. Both clients then send to their assigned endpoints on the service. No router configuration or UPnP calls are involved.

Internet invitations carry a case-sensitive public ID, a separate 32-bit room value, an optional regional index and a typo check. The private registration ID stays between each client and the directory. The directory can see endpoint addresses. Direct peers also learn each other’s addresses. The game exchanges unencrypted packets and assumes trusted opponents. The optional standalone simulation server is independent of this service.

### Regional routing

This build uses one [public prototype service](https://foxssake.github.io/netfox/latest/hosting/). Running a second game client does not create an additional relay. A release operator can provision compatible [noray instances](https://github.com/foxssake/noray) with public IPv4, the same control and registration ports, reachable UDP relay ports and 21-character public IDs. Configure the same stable integer identifiers from 0 to 31 in all builds. Replace these example hostnames in the project's Godot settings before exporting.

```ini
[network]

epee/regions={
0: "east.example.org",
1: "west.example.org",
2: "europe.example.org"
}
```

Omitting index 0 retains the public prototype endpoint. A single endpoint needs no probe. With multiple sites the host probes TCP connection times in parallel for up to 1.45 s, then registers at the fastest responding site. A registration failure can fall back to another responding site before the host shares a code. Every guest uses the index from that invitation. Unknown regions cannot supply a hostname. Probe time estimates host proximity only. Test actual two-player relay latency, capacity and availability before using additional sites for a public release.

### Prediction and touch decisions

The ENet connection separates lobby traffic, commands and poses. A new guest invalidates earlier ready votes. Each client must confirm the current pair and load the bout before the salute clock advances. The server accepts bounded control fields for the current referee phase and increasing serials. Continuous input is sent at up to 120 Hz, with reliable messages for action edges. Stale held controls return to neutral after 0.25 s. Every command goes through the same movement and blade solvers.

The room measures each remote peer's round trip with sequenced echoes. Both players see the sum of the two leg estimates. The embedded host contributes zero. Each estimate uses up to five recent samples. A display without an update for 3.5 s returns to measuring. At the start of each exchange the room allows each player half their measured round trip plus two simulation ticks for input delivery, capped at 24 ticks (100 ms). It clamps incoming tick estimates to that player's allowance and the uncommitted interval. Neither side can change an already settled input.

The room keeps the last settled physical world and a separate preview. Every four ticks it rebuilds the preview from the settled state and replays pending commands to show the latest opponent movement, including any corrections. The referee advances only on settled command pairs. The 45 ms double-touch window, sound events, clock and scoring lights all use settled simulation time. A predicted hit cannot award or retract a point.

Both clients receive poses at 60 Hz plus reliable phase changes. Protocol version 2 includes half-millimetre joint and blade samples, the local fencer's acknowledged command number and the motion and elastic state needed to resume that fencer. Each client predicts its own controls at 240 Hz against a disposable copy of the other blade and the received body geometry. On a fresh frame it restores the local athlete and replays unacknowledged commands. History stops growing at 80 ticks (about 333 ms) and clears on a halt. Lag, packet loss and unexpected opponent movement can still cause visible corrections. The host decides the results even when the opponent sees a different predicted contact.

Clients discard older frames and validate fixed fields and length-limited text before applying state. No objects are decoded from the network. Disconnects end live bouts. Solo recordings and touch replays remain separate from network state.

## Components

core/main.gd connects the menu, settings, human producer, delayed opponent, referee, world, pose views and positional mixer. simulation/world.gd advances identical Athlete instances. The standalone lab remains available as practice/lab.tscn. AI observes queued chest, guard, tip and motion samples. The six levels use delays of 138, 87, 74, 62, 52 and 42 ticks plus decision intervals. A decaying estimate of repeated threats influences counterattacks. No player input is supplied to the policy.

replay/recorder.gd stores pairs of commands and one-second state samples with a version header in user://last_bout.epee. The last chunk is flushed at completion. Use FileAccess.get_var with object decoding disabled, then bytes_to_var on chunk bytes. These snapshots support diagnostics. They omit parts of controller memory, contact caches, RNG state and gait transitions. Full recording playback, restoration and reconciliation remain future work. The in-memory recording grows with bout time.

The balance solver runs on both athletes at the simulation rate before the target capsules are built. It supplies the trailing arm, fingers and mask landmarks. The camera uses the eye position. The renderer fits a sleeve and each trouser leg to the joint chains, deforms the jacket between the hip and shoulder axes, and uses the free-hand frame for finger flexion. Appearance selection has no effect on the solver.
