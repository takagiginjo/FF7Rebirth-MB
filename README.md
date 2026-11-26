# FF7 Rebirth Camera Motion Blur v1.5 — quality activation

Based on v1.4; HLSL unchanged. Adds exact CRC32 matching for captured ps_627E5599 alongside the DXIL hash. Inventories unique pixel and compute bytecodes at creation and initialization. Resource names are diagnostic only, never sufficient to replace an unknown shader. Logs successful replacement initialization and binding if reported by ReShade. Existing renderer selection logic remains unchanged; a creation request is not proof of actual rendering.

Build using existing GitHub workflow. Keep game motion blur and OwnBlur on, restart, test gameplay, then send both FF7RebirthCameraMotionBlur.log and FF7RebirthCameraMotionBlur-ShaderInventory.log. If no match, inventory will help identify runtime permutation; optimized bytecode may lack resource names. No Windows compilation or runtime validation performed here.
