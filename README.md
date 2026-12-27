# Project Épée

A first-person fencing simulator for Godot 4.8 stable, Mobile renderer. Run `./tools/godot` here or import project.godot in Godot and press F5. The launcher checks the project-local Apple Silicon editor, GODOT (absolute executable path), then godot on PATH. On Windows use the standard Godot executable with --path . from this directory.

Start with **Tutorial → Basic** and see the [controls guide](docs/CONTROLS.md). See [progress](docs/PROGRESS.md) for the tested scope, [testing](docs/TESTING.md) for reproducible checks and [requirements](docs/REQUIREMENTS.md) for all acceptance criteria. Solo bouts, practice and tutorials work offline. No account is required.

## Play the local build

**On this Mac**, switch to Finder, press **Shift–Command–G**, paste `~/Projects/epee-sim/build/` and press Return. Double-click **Project Epee.app**. Finder may hide the `.app` extension. If a chat link opens a folder of files, use Finder or run this command in Terminal from any directory.

```sh
open "$HOME/Projects/epee-sim/build/Project Epee.app"
```

For a second computer, share the matching **build/Project-Epee-Mac.zip** or **build/Project-Epee-Windows.zip** and extract it there. The Mac app is ad hoc signed and has not been notarized. Windows users run Project Epee.exe. The Windows build has only been cross-exported. Builds are excluded from Git. For a fresh clone, follow the source instructions below.

Choose **Tutorial → Basic** to learn the controls or **Advanced** to practise techniques against a partner. Each drill waits for the actual movement, contact or touch. After a pass, the next drill starts automatically. Press **T** to retry, **←** to go back or **→** to skip. **Esc → Choose a drill** takes you straight to a technique, including any of the nine parries. Skipping gives no credit. Progress lasts for the current course.

The coach wears black and starts right-handed. Choose **Settings → Coach hand** to set a preferred side. **H** temporarily switches hands during partner exercises. For a high feint, threaten the mask with a partial extension, lower your point to the jacket and extend to score.

**Settings → Forearm rotation** defaults to **Automatic**. Use **Q/E** for manual control and middle-click to center the hand and resume automatic rotation. In a guided parry, set the point and hand using the two circles, then sweep at the pause. Follow the gold arrow in the upper-right image and use the green blade as your finishing angle. The image mirrors your weapon hand.

For independent practice, choose **Practice → Precision**. The point starts high. Move the mouse down to put the amber ring on the target, then hold the primary button to extend and the secondary button to retract. Withdraw at least 8 cm from the target between attempts. The amber ring shows the requested point and green shows the computed button. Tab hides the instruments. T resets the exercise. Escape opens the pause menu. For a bout choose **Start → U** and wait for **Allez !** before stepping. Use W to close, F to lunge, S to recover backward or W to recover forward. No automatic recovery occurs in active fencing.

For beats and flicks choose **Practice → Blade work**. The drill shows the direction to sweep. Enable **Settings → Practice info panel** to see peak blade force and point speed in the lower left. Hold **Shift** first, then **right-drag** to move just the hand or **left-drag** to sweep the hand and point together. Release either control first. **Shift + left click** extends the arm. **Middle-click** centers the hand. In **Practice → Attack drill**, the coach extends straight toward your weapon-side shoulder. Press **H** or use the pause menu to switch the coach’s weapon hand.

**Settings → Sweep sensitivity** changes how far a linked drag travels. **Sweep speed** limits its pace. In practice, the blade diagram shows where the blades met, how long they pressed together and where contact ended. Use **Tab** to toggle the readout.

Tap **G** for a flèche, or tap **W** or **S** twice while stepping to set a faster tempo. Tap the opposite direction to check a step. Hold **Space** and alternate **W/S** for low rebounds. See the [controls guide](docs/CONTROLS.md) for the flick setup and optional spring return.

## Fence a friend

1. Use the same game version. Your hand and grip come from **Settings**.
2. Open **Multiplayer → Create lobby**. Click **Copy** and send the code privately to your opponent.
3. The other fencer copies the code and chooses **Multiplayer → Join lobby → Paste and join**. They can also enter the case-sensitive code and press Return.
4. Check the fencers and the live ping, then click **Ready** on each computer. You can cancel your vote until both are ready. Wait for **Allez !** before moving.

Internet is the default. Neither player enters an IP address, forwards ports, creates an account or installs a separate networking tool.

| Host connection | How it works |
| --- | --- |
| **Internet** | The game checks for **Local P2P** on a shared network, tries **Direct P2P** across the internet, then uses **Relay** if needed. |
| **LAN** | Use the same local network. If several addresses appear, select the one for the shared network. No internet service is needed. |
| **Server** | Optional for clubs running a dedicated Project Épée server. The host enters its IPv4 address. |

The lobby and the upper right of the bout show the connection and round-trip time. Lower is better. The display turns amber at 60 ms and red at 100 ms. Your own blade and footwork respond locally while the host confirms contact and points. At high ping you can still see position corrections and delayed lights.

Internet play uses [Fox’s Sake Studio’s public noray prototype service](https://foxssake.github.io/netfox/latest/hosting/) to create codes and provide relay fallback. Direct play sends game packets between players. Only one public service is configured in this build. [Regional routing](docs/TECHNICAL_DESIGN.md#regional-routing) is available to operators with additional servers. Availability and latency can vary. A network that blocks outbound UDP can still prevent play.

Share codes only with trusted players. Internet codes omit IP addresses. Joining checks the local network using a challenge derived from the invitation. The directory sees registered endpoints and can share them with the other player for a direct connection. Relayed game packets pass through that service. Traffic is unencrypted. LAN and dedicated server codes include the listening address. Closing a lobby ends its invitation.

### Run your own server

Use the same project version and Godot 4.8 on a machine reachable by both players. From the project directory, import the project once and start the server.

```sh
./tools/godot --headless --import
./tools/godot --headless --script network/serve.gd
```

Allow UDP 28746 from the two players. One process runs one lobby at a time. The first player to create a lobby on the empty server becomes host. Stop the process with Ctrl+C when done. For a test confined to one computer, append `-- --loopback` to the server command and use `127.0.0.1` in **Server**.

## Source and packaging

Install the standard [Godot 4.8 editor](https://godotengine.org/download/archive/4.8-stable/) for a fresh checkout. Run `./tools/godot --headless --import` once to import Blender exports, then `./tools/check` and `./tools/godot`. Use the matching official export templates for packaging. On this machine `HOME="$PWD/.tools" ./tools/package` uses a project-local template directory. With standard templates installed on another Mac run `./tools/package` directly. Rebuild kit meshes with `blender -b --factory-startup --python tools/kit.py` if changing their source. Normal gameplay and builds consume the checked-in meshes.

Settings and the most recent completed solo bout recording live under Godot's user data directory. The game sends no telemetry. Handedness and grip changes apply at the next start or restart. French speech uses installed system voices. Subtitles work without one.
