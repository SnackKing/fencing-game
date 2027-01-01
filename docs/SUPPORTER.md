# Supporter Pack release guide

There is one game build per platform. All modes are free. The optional $5 USD Supporter Pack unlocks cosmetic equipment and lettering. The game handles confirmation automatically. No paid download, code entry or reinstall is needed.

## Customer experience

1. Preview a kit under **Customize Fencer**. Choose **Unlock to equip → Buy on itch.io**.
2. Sign in to itch.io in the browser and approve the ownership check. Existing owners skip checkout. New buyers pay in that same tab using that account.
3. The game checks in the background and applies the kit automatically once ownership is confirmed. The browser may show a download page after checkout. The customer can ignore it. Cosmetics stay available offline.

Buying from the **Supporter Pack** badge alone leaves the current kit unchanged. For purchases outside the game, a new computer or an interrupted check, use **Restore purchase** from that badge with the same account. Restore never opens checkout. The pack follows account ownership while saved clothing choices stay on the computer.

If verification finishes during a bout, the next desktop menu shows the result. A saved unlock stays visible on subsequent launches until dismissed. Dismissing this message leaves ownership and equipment intact. Stopping the game's ownership check does not cancel a payment in the browser.

## Store configuration

The desktop game reads the public pack URL, project ID and OAuth client ID from the `[supporter]` section in [project.godot](../project.godot). No checkout runs on startup.

- [Double Touch](https://snackking.itch.io/double-touch) is the free game. Upload the [current builds](../README.md) here, one ZIP per platform.
- [Double Touch Supporter Pack](https://snackking.itch.io/double-touch-supporter) is the paid project, ID `5835804`. The game opens its `/purchase` page and checks `/games/5835804/ownership`. Set the pack's minimum price to $5 USD in itch.io. The [ownership API](https://itch.io/docs/api/serverside) checks the whole project and accepts recognized gifts, keys and bundles too.
- The [OAuth application](https://itch.io/user/settings/oauth-apps) must belong to an account that can edit the paid project. Register `http://127.0.0.1:34567/itch/callback`. The game uses the same host and path on a free local port, as allowed by [itch.io](https://itch.io/docs/api/oauth). It requests only `game:view:ownership`. Keep private credentials out of the build.

## Before accepting payments

1. Check seller settings, the price and the pack ID in the creator dashboard. Link the two listings. The [pack needs an available upload](https://itch.io/docs/creators/getting-started). A player guide explaining automatic activation and Restore purchase is sufficient. No manual activation file is involved.
2. Test with a separate account. A [restricted listing](https://itch.io/docs/creators/access-control) and a claimed [download key](https://itch.io/docs/creators/download-keys) let you check restoring an owner without charging them. A draft cannot accept purchases. An unlisted public project is accessible by URL.
3. Verify sign-in, $5 checkout, automatic confirmation, offline relaunch and cancellation with a non-owner account once the store is ready. Test the [Windows build on Windows](WINDOWS_TEST.md). Check a fresh Mac download using the [installation guide](store/INSTALL.txt). This release uses ad hoc signing without notarization. The automated tests simulate ownership responses and cannot certify live payments.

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
