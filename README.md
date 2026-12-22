# Check2027

Find the scripts in your Roblox place that the 2027 changes can break, before your players do.

| Date | What changes | What the check looks for |
|---|---|---|
| 15 Jan 2027 | [`PlayerOwnsBundleAsync` respects inventory privacy](https://devforum.roblox.com/t/5034023) | client calls that may ask about another player |
| 21 Jan 2027 | [`GetProductInfoAsync` returns `ProductId = 0` for assets and passes](https://devforum.roblox.com/t/5027794) | `.ProductId` used after such a call |
| 18 Feb 2027 | [Avatar Joint Upgrade for every R15 game](https://devforum.roblox.com/t/5011479) | writes to `C0`/`C1`, searches for `Motor6D` and `AccessoryWeld` |
| May 2027 | New rules for chat | `Player.Chatted`, `OnIncomingMessage`, phrases sent with `SendAsync` |

Dates and rules checked on 22 December 2026. Roblox can move them, so look at the linked posts.

## Use it
1. Put [`src/Check2027.lua`](src/Check2027.lua) into **ReplicatedStorage** as a ModuleScript named `Check2027`.
2. In Edit mode, run this in the Command Bar:

```lua
require(game.ReplicatedStorage.Check2027).run()
```

3. Read the Output window, then delete the module. It only reads your scripts and changes nothing.

## What it can't do
- It reads text line by line and doesn't follow values between scripts. Some lines it reports will be fine, for example a
  `C0` on your own weld.
- An empty report is not a promise. Select **StarterPlayer**, set **AvatarJointUpgrade** to Enabled in Properties and play
  your game.
- R6 avatars keep their Motor6D joints. If your game is R6 only, ignore the joint section.

Tests: put `tests/Check2027Test.server.lua` into ServerScriptService and press Play (31 checks).

## Related
Free: [roblox-rig-joints](https://github.com/chaboss-work/roblox-rig-joints), one API for old and new joints, and
[roblox-odds](https://github.com/chaboss-work/roblox-odds). Paid: [Roblox kits](https://3d-room.exz.info) with full Luau source.

MIT license. Not affiliated with Roblox.
