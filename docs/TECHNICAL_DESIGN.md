# Architecture

See [requirements](REQUIREMENTS.md) sections 1, 20–22. Use 240 physics ticks/s independently of display rate. Keep world coordinates in metres, Y up, player forward along negative Z. Commands carry tick, movement requests, desired point, offsets and extension. Human and AI producers are interchangeable. Render from solved joints and blade nodes. The referee owns stoppages and feeds the independent rules model.

## Appearance

The fitting room displays the game’s athlete in a separate 3D viewport. A second viewport renders one thumbnail sheet on category, page or search changes. Saved appearance stays separate from the editable preview. Buying or restoring starts a temporary itch.io OAuth session. Only a positive ownership result for the configured paid project unlocks the pack. A local marker caches the decision for offline use. The release workflow and limits of this offline model are in [Supporter Pack](SUPPORTER.md).

CREATE and JOIN carry a fixed 41-byte appearance record. LOBBY carries one per seat. Four byte-sized IDs identify the mask, guard, shoes and glove. Two byte lengths describe up to 32 UTF-8 surname bytes and three ASCII country letters. The room and clients validate the catalog bounds, lettering and padding. Departing guests clear their appearance. Players only exchange catalog choices and the text they opt to display. No unlock file or purchase data travels over the network. Equipment is drawn locally and adds no bytes to inputs or checkpoints. The referee, physical equipment and hit volumes are unchanged.

On disk, the upper four bits of the glove byte in `kit-v1.dat` store the sock color. Existing saves have zero there and load with white socks. The original NET 10 packets keep those bits clear. A client with colored socks sends a separate reliable SOCKS message with its color ID after CREATE or JOIN. The room accepts one choice per seat before Ready and sends both IDs after LOBBY when either is nonzero. The ordered channel delivers the colors before START. Older clients and rooms ignore the optional message and use white.

## Private multiplayer

The optional two-player mode extends the original offline scope. See [connection setup](../README.md#fence-a-friend). An embedded or standalone `network/room.gd` instance owns both athletes, contact, the scoring box and the referee at 240 Hz. The embedded host also plays through a client socket. The second player sees the strip from the opposite end. Both use body-relative commands. Solo games create no sockets.

Internet lobbies use the [noray protocol](https://github.com/foxssake/noray#protocol). The host resolves the directory asynchronously, registers over TCP 8890 and confirms a local UDP socket with the registrar on 8809. ENet reuses that source port. The guest first spends up to 700 ms looking for the invitation on loopback and the local IPv4 network. UDP 28748 carries a random challenge and a truncated HMAC computed with the code. The authenticated reply includes the host's game port. An unanswered local connection falls back to the directory after 1.5 s. This avoids sending game traffic out through the home router when the host is already nearby.

For remote guests the directory introduces the two registered sockets. Both send probes every 80 ms from their ENet ports. The guest retries the introduction after 850 ms and requests relay endpoints after 2.4 s without a connection. Both clients then send to their assigned endpoints on the service. No router configuration or UPnP calls are involved.

Internet invitations carry a case-sensitive public ID, a separate 32-bit room value, an optional regional index and a typo check. The private registration ID stays between each client and the directory. The directory can see endpoint addresses. Direct peers also learn each other’s addresses. ENet packets and the signaling exchange are unencrypted. Play with trusted opponents. The optional standalone simulation server is independent of this service.

### Upgrading a relayed game

After the relay admits both seats, the host uses the existing reliable control channel to negotiate a native WebRTC data channel. ICE tries UDP candidates on public IPv4 and global IPv6 using Cloudflare STUN. The initial noray connection still needs IPv4. The extension is bundled in both downloads. When running from source without it, the existing ENet connection continues to work.

An unordered channel with no retransmits carries inputs, poses and pings after a successful echo. WebRTC uses DTLS. Ready votes, loading, reliable action copies and phase changes still travel over ENet. A closed or congested channel falls back to ENet. Echoes run every 100 ms and expire after 450 ms. While inactive, the host retries negotiation at 15 s intervals. A change of route clears the ping history. The relay must remain reachable. No TURN subscription or additional rendezvous service is required.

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

The ENet connection separates lobby traffic, commands and poses. A new guest invalidates earlier ready votes. Each client must confirm the current pair and load the bout before the salute clock advances. The server accepts bounded control fields for the current referee phase and increasing serials. During fencing, both seats stamp inputs two ticks (8.33 ms) ahead. At 120 Hz each bundle repeats the latest six 240 Hz samples, oldest first. One-shot actions also trigger an immediate reliable copy. Serial numbers discard duplicates. Stale held controls return to neutral after 0.25 s. Every command goes through the same movement and blade solvers.

The room measures each remote peer's round trip with sequenced echoes. Both players see the sum of the two leg estimates. The embedded host contributes zero. Each estimate uses up to five recent samples. A display without an update for 3.5 s returns to measuring. At the start of each exchange the room allows each player half their measured round trip plus two simulation ticks for input delivery, capped at 24 ticks (100 ms). It clamps incoming tick estimates to that player's allowance and the uncommitted interval. Neither side can change an already settled input.

The room runs the physical world and referee once per settled command pair. The 45 ms double-touch window, sounds, clock and scoring lights use this settled time. A predicted contact cannot award or retract a point. Fencers retain their ordinary attack timing. Corrections never add a pause or skip a tick in the referee's simulation.

Protocol 4 sends settled checkpoints at 60 Hz plus reliable phase changes. Each checkpoint carries the acknowledgement, both athletes' joints, blade nodes, motion and elastic state, held commands and pending opponent changes by tick. FastLZ compression is used when it saves space. Both clients restore that checkpoint and replay both athletes through the same 240 Hz body and blade solvers. The remote side repeats held controls between known changes. The client consumes one-shot actions once. Prediction stops at 80 ticks (333 ms) beyond settlement and clears on halt. The host resolves disagreements, including floating-point differences.

Clients estimate the room tick from the frame number and half the measured round trip. Small clock errors adjust the estimate by one tick per eight ticks at most. A phase change or an error over 12 ticks resets the estimate. When shifting backward, outstanding input timestamps move together. The display smooths only the change in the opponent's predicted pose at a matching tick. Joint and blade offsets decay with a 29 ms time constant and are bounded at 45 and 35 mm respectively. Large hip jumps over 120 mm reset the filter. Local control, physical contact and scoring never read the filtered pose.

Clients discard older frames and validate fixed fields and length-limited text before applying state. No objects are decoded from the network. Disconnects end live bouts. Solo recordings and touch replays remain separate from network state.

## Components

core/main.gd connects the menu, settings, human producer, delayed opponent, referee, world, pose views and positional mixer. simulation/world.gd advances identical Athlete instances. The standalone lab remains available as practice/lab.tscn. AI observes queued chest, guard, tip and motion samples. The six levels use delays of 138, 87, 74, 62, 52 and 42 ticks plus decision intervals. A decaying estimate of repeated threats influences counterattacks. No player input is supplied to the policy.

replay/recorder.gd stores pairs of commands and one-second state samples with a version header in user://last_bout.epee. The last chunk is flushed at completion. Use FileAccess.get_var with object decoding disabled, then bytes_to_var on chunk bytes. These snapshots support diagnostics. They omit parts of controller memory, contact caches, RNG state and gait transitions. Full recording playback, restoration and reconciliation remain future work. The in-memory recording grows with bout time.

The balance solver runs on both athletes at the simulation rate before the target capsules are built. It supplies the trailing arm, fingers and mask landmarks. The camera uses the eye position. The renderer fits sleeves to the jacket's actual armhole edges and normals. Cubic surfaces round the shoulders and blend the two halves of the breeches into the thighs. The jacket hem follows the pelvis while the chest twists and breathes. The free-hand frame controls finger flexion. Appearance selection has no effect on the solver.
