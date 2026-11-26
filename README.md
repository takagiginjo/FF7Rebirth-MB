# FF7 Rebirth — Camera Motion Blur add-on

A ReShade add-on for the Windows/DX12 version of Final Fantasy VII Rebirth.
It replaces the game's `VelocityFlattenMain` compute dispatch with the supplied
HLSL implementation, then leaves the game's later blur passes in place.

## Build

### GitHub Actions (easiest)

1. Create a GitHub repository and upload the contents of this folder.
2. Open **Actions** → **Build FF7 Rebirth Camera Motion Blur**.
3. Run the workflow (`workflow_dispatch`).
4. Download the `FF7Rebirth-CameraMotionBlur` artifact. It contains
   `FF7RebirthCameraMotionBlur.addon`.

The workflow uses the ReShade **v6.8.0** source headers and matching Dear ImGui
submodule, and downloads the current Windows x64 DirectX Shader Compiler (DXC).
The ReShade SDK version is pinned to match the ReShade 6.8.0 installation used
for development. Rebuild against the matching SDK if you change ReShade versions.

### Local Windows build

Requirements: Visual Studio 2022 C++ tools, CMake 3.24+, Python 3, DXC x64,
and a ReShade v6.8.0 source checkout cloned with submodules.

Run from an x64 Visual Studio Developer PowerShell:

```powershell
.\build.ps1 -ReshadeRoot 'C:\src\reshade' -DxcPath 'C:\tools\dxc\bin\x64\dxc.exe' -Configuration Release
```

The build compiles `flatten.hlsl` as `cs_6_0` DXIL, converts that bytecode into
a generated `flatten.h` header, and builds the add-on.

## Install

1. Ensure ReShade 6.8.0 is installed for the game's Direct3D 12 renderer and
   that add-on loading is enabled in the ReShade installer/settings.
2. Copy `FF7RebirthCameraMotionBlur.addon` next to the ReShade DLL (or into the
   configured add-on search directory).
3. Keep the game's own Motion Blur option enabled. This add-on changes the
   velocity data consumed by the game's native blur passes; it does not replace
   the later blur filter.
4. Launch the game and open the ReShade overlay. The **Camera Blur** overlay
   contains the settings.

A log named `FF7RebirthCameraMotionBlur.log` is written beside the add-on.
If the replacement cannot be made, the add-on is designed to let the game's
original flatten dispatch run instead. The log records why.

## Important status

This is a **buildable source project**, not a claim that the shader takeover has
been validated in a live game session. A successful CI build only establishes
that DXC and MSVC accepted the shader and C++ source. Runtime validation still
needs the add-on log from Rebirth. In particular, check that it reports
`first flatten pass taken over` and that the `replaced` count increases.

The code was also adjusted to use a recursive mutex because ReShade command-list
operations issued from inside an event callback can synchronously trigger nested
callbacks (for example, binding the replacement pipeline and dispatching it).
