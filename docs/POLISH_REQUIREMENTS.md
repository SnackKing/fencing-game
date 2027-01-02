# Pre-launch polish requirements

Source: a scripted playthrough on 2027-01-01 in real `--no-focus` Metal windows (menus, both tutorials, all six practice modes, a coach bout to 5 with replays, results, touch browser and Export Studio), plus community research on r/aigamedev, r/gamedev, r/IndieDev and r/Fencing. Screenshots from that session are kept outside the repository.

Priorities:

- **P0** Blocks sharing. Likely to be clipped as "AI slop" or stop many readers from playing.
- **P1** Visible in the first ten minutes or in your video. Fix before posting if possible.
- **P2** Polish reviewers may notice. Fix soon after launch.
- **P3** Nitpicks.
- **P4** Backlog.

✅ = fixed in this pass.

## P0

1. ✅ **Blades bent into noodles at touches.** Loaded blades previously used a `sin(2π s/L)` double-clamped profile that formed S-curves, tip hooks and guard kinks, and lowering the mouse onto the torso inverted the bow downward. Replaced with a tapered FIE maraging buckling curve (`0` inflection points across `0.052–0.18 m` shortening, stiff forte, flexible foible, moment-free pinned button), fixed the upward pre-bend sign, kept post-halt withdrawal aligned until release, and oriented the rendered bell guard, socket and glove coaxially with the forte root. Verified across `1,802` simulation checks, `144 / 144` opposition parries, and live `--no-focus` Metal frames in first-person and side/9:16 replays.
2. **No human has played it yet.** Before posting, have at least one experienced épée fencer work through the TESTING.md matrix. Also have three gamers who have never fenced play for 10 minutes each without help. Note where each one gets stuck. The "is this actually fun?" and "does it feel like fencing?" criticisms cannot be answered by automated checks.
3. **Many readers may not be able to run it.** The Windows build has never run on Windows, and most Reddit players use Windows. The Mac build is ad hoc signed without notarization, so Gatekeeper warnings will look like malware to strangers. Either test on real Windows hardware, or offer only Mac plus the browser demo and say so. Verify the WebGL2 demo in Chrome, Firefox and Safari before linking it.
4. **Write an AI-use disclosure in your own words.** It should cover AI coding agents writing most of the code and docs, OpenAI image generation for `assets/fabric.png` (see DECISIONS.md), and procedural or script-authored Blender geometry for everything else. Also describe your own role in direction, review and playtesting. Reuse the same text for itch.io, any future Steam survey and the Reddit post.

## P1

5. **Controls in the first ten minutes.** Aiming, Shift with left or right drag, the wheel, Q/E, Alt and the footwork keys are dense.
   - Add a one-screen controls card, reachable from Pause and first launch.
   - Add an optional on-screen input overlay for recordings.
   - Offer a roughly 3-minute quick start before the 15 Basic and 19 Advanced drills: point control, extension, advance and retreat, lunge and recover.
6. **Record human gameplay for the post.** Make a 30–60 s clip mixing first person with the side replay, with the input overlay on. Do not use scripted AI-vs-AI footage.
7. **Public text reads as machine-written.** README.md is long and includes run-on paragraphs such as the Export Studio sentence. PROGRESS.md and TESTING.md are agent logs of test counts. If you link the repository, rewrite the README in your own voice: what the game is, how to run it, and what is unfinished. Move agent logs under `docs/dev/`. Do the same for the itch.io page and the post itself.
8. ✅ **Referee calls were illegible.** "Salut" and "Halte !" were white text on the bright gym wall. They now have a dark outline.
9. ✅ **The scoreboard said "D / AI".** It now says COACH in coach bouts and the rating name, such as INTERMEDIATE, in solo bouts. The priority label says COACH or RIVAL instead of AI.
10. **Social export takes up too much of the interface.**
    - ✅ The main Results and Pause button "9:16 Highlight / TikTok & Reels" is now "Highlight clip / Export video".
    - ✅ The in-bout prompt "[R] Clip Touch #01 · Open Replay Studio" is now "[R] Replay touch 1".
    - Still open: consider making Save Video the primary Studio action, with TikTok, Instagram and YouTube as secondary buttons. Do not lead the Reddit post with social export.
11. **Masks read as featureless black eggs.** At menu, replay and opponent distances the classic black mesh has no visible structure. Add a subtle metallic sheen and edge definition without losing the black finish. The green or red LED panel reads like a QR code at distance and should soften into a glow.

## P2

12. **Settings is one flat list of 24 rows.** Group the rows into Fencer, Controls, Replay, and Display & audio. Move fine tuning under Advanced: sweep sensitivity, sweep speed, step length and lunge depth.
13. ✅ **The Customize Fencer blade stopped at a hard edge.** The full-body preview now fades at its sides.
14. ✅ **Practice panels showed through the pause menu.** Practice now hides its HUD while paused, matching tutorials.
15. ✅ **Two menu layout problems.** The Coach bout button used a smaller font than the rest of Practice. The "Continue to Advanced after Basic" switch floated far from its label.
16. **Free sparring gives almost no touch feedback.** It shows no score or who hit. Show a light or last-touch label like the other partner drills.
17. **Known model issues.**
    - Garment intersections at the shoulders and hips in deep poses.
    - A static crowd.
    - The body-cord clip reads as a stray object at the hip.
    - The relaxed rear arm rests behind the back in side replays.
18. **The Home showcase blade reads as vertical.** Seen from behind, the foreshortened blade points straight up. Consider a three-quarter angle that shows the blade in profile, or a looping salute and en garde.

## P3

19. The default name "Another Unrated fencer" reads oddly. Consider "Fencer". The integration test references the current string.
20. "NET 10" in the menu footer is jargon. Consider "Online v10", or show it only in Multiplayer and the feedback report. The integration test checks for it on Home.
21. The High feint lesson says "Use Wheel down 2 or 3 times", which conflicts with macOS natural scrolling and with CONTROLS.md ("push the wheel forward"). "Draw a high parry" is also unclear to non-fencers.
22. The gold Supporter Pack badge is the brightest item in Customize. All gameplay is free. Make that obvious in the post and do not lead with the pack.

## P4

23. Calibrate blade rigidity and contact against a measured BF D blade, with instrumented touches.
24. Cloth simulation, crowd animation, LOD and baked lighting.
25. More detailed gym props. The current ones are flat-shaded but consistent.

## Strengths to lead with

- Every action emerges from physical simulation: no parry buttons, aim assist or scripted defenses.
- Both athletes consume identical commands.
- The referee replay already looks convincing in the side view.
- There is broad automated coverage: 1,799 simulation checks and more than 1,600 integration assertions.
- All art is procedural or script-authored except one generated fabric texture.
