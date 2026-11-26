// Velocity flatten for Final Fantasy VII Rebirth (Unreal Engine 4, Direct3D 12).
//
// This stands in for the game's own velocity flatten compute shader
// (VelocityFlattenMain, shader hash b113d9b21860cababc085aa1e3867e36, 16x16
// threads), the first pass of its motion blur. It is that shader written back
// as HLSL from its disassembly, line for line, with these changes:
//
//  - Pixels that nothing wrote a velocity for, the whole static world, get the
//    camera's motion in full. The game works that motion out too, from
//    View.ClipToPrevClip, but then mixes it away with `MotionBlur_Segmentation`
//    (length = |A| + Segmentation * (min(|A|, |B|) - |A|), and B is 0 for them).
//  - Objects are always measured against the camera (the shorter of their own
//    motion and their motion relative to the camera), so a character that stands
//    still while the camera turns round it is not blurred.
//  - Things near the camera are kept sharp, as in the Assassin's Creed and
//    Remake add-ons, and no blur is longer than the limit.
//
// It writes what the game's pass writes, so the game's blur passes after it read
// it as they always do:
//   u0, per pixel: x = length of the blur, y = its angle, z = distance from the
//       camera (cm), w = 0.
//   u1, per 16x16 tile: xy = the shortest blur in the tile as a vector, zw = the
//       longest.
//
// The game's bindings stay where they are, since this runs on the game's own root
// signature: b0 = the blur's constants ($Globals, 432 bytes, copied by the add-on
// with the settings added behind them), b1 = the View constants, t0 = velocity,
// t1 = depth, u0 and u1 = the outputs.

cbuffer Globals : register(b0)
{
    float MotionBlur_AspectRatio;
    float MotionBlur_VelocityScale;
    float MotionBlur_VelocityScaleForTiles;
    float MotionBlur_VelocityMax;
    float MotionBlur_Segmentation;
    row_major float4x4 MotionBlur_ClipToPrevClip;

    float2 Velocity_Extent;
    float2 Velocity_ExtentInverse;
    float2 Velocity_ScreenPosToViewportScale;
    float2 Velocity_ScreenPosToViewportBias;
    uint2 Velocity_ViewportMin;
    uint2 Velocity_ViewportMax;
    float2 Velocity_ViewportSize;
    float2 Velocity_ViewportSizeInverse;
    float2 Velocity_UVViewportMin;
    float2 Velocity_UVViewportMax;
    float2 Velocity_UVViewportSize;
    float2 Velocity_UVViewportSizeInverse;
    float2 Velocity_UVViewportBilinearMin;
    float2 Velocity_UVViewportBilinearMax;

    float2 VelocityFlat_Extent;
    float2 VelocityFlat_ExtentInverse;
    float2 VelocityFlat_ScreenPosToViewportScale;
    float2 VelocityFlat_ScreenPosToViewportBias;
    uint2 VelocityFlat_ViewportMin;
    uint2 VelocityFlat_ViewportMax;
    float2 VelocityFlat_ViewportSize;
    float2 VelocityFlat_ViewportSizeInverse;
    float2 VelocityFlat_UVViewportMin;
    float2 VelocityFlat_UVViewportMax;
    float2 VelocityFlat_UVViewportSize;
    float2 VelocityFlat_UVViewportSizeInverse;
    float2 VelocityFlat_UVViewportBilinearMin;
    float2 VelocityFlat_UVViewportBilinearMax;

    float2 VelocityTile_Extent;
    float2 VelocityTile_ExtentInverse;
    float2 VelocityTile_ScreenPosToViewportScale;
    float2 VelocityTile_ScreenPosToViewportBias;
    uint2 VelocityTile_ViewportMin;
    uint2 VelocityTile_ViewportMax;
    float2 VelocityTile_ViewportSize;
    float2 VelocityTile_ViewportSizeInverse;
    float2 VelocityTile_UVViewportMin;
    float2 VelocityTile_UVViewportMax;
    float2 VelocityTile_UVViewportSize;
    float2 VelocityTile_UVViewportSizeInverse;
    float2 VelocityTile_UVViewportBilinearMin;
    float2 VelocityTile_UVViewportBilinearMax;

    // Added by the add-on, behind the game's 432 bytes.
    float camera_strength; // how much of the camera's motion goes in, 1 = as it is
    float max_length;      // longest blur, as a share of the screen height
    float near_cm;         // things nearer than this are kept sharp
    float debug;           // 1 = blur sideways as long as allowed, except what is kept sharp
    float4 reserved;
};

// The View constants, only what is read here, as vectors:
//   73 = View_InvDeviceZToWorldZTransform
//   138 to 141 = View_ClipToPrevClip, 142 to 145 = View_ClipToPrevClipWithoutTranslation
cbuffer View : register(b1)
{
    float4 V[146];
};

Texture2D<float4> VelocityTexture : register(t0);
Texture2D<float4> DepthTexture : register(t1);
RWTexture2D<float4> DestinationVelocityFlatTexture : register(u0);
RWTexture2D<float4> DestinationVelocityTileTexture : register(u1);

groupshared float4 Tile[256];

float smooth01(float x)
{
    x = saturate(x);
    return x * x * (3.0 - 2.0 * x);
}

// The shorter and the longer blur of two threads, as the game keeps them: xy the
// shorter, zw the longer, each a length and an angle.
float4 merge(float4 a, float4 b)
{
    float4 r;
    r.xy = (a.x < b.x) ? a.xy : b.xy;
    r.zw = (b.z < a.z) ? a.zw : b.zw;
    return r;
}

[numthreads(16, 16, 1)]
void main(uint3 tid : SV_DispatchThreadID, uint3 gid : SV_GroupID, uint gi : SV_GroupIndex)
{
    uint2 p = min(max(tid.xy + Velocity_ViewportMin, Velocity_ViewportMin), Velocity_ViewportMax - 1);

    float4 vel = VelocityTexture.Load(int3(p, 0));
    float depth = DepthTexture.Load(int3(p, 0)).x;

    // The pixel's clip position, y up.
    float2 ndc;
    ndc.x = (float(p.x) + 0.5) * 2.0 * Velocity_ViewportSizeInverse.x - 1.0;
    ndc.y = -((float(p.y) + 0.5) * 2.0 * Velocity_ViewportSizeInverse.y - 1.0);

    // Where it was last frame: with the camera's translation when there is
    // something there, without it for the sky.
    float3 prev;
    if (depth > 0.0)
        prev = ndc.x * V[138].xyw + ndc.y * V[139].xyw + depth * V[140].xyw + V[141].xyw;
    else
        prev = ndc.x * V[142].xyw + ndc.y * V[143].xyw + V[145].xyw;
    float2 cam = ndc - prev.xy / prev.z; // the camera's motion, clip space, current minus previous

    // Something wrote a velocity here: an object.
    bool written = vel.x > 0.0;
    float2 obj = clamp((vel.xy - 0.5000076294) * 4.00018310546875, -2.0, 2.0);

    // A is the motion the blur follows, B the motion of an object against the camera.
    float2 A = written ? obj : cam;
    float2 B = written ? (obj - cam) : float2(0.0, 0.0);

    // Lengths in the width's units: y is brought to them by the aspect ratio.
    float ay = MotionBlur_AspectRatio * A.y;
    float by = MotionBlur_AspectRatio * B.y;
    float len1 = length(float2(A.x, ay));
    float len2 = length(float2(B.x, by));
    float angle = atan2(-ay, A.x);

    // The distance from the camera, as the game works it out (ConvertFromDeviceZ).
    float lin = depth * V[73].x + V[73].y + 1.0 / (depth * V[73].z - V[73].w);
    float dist = (depth > 1.0e-7) ? lin : 1.0e9; // the sky is far

    // Near things are kept sharp, and do not lend their motion to what is behind.
    float sharp = smooth01((dist - near_cm) / (0.4 * near_cm + 1.0));

    float len;
    if (written)
        len = min(len1, len2); // objects against the camera
    else
        len = len1 * camera_strength; // the camera's own motion
    len *= sharp;

    // The longest blur, as a share of the screen height, in the width's units.
    float cap = max_length * 2.0 * MotionBlur_AspectRatio;
    len = min(len, cap);
    if (debug > 0.5)
    {
        len = cap * sharp;
        angle = 0.0;
    }

    bool inside = all(tid.xy < uint2(Velocity_ViewportSize));
    if (inside)
        DestinationVelocityFlatTexture[p] = float4(len, angle, lin, 0.0);

    // The shortest and the longest blur of the 16x16 tile, found by halving.
    float tile_len = min(MotionBlur_VelocityScale * len, MotionBlur_VelocityMax * 0.036) / MotionBlur_VelocityScale;
    Tile[gi] = float4(inside ? tile_len : 2.0, angle, inside ? tile_len : 0.0, angle);
    GroupMemoryBarrierWithGroupSync();

    [unroll]
    for (uint halving = 0; halving < 8; ++halving)
    {
        const uint stride = 128u >> halving; // 128, 64, ... 1
        if (gi < stride)
            Tile[gi] = merge(Tile[gi], Tile[gi + stride]);
        GroupMemoryBarrierWithGroupSync();
    }

    if (gi == 0)
    {
        float4 t = Tile[0];
        float2 shortest = t.x * float2(cos(t.y), sin(t.y));
        float2 longest = t.z * float2(cos(t.w), sin(t.w));
        DestinationVelocityTileTexture[gid.xy] = float4(shortest, longest);
    }
}
