// v1.2 forced horizontal velocity diagnostic; native constant buffers unchanged.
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

};
cbuffer View : register(b1) { float4 V[146]; };
Texture2D<float4> DepthTexture : register(t1);
RWTexture2D<float4> DestinationVelocityFlatTexture : register(u0);
RWTexture2D<float4> DestinationVelocityTileTexture : register(u1);
[numthreads(16,16,1)]
void main(uint3 tid : SV_DispatchThreadID, uint3 gid : SV_GroupID, uint gi : SV_GroupIndex)
{
    const float forced = 0.5;
    if (all(tid.xy < uint2(Velocity_ViewportSize)))
    {
        uint2 p = min(tid.xy + Velocity_ViewportMin, Velocity_ViewportMax - 1);
        float d = DepthTexture.Load(int3(p,0)).x;
        float4 z = V[73];
        float lin = d*z.x + z.y + 1.0/(d*z.z-z.w);
        DestinationVelocityFlatTexture[p] = float4(forced, 0.0, lin, 0.0);
    }
    if (gi == 0 && all(gid.xy*16 < uint2(Velocity_ViewportSize)))
    {
        // Same tile clamp as native disassembly; no segmentation or camera matrices.
        float scale = max(MotionBlur_VelocityScale, 1e-6);
        float tile = min(scale*forced, max(MotionBlur_VelocityMax,0.0)*0.036)/scale;
        DestinationVelocityTileTexture[gid.xy] = float4(tile,0.0,tile,0.0);
    }
}
