# FF7 Rebirth Forced Velocity v1.2

Diagnostic only, not a playable motion blur release. Build with the included GitHub Actions workflow or build.ps1, same as v1.1. Replace the old add-on; do not load both. Keep the game motion blur enabled. Open Camera Blur in ReShade and toggle Enabled to compare fixed horizontal velocity versus native behavior. The other settings are intentionally hidden. Test standing still and moving the camera. Send the log and describe the result.

The shader injects length 0.5, angle zero, into the native flattened output, retains linear depth and writes matching native-clamped tile vectors. No camera matrices, segmentation, near protection or custom CB uploads are used. Original b0 and b1 are untouched. Cache one replacement per root signature (single game device assumption); suppress nested callbacks and duplicate original pipeline notifications. The previous camera shader is preserved as flatten_camera_reference.hlsl, not compiled.

Not compiled or tested on Windows in this environment. A successful dispatch log does not prove GPU output or downstream blur. If no visual change, investigate native gather and final blur stages, or capture the UAVs.
