# Bell and Court silhouettes

R3-Boss · A05 · A09 · A14 · Plates 05, 06 and 10

The two stock rigs use Godot primitives and joined rigid parts. The actor root stays at the combat anchor. All visual motion is downstream of the snapshot and the existing resolution events. The projection changes no collision, sweep, timer, hazard, policy, damage, vulnerability, Relay or replay behavior.

## Reading Grid Junction

The repeated brass hoops and matching waist tabs count phases. A red casing with one broad waist leaves room to see the hanging striker. The bail on the crown rises while a hold can still finish, including an existing hold with progress. It drops when the channel closes. The presenter consults the HUD’s existing `relay_in_time` decision. The channel acts at the Bell pad. No new interaction lives on the bail.

Watch a real phase-two interruption at ticks 5477, 5492, 5506 and 5507 on the Civic journey for seed 20261212. The last two frames distinguish a channel about to finish from a completed interruption. The Bell must never play a confirmed slam for cancellation. Test the last legal start and the following tick separately. The dashed eye is clear of the Bell pulse alone.

## Reading Authority Court

The commissioner stands in front of a raised beam. The camera pan hangs on the player’s right as viewed at the street camera. The folded petition hangs on the left. Four raised marks over the incoming pan disappear one per quarter-second. The lower pan predicts the announced policy even on the first damage block. Actual sensing and pursuit continue to use the active policy until the simulation switches it.

Two ivory shutters frame the central diamond. A narrow chevron announces a charge, broad wings a volley and upright bars a disk. Reduced motion holds the relevant pose throughout the warning. The six phase lamps, vulnerability shutters and readable policy timing remain independent of hue. The emitter has no Camera or reward state.

Review a charge at 6956, Safety at 7514 and 7574, and Liberties at 7874 and 7934. Use enlarged captions too. Check the active pan, countdown marks, Courier and actual attack endpoints against every label. A new label layout needs separate on-screen verification.

## Recipe and checks

The editable sources are [daemon_view.gd](../../lab/encounter/daemon_view.gd) and [moderate_view.gd](../../lab/encounter/moderate_view.gd). They use original generated geometry and materials. No plate pixels, imported models, recordings or third-party surfaces enter the rigs. The low-strength material tint keeps brass, ivory and cloth distinct against the unlit side of the street. The Courier retains its enemy stencil.

| Stock asset | Triangles | Projection check |
|---|---:|---|
| Bell | 1,380 | Twenty-two radial intervals and four cross-section edges per hoop leave room for the stepped shell, striker and seals |
| Commissioner and scales | 2,100 | 31 surfaces including forecast and policy parts, 2,148 triangles with Creator trim |

[Boss projection](../../tests/seam/r3_boss.gd) measures visible vertices along camera-right and camera-up at 45° using the same yaw as the street. These orthogonal dimensions in metres are independent of perspective magnification. Ground-to-top height includes props and hover. The test samples both side bearings of a phase-one windup, not every possible target, body or HUD overlap. [Commissioner](../../tests/moderate/commissioner.gd) covers the central charge path, policy marks and silhouette stencil. [Bell](../../tests/daemon/view.gd) and [Court](../../tests/moderate/view.gd) cover real kernel recoveries. [Creator preview](../../tests/sdk/actor_preview.gd) checks seekability and the standalone pan insert.

Independent player predictions, device checks and performance qualification stay open.
