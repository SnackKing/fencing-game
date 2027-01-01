# Double Touch

A first-person fencing simulator for Godot 4.8 stable, Mobile renderer. Run `./tools/godot` here or import project.godot in Godot and press F5. The launcher checks the project-local Apple Silicon editor, GODOT (absolute executable path), then godot on PATH. On Windows use the standard Godot executable with --path . from this directory.

On first launch, confirm a local name, hand and grip in **Player Settings**. Revisit those choices with **Settings → Replay introduction**. Start with **Basic tutorial** and see the [controls guide](docs/CONTROLS.md). See [progress](docs/PROGRESS.md) for the tested scope, [testing](docs/TESTING.md) for reproducible checks and [requirements](docs/REQUIREMENTS.md) for all acceptance criteria. Solo bouts, practice and tutorials work offline. No account is required.

## Install the desktop game

Use the matching ZIPs in `build/Playtest/0.2.0-5d3ad23/` for this playtest. Each contains [START HERE.txt](docs/store/INSTALL.txt) and license notices. Keep a copy of the ZIPs and their `SHA256SUMS.txt` together when comparing results across machines.

- **Windows x64** — Choose **Extract All** on `Double-Touch-0.2.0-Windows-x64.zip`. Open the extracted folder and launch **Double Touch.exe**. Keep the WebRTC DLL next to it. This build has no Windows publisher certificate. Use the [Windows test checklist](docs/WINDOWS_TEST.md) for the first native test.
- **Mac** — Unzip `Double-Touch-0.2.0-Mac.zip` in Finder. Move **Double Touch** to Applications and open it. This build is ad hoc signed without Apple notarization. If macOS cannot verify the developer and you trust the download, follow [Apple’s app-specific instructions](https://support.apple.com/en-us/102445) under **System Settings → Privacy & Security → Open Anyway**. Stop if macOS reports damage or malware.

**Help & feedback** on the desktop main menu lets you write a report and copy it with the game version, operating system, architecture and network protocol. Review the text before you share it. The game sends nothing automatically.

## Play the local build

**On this Mac**, switch to Finder, press **Shift–Command–G**, paste `~/Projects/epee-sim/build/` and press Return. Double-click **Double Touch.app**. Finder may hide the `.app` extension. If a chat link opens a folder of files, use Finder or run this command in Terminal from any directory.

```sh
open "$HOME/Projects/epee-sim/build/Double Touch.app"
```

The unversioned ZIPs in `build/` follow the most recent export. Generated builds are excluded from Git. For a fresh clone, follow the source instructions below.

Choose **Tutorial → Basic** to learn the controls or **Advanced** to practise techniques against a partner. Each drill waits for the actual movement, contact or touch. After a pass, the next drill starts automatically. Press **T** to retry, **←** to go back or **→** to skip. **Esc → Choose a drill** takes you straight to a technique, including any of the nine parries. Skipping gives no credit. Each course saves progress locally. Choose **Resume** to return later, or try **Practice → Coach bout** for a first-to-five bout with referee tips.

The coach wears black and starts right-handed. Choose **Settings → Coach hand** to set a preferred side. **H** temporarily switches hands during partner exercises. For a high feint, threaten the mask with a partial extension, lower your point to the jacket and extend to score.

**Settings → Forearm rotation** defaults to **Automatic**. Use **Q/E** for manual control and middle-click to center the hand and resume automatic rotation. In a guided parry, set the point and hand using the two circles, then sweep at the pause. Follow the gold arrow in the upper-right image and use the green blade as your finishing angle. The image mirrors your weapon hand.

For independent practice, choose **Practice → Precision**. The point starts high. Move the mouse down to put the amber ring on the target, then hold the primary button to extend and the secondary button to retract. Withdraw at least 8 cm from the target between attempts. The amber ring shows the requested point and green shows the computed button. Tab hides the instruments. T resets the exercise. Escape opens the pause menu. For a bout choose **Solo bout → U** and wait for **Allez !** before stepping. Use W to close, F to lunge, S to recover backward or W to recover forward. No automatic recovery occurs in active fencing.

For beats and flicks choose **Practice → Blade work**. The drill shows the direction to sweep. Enable **Settings → Practice info panel** to see peak blade force and point speed in the lower left. Hold **Shift** first, then **right-drag** to move just the hand or **left-drag** to sweep the hand and point together. Release either control first. **Shift + left click** extends the arm. **Middle-click** centers the hand. In **Practice → Attack drill**, the coach extends straight toward your weapon-side shoulder. Press **H** or use the pause menu to switch the coach’s weapon hand.

**Settings → Sweep sensitivity** changes how far a linked drag travels. **Sweep speed** limits its pace. In practice, the blade diagram shows where the blades met, how long they pressed together and where contact ended. Use **Tab** to toggle the readout.

Hold **G** to flèche and keep running. Steer with **A/D** and release **G** to brake. You can still use the blade while recovering. Tap **W** or **S** twice while stepping to set a faster tempo. Tap the opposite direction to check a step. Hold **Space** and alternate **W/S** for low rebounds. See the [controls guide](docs/CONTROLS.md) for the flick setup and optional spring return.

## Customize Fencer

Open **Customize Fencer** to preview the complete collection on a rotating 3D fencer. Select any thumbnail to inspect it, then choose **Full body** to see the outfit together. Under **Socks**, you can change both socks independently of your shoes. Classic white is the default.

Every game mode is free. The $5 Supporter Pack lets you equip flag masks, guard finishes, shoes, colored socks, gloves and custom jacket lettering. Choose **Unlock to equip** and sign in to itch.io before paying. Keep the game open during checkout. It will equip your preview automatically when itch.io confirms ownership. Your gear works offline and is visible to multiplayer opponents using this build.

The desktop builds use the [Double Touch Supporter Pack](https://snackking.itch.io/double-touch-supporter) for checkout. Store availability and live payment verification are separate release steps. See the [Supporter Pack release guide](docs/SUPPORTER.md).

## Fence a friend

1. Both players need the new build (network protocol 10). Your hand and grip come from **Settings**.
2. Open **Multiplayer**, choose **Rated** (default) or **Friendly**, then click **Create lobby**. Click **Copy** and send the code privately to your opponent.
3. The other fencer copies the code and chooses **Multiplayer → Join lobby → Paste and join**. They can also enter the case-sensitive code and press Return.
4. Check the mode, both players’ rank or placement progress, and the live ping, then click **Ready** on each computer. You can cancel your vote until both are ready. Wait for **Allez !** before moving.

**Multiplayer → Ranked record** tracks rated multiplayer on this device. Complete five rated bouts to reveal your starting rank. Wins and losses count. Rematches continue the same record. Friendly bouts, practice, solo and unfinished bouts leave it unchanged.

Double Touch uses the letters **U → E → D → C → B → A**. Climb from division **V** to **I** in each letter. For example, E I advances to D V. These are game ranks inspired by [USA Fencing classifications](https://www.usafencing.org/rating-chart). The five placements and divisions are specific to this game.

Each player starts with a hidden 1,000 Elo. Against an equally rated opponent, a win during placement earns 40 points and a later win earns 20. Upsets earn more. The lobby exchanges the underlying rating and placement count. Your display name and history stay local. No rating server, global leaderboard or account recovery is involved.

Internet is the default. Neither player enters an IP address, forwards ports, creates an account or installs a separate networking tool.

| Host connection | How it works |
| --- | --- |
| **Internet** | The game looks for **Local P2P**, tries **Direct P2P**, then uses **Relay** if needed. While relayed it keeps trying for a direct path in the background. |
| **LAN** | Use the same local network. If several addresses appear, select the one for the shared network. No internet service is needed. |
| **Server** | Optional for clubs running a dedicated Double Touch server. The host enters its IPv4 address. |

The lobby and the upper right of the bout show the connection and round-trip time. Lower is better. The display turns amber at 60 ms and red at 100 ms. Each computer predicts both fencers with a fixed 8.33 ms input buffer. The host confirms contact and points. At high ping you can still see position corrections and delayed lights.

Internet play uses [Fox’s Sake Studio’s public noray prototype service](https://foxssake.github.io/netfox/latest/hosting/) to create codes and provide relay fallback. After a relay connection, the game also tries a direct WebRTC path over IPv4 or IPv6. If successful, movement and pose updates go directly between players. The relay stays available for control messages and fallback. This build uses one public relay. [Regional routing](docs/TECHNICAL_DESIGN.md#regional-routing) is available to operators with additional servers. Availability and latency can vary. A network that blocks outbound UDP can still prevent play.

Share codes only with trusted players. Internet codes omit IP addresses. Joining checks the local network using a challenge derived from the invitation. The directory sees registered endpoints and can share them with the other player for a direct connection. When looking for a WebRTC path, the game contacts Cloudflare STUN to learn the external address. WebRTC data uses DTLS. The invitation, signaling and ENet traffic can travel unencrypted, including through the relay. LAN and dedicated server codes include the listening address. Closing a lobby ends its invitation.

### Run your own server

Use the same project version and Godot 4.8 on a machine reachable by both players. From the project directory, import the project once and start the server.

```sh
./tools/godot --headless --import
./tools/godot --headless --script network/serve.gd
```

Allow UDP 28746 from the two players. One process runs one lobby at a time. The first player to create a lobby on the empty server becomes host. Stop the process with Ctrl+C when done. For a test confined to one computer, append `-- --loopback` to the server command and use `127.0.0.1` in **Server**.

## Source and packaging

Install the standard [Godot 4.8 editor](https://godotengine.org/download/archive/4.8-stable/) for a fresh checkout. Run `./tools/install-webrtc` once to download and verify the [native WebRTC extension](https://github.com/godotengine/webrtc-native/releases/tag/1.2.2-stable) for packaging and automatic direct upgrades. Source builds without it still support offline play, direct ENet and relay. Run `./tools/godot --headless --import` once to import assets, then `./tools/check` and `./tools/godot`. Use the matching official export templates for packaging. On this machine `HOME="$PWD/.tools" ./tools/package` uses a project-local template directory. With standard templates installed on another Mac run `./tools/package` directly. For the itch.io `"Play in Browser"` WebGL2 demo (`build/Double-Touch-Web.zip`), run `./tools/install-web` once to fetch and verify the single-threaded 4.8 Web templates, then `./tools/package-web`. Rebuild kit meshes with `blender -b --factory-startup --python tools/kit.py` if changing their source. Normal gameplay and builds consume the checked-in meshes.

During any solo or coach bout, the automatic mid-bout `16:9` instant replay stays uncluttered—press **R** during the replay or at any point during the post-touch walk back, **En garde !** or **Prêts ?** grace window (or press **K** after a touch in partner practice, or open **Esc**) to freeze the bout and enter the looping **Export Studio** (`Space` or the YouTube-style timeline scrubber plays/pauses and seeks to any frame; `Esc` resumes fencing). In live multiplayer, pressing **R** during the post-touch halt bookmarks (`★`) that touch without pausing the match so it is queued directly on **Results** (`[R]`) when the bout ends. After any solo, coach or multiplayer bout finishes, press **R** or choose **9:16 Highlight / TikTok & Reels** or **Touch replays** on **Results** to review every awarded touch in `16:9` widescreen, `9:16` sequential cut (`1×` first-person mask POV → hard cut to `¼×` `28°` `3/4` close-up) or `9:16` dual-POV split-screen inside one unified **Export Studio**. Click **Upload to TikTok**, **Upload to Instagram**, **Upload to YouTube** or **Save Video** in the right sidebar to render a 60 fps video with synchronized 48 kHz blade and scoring-box audio and a corner `DOUBLE TOUCH · snackking.itch.io` watermark directly to `Downloads`, copy a ready-to-paste post caption and link to the clipboard, reveal the highlighted file in Finder or Explorer, and open TikTok Studio, Instagram or YouTube upload—no OBS, system audio loopback or `ffmpeg` install required.

Desktop packaging on macOS uses Python 3, Swift, `ditto` and `codesign`. Set `application/config/version` in `project.godot` before cutting a release. The packager stages both ZIPs, verifies their contents, and writes the archives and checksums under `build/Releases/<version>/`. It also retains one previous pair of downloads in `build/Previous/`. The checks verify packaging only. Run both games on the intended hardware before publishing.

Settings and the most recent completed solo bout recording live under Godot's user data directory. The game sends no telemetry. Handedness and grip changes apply at the next start or restart. French speech uses installed system voices. Subtitles work without one.

### Store artwork

To render the Double Touch cover and alternate mask close-up with the game's models, run `./tools/godot --no-focus --windowed --resolution 756x600 --audio-driver Dummy --script tools/cover.gd` after importing the project. This requires a graphics device. It writes 630 × 500 PNGs and 2520 × 2000 masters to `build/Store/`.

The current listing covers are [the double touch](docs/store/Double-Touch-630x500.png) and [the mask close-up](docs/store/Double-Touch-Masks-630x500.png). The store kit and high-resolution masters stay in the local build directory.
