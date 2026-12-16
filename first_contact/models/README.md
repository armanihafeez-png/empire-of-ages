# Vanguard Mk. I — asset handoff
Target: first_contact/models/vanguard_mk1.glb (one self-contained GLB; not present yet).
The approved concept sheet is the design reference. Model the base Mk. I Vanguard from the four-stage lineup, not the Omega stage.
- 2.35 m tall, athletic and powerful humanoid proportions; layered dark graphite armor, restrained brushed gold trim and narrow electric-blue visor, recessed blue conduits, articulated boots and gauntlets.
- Full body in a symmetrical A-pose, arms away from torso, closed helmet; no environment or display pedestal. Make rifle and shield separate meshes; don't fuse them to limbs. No baked-in background or cast shadows.
- Y up, feet at origin, facing +Z for the existing game convention; importer normalizes height and base.
- Embedded PBR color/normal/roughness/metallic maps; preferably 2048px textures, emissive visor/conduits. Target 15–30k triangles; maximum 60k; maximum 15 MB.
- Humanoid rig, idle and walk clips if available. Rigging and weapon attachment still require manual validation.
- License/usage rights must allow project distribution. Record generator and license in this directory before public release.
The existing fallback is intentionally labeled as a placeholder. The browser test takes two focused screenshots and verifies the model actually loads. The CI-only cube fixture is excluded from release.
