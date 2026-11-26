# FF7 Rebirth Camera Motion Blur — descriptor diagnostics

This is a diagnostic build for ReShade 6.8.0 / Direct3D 12.

It identifies Rebirth's `VelocityFlattenMain` compute shader and records:

- Every root-signature descriptor-table range (descriptor type, HLSL register, register space, table offset, and count).
- Descriptor-table handles bound to the compute stage.
- Constant-buffer descriptor writes, including the table handle, descriptor offset, buffer handle, byte offset, and byte size.
- Which descriptor-table ranges for `b0` and `b1` are bound when the flatten pass dispatches.

**Important:** this build is diagnostic only. It does not replace the game's flatten shader and does not modify the game's descriptor tables. The native game pass is allowed to run normally. This avoids corrupting descriptor tables while we establish the exact layout and binding behavior.

## Build

Use the included GitHub Actions workflow (Actions → Build FF7 Rebirth Camera Motion Blur → Run workflow). It fetches the ReShade `v6.8.0` source/submodules and DXC, then builds the `.addon` artifact.

Alternatively, use `build.ps1` from a Visual Studio Developer PowerShell with CMake, Python 3, and DXC available. Set `RESHADE_ROOT` to a ReShade v6.8.0 source checkout with submodules.

## Install / test

1. Install the resulting `FF7RebirthCameraMotionBlur.addon` in the ReShade add-on folder for FF7 Rebirth.
2. Launch the game and let it run until the `VelocityFlattenMain` pass has dispatched several times (a minute in gameplay is plenty).
3. Close the game.
4. Send `FF7RebirthCameraMotionBlur.log` from beside the `.addon`.

The useful log lines begin with `velocity flatten compute shader`, `table parameter`, `descriptor CBV write`, and `b0 is in a descriptor table`.

Do not enable any other experimental replacement build at the same time.
