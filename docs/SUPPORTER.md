# Supporter Pack release guide

There is one game build per platform. All modes are free. The optional $5 USD Supporter Pack unlocks cosmetic equipment and lettering. The game handles confirmation automatically. No paid download, code entry or reinstall is needed.

## Customer experience

1. Preview a kit under **Customize Fencer**. Choose **Unlock to equip → Buy on itch.io**.
2. Sign in to itch.io in the browser and approve the ownership check. Existing owners skip checkout. New buyers pay in that same tab using that account.
3. The game checks in the background and applies the kit automatically once ownership is confirmed. The browser may show a download page after checkout. The customer can ignore it. Cosmetics stay available offline.

Buying from the **Supporter Pack** badge alone leaves the current kit unchanged. For purchases outside the game, a new computer or an interrupted check, use **Restore purchase** from that badge with the same account. Restore never opens checkout. The pack follows account ownership while saved clothing choices stay on the computer.

## Creator setup before release

The default build is preview-only. No checkout runs on startup. Complete these steps once before building the public downloads.

1. Create the free **Double Touch** listing and a distinct paid **Double Touch Supporter Pack** listing under the same itch.io account. Configure seller payments. Use a $5 USD minimum on the **pack**. A donation to the base game is separate. The [ownership API](https://itch.io/docs/api/serverside) reports ownership of an entire project, so an individually priced file within the free project cannot serve as the pack entitlement.
2. On the pack page, link the free game, describe the cosmetic content, explain the signed-in account requirement and direct existing players to the in-game purchase button. Provide the same game ZIPs there for first-time installers if needed. Do not distribute the old activation file. Consider the effect of gifts, download keys, discounts and bundles. The game accepts all ownership that itch.io recognizes for the pack.
3. Register a [desktop OAuth application](https://itch.io/docs/api/oauth) with an account that can edit the paid project. Set the callback to `http://127.0.0.1:34567/itch/callback`. itch.io allows the local port to vary. The game requests only `game:view:ownership`. No developer API key, client secret, separate payment service or hosted verification server is needed.
4. Set the following public values in `project.godot` using the **paid** project's page URL and matching numeric project ID, plus the OAuth application client ID. Replace all three example values. Keep the URL free of query strings, access keys and the purchase suffix.

```ini
[supporter]
pack_url="https://yourname.itch.io/double-touch-supporter"
pack_id=123456
client_id="public-client-id"
```

5. Run the [packaging steps](../README.md) with the updated settings. Use `build/Double-Touch-Mac.zip` for Apple Silicon and `build/Double-Touch-Windows.zip` for Windows x64. The current ad hoc Mac signature is for local testing. Plan signing and notarization before public distribution.
6. Verify the pack ID and checkout address against the same real listing before accepting purchases. Test with a separate, non-owner account. Confirm the consent screen, $5 checkout, automatic confirmation and offline relaunch. Check that restoring an owner skips payment, an unrelated account remains locked and a rejected payment never grants access. Verify on both desktop platforms. The local test suite cannot confirm store configuration or live payments.

## How ownership works

The in-game button opens the system browser for [authorization code sign-in with PKCE](https://itch.io/docs/api/oauth). The client listens temporarily on local IPv4 loopback, checks the matching state and exchanges the one-use code directly with itch.io over HTTPS. A positive result for the expected product at `GET /games/GAME_ID/ownership` unlocks it. A negative first result in a purchase flow sends the same browser tab to the pack checkout. The game polls for ownership for up to 30 minutes and expedites a check on returning to the game. Temporary outages back off automatically. See [itch.io's buying guide](https://itch.io/docs/creators/how-buying-works).

Sign-in must precede payment for an automatic match. A guest payment, a different browser account or quitting before confirmation can require linking the purchase to the correct itch.io account and using **Restore purchase**. A purchase made independently on the store cannot automatically identify a particular running installation.

The client discards the access token after confirmation, cancellation, timeout or exit. It saves an offline marker in `user://supporter-v2.dat` and the equipped appearance in `user://kit-v1.dat`. Offline access is per local profile. This is a convenience cache with no server enforcement or automatic refund revocation. The game still honours already activated pre-release profiles. It never searches Downloads. Only catalog choices and optional jacket text go to multiplayer opponents. See [the protocol](TECHNICAL_DESIGN.md#appearance).

## Design references and asset regeneration

The four original fencing shoe silhouettes use different upper shapes and panel layouts. Each has two colourways. The default Club shoe remains available. Reference points include drag protection and low-profile uppers, offset lacing, a reinforced toe, a deeper heel cup and breathable mesh. The in-game designs use original names and graphics. See [ARTOS on fencing shoes](https://artos-fencing.com/nike-in-fencing/), [the Leon Paul comparison](https://www.leonpaul.com/blog/which-is-the-best-fencing-shoe-for-you-a-comparison-between-the-hi-tec-x-leon-paul-london-razor-and-the-nike-ballestra-fencing-shoes/), [Azza's design notes](https://www.azzafencing.com/blogs/news/azza-fencing-science) and [Leon Paul's mesh upper](https://www.leonpaul.com/lightning-fencing-shoes.html).

The checked-in atlas and country table come from [flag-icons 7.3.2](https://github.com/lipis/flag-icons/tree/v7.3.2) under the [MIT license](../assets/flags-LICENSE.txt). Both release archives include the attribution. Only maintainers regenerating the atlas need Node and the following packages. Run these commands from the repository root.

```sh
mkdir -p .tools/flag-bake
npm pack flag-icons@7.3.2 --pack-destination .tools/flag-bake
tar -xzf .tools/flag-bake/flag-icons-7.3.2.tgz -C .tools/flag-bake package/country.json package/flags/4x3 package/LICENSE
npm install --prefix .tools/flag-bake --ignore-scripts --no-audit --no-fund @resvg/resvg-js@2.6.2 pngjs@7.0.0
node tools/bake-flags.cjs
./tools/godot --headless --import
```

Keep the index of every existing option stable. The on-disk and multiplayer formats use one byte per equipment slot. Extending the collection beyond 256 entries in any slot will require a format change.
