// Remake-style centered shutter filter, adapted to Rebirth's existing PS bindings.
// Exact layout from ps_627E5599: 3 viewport blocks of 112 bytes, then mapping/context.
cbuffer Globals : register(b0) {
    float4 G[23];
};
Texture2D<float4> ColorTexture : register(t0);
Texture2D<float4> VelocityFlatTexture : register(t1);
// t2 native tile texture intentionally not used by this per-pixel filter.
int2 color_min() { return int2(asuint(G[2].xy)); }
int2 color_max() { return int2(asuint(G[2].zw)) - 1; }
float4 color_at(int2 p) { return ColorTexture.Load(int3(clamp(p,color_min(),color_max()),0)); }
float4 bilinear_color(float2 p) {
    float2 q = p - 0.5;
    int2 b = int2(floor(q)); float2 f = frac(q);
    return lerp(lerp(color_at(b),color_at(b+int2(1,0)),f.x),
                lerp(color_at(b+int2(0,1)),color_at(b+int2(1,1)),f.x),f.y);
}
float4 flat_at(float2 p) {
    float2 uv = p * G[0].zw * G[21].xy + G[21].zw;
    int2 lo = int2(asuint(G[9].xy)), hi = int2(asuint(G[9].zw))-1;
    return VelocityFlatTexture.Load(int3(clamp(int2(floor(uv*G[7].xy)),lo,hi),0));
}
float smooth01(float x) { x=saturate(x); return x*x*(3.0-2.0*x); }
float noise(float2 p) { return frac(52.9829189 * frac(dot(floor(p),float2(0.06711056,0.00583715)))); }
float4 main(noperspective float4 tex : TEXCOORD0, noperspective float4 pos : SV_Position) : SV_Target0 {
    float2 p = pos.xy;
    float2 colorScale = G[0].zw * G[0].xy;
    float2 colorP = p * colorScale;
    float4 center = color_at(int2(floor(colorP)));
    float4 v = flat_at(p);
    // Flatten length is in clip-space width units, with y already aspect corrected.
    // Quality mode in flatten.hlsl applies shutter and cap before writing this length.
    float2 delta = max(v.x,0.0) * 0.5 * G[3].x * float2(cos(v.y),sin(v.y));
    #ifdef FORCE_PIXEL_BLUR
    // Independent test: no dependency on the flattened velocity or depth.
    delta = float2(24.0, 0.0);
#endif
    if (!all(isfinite(delta)) || length(delta) < 0.25) return float4(center.rgb,0.0);
    float jitter = noise(p) - 0.5;
    float centerDepth = abs(v.z);
    float3 sum = 0.0; float weight = 0.0;
    [loop] for (int i=0;i<20;++i) {
        float t = (float(i)+0.5+jitter)/20.0-0.5;
        float2 tap = p + delta*t / max(abs(colorScale), float2(1e-6,1e-6));
        float d = abs(flat_at(tap).z);
        // Reject substantially nearer foreground colors. The flatten pass already
        // applies the user's absolute near-distance protection to the center.
        float w = 1.0;
        #ifndef FORCE_PIXEL_BLUR
        if (isfinite(centerDepth) && isfinite(d) && centerDepth > 0.0)
            w = smooth01((d-centerDepth+max(10.0,centerDepth*0.08))/max(10.0,centerDepth*0.08));
        #endif
        sum += bilinear_color(tap * colorScale).rgb*w; weight += w;
    }
    return float4(weight > 1e-5 ? sum/weight : center.rgb,0.0);
}
