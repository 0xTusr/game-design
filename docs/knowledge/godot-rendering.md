---
id: godot-rendering
title: A high-end toy-room look in Godot 4.7, built from code
use: Changing light, shaders, fog, glow or graphics settings
tags: [godot, rendering, lighting, shaders, post-processing, performance]
related: [map-building, environment-art, godot-engineering, web-performance]
updated: 2026-12-23
---
## Use this when
Lighting, materials or post effects of a runtime-built room are being added or tuned. Base values (AgX, sun, SSAO, glow, MSAA) are in `docs/research/quality-and-assets.md`; this builds on them. Scene layout: [[environment-art]]. First quality pass and asset packs: [[quality-research]]. Code structure: [[godot-engineering]].
TESTED = ran in Godot 4.7.2 Forward+ on an RTX 4070 laptop in a throwaway project (runs and was looked at, not art-directed).

## Rules
- Runtime room, no baking: use ambient + window light first, SDFGI as the High option. The docs send runtime geometry to SDFGI ([VoxelGI](https://docs.godotengine.org/en/stable/classes/class_voxelgi.html)).
- VoxelGI `bake()` does work at runtime and in exports if all geometry exists first ([same](https://docs.godotengine.org/en/stable/classes/class_voxelgi.html)), but custom-shader static meshes bake as black, so shader floors give no colour bounce ([guide](https://docs.godotengine.org/en/stable/tutorials/3d/global_illumination/using_voxel_gi.html)).
- LightmapGI needs an editor bake: not for this project. SSIL only complements GI; it is not GI ([post-processing](https://docs.godotengine.org/en/stable/tutorials/3d/environment_and_post_processing.html)).
- A light cookie (`light_projector`) needs `shadow_enabled` on, on a Spot, Omni or Area light ([Light3D](https://docs.godotengine.org/en/stable/classes/class_light3d.html)).
- One hero light casts the window shape and the shafts. Set `light_volumetric_fog_energy = 0` on other lights and on short flashes ([fog](https://docs.godotengine.org/en/stable/tutorials/3d/volumetric_fog.html)).
- When GI is turned on, turn ambient, fog and exposure down. Our High test without that went washed out.
- Procedural lines must be faded with `fwidth`, or they shimmer (MSAA does not fix shader aliasing, [AA](https://docs.godotengine.org/en/stable/tutorials/3d/3d_antialiasing.html)).

## Recipes
### GI choice (TESTED)
| Method | Look in a room | Verdict |
|---|---|---|
| Ambient only (`ambient_light_source = Environment.AMBIENT_SOURCE_COLOR`, energy 0.45) | crisp, flat shadows | Low and Medium |
| SDFGI | coloured bounce, deeper corners | High |
| VoxelGI 128, baked in 0.3 s | very bright, washed out until energy lowered | only if SDFGI disappoints |
```gdscript
env.sdfgi_enabled = true
env.sdfgi_use_occlusion = true   # fewer leaks through thin walls
env.sdfgi_cascades = 2           # one room needs few
env.sdfgi_min_cell_size = 0.2
env.sdfgi_read_sky_light = false # interior
# VoxelGI alternative (after all static geometry is added)
var gi := VoxelGI.new(); gi.size = Vector3(32, 16, 24); gi.subdiv = VoxelGI.SUBDIV_128
add_child(gi); gi.bake()
gi.data.interior = true; gi.data.energy = 0.6 # 0.6 is a starting guess
```
SDFGI: moving objects receive light but do not bounce it (`gi_mode` static only), thick walls leak less ([SDFGI](https://docs.godotengine.org/en/stable/tutorials/3d/global_illumination/using_sdfgi.html)). A `ReflectionProbe` with `interior = true`, `box_projection = true`, `update_mode = ReflectionProbe.UPDATE_ONCE`, `size` = room gives plastic and ice real room reflections (TESTED it runs; [docs](https://docs.godotengine.org/en/stable/classes/class_reflectionprobe.html)).

### Window light, cookie and god rays (TESTED)
```gdscript
func window_cookie(px: int = 256) -> ImageTexture:
	var img := Image.create_empty(px, px, false, Image.FORMAT_RGB8)
	for y: int in px:
		for x: int in px:
			var u: float = (x + 0.5) / px * 2.0 - 1.0
			var v: float = (y + 0.5) / px * 2.0 - 1.0
			var pane: float = smoothstep(0.62, 0.55, absf(u)) * smoothstep(0.72, 0.65, absf(v))
			var bars: float = smoothstep(0.025, 0.055, absf(u)) * smoothstep(0.025, 0.055, absf(v))
			img.set_pixel(x, y, Color.WHITE * (pane * bars))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

var s := SpotLight3D.new()
s.light_color = Color(1.0, 0.9, 0.72); s.light_energy = 14.0 # cookies darken, so go high
s.spot_range = 30.0; s.spot_angle = 30.0; s.spot_attenuation = 0.5; s.spot_angle_attenuation = 0.2
s.shadow_enabled = true; s.light_projector = window_cookie(); s.light_volumetric_fog_energy = 2.0
add_child(s); s.look_at_from_position(Vector3(11, 11, -2), Vector3(0, 0, 1))

env.volumetric_fog_enabled = true
env.volumetric_fog_density = 0.0     # no global haze, only the volume below
env.volumetric_fog_length = 40.0     # just past the far wall
env.volumetric_fog_anisotropy = 0.5  # brighter when looking toward the window
var fog := FogVolume.new(); fog.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
fog.size = Vector3(18, 9, 10); fog.position = Vector3(3, 4, 0)
var fm := FogMaterial.new(); fm.density = 0.015; fm.albedo = Color(1.0, 0.95, 0.85); fm.edge_fade = 0.4
fog.material = fm; add_child(fog)
```
Sun lower by about half when this is added. Density 0.06 with fog energy 4 turned the room milky; 0.015 with 2 is subtle (try up to 0.025).

### Soft contact shadows, decals, miniature blur (TESTED unless noted)
```gdscript
s.light_size = 0.3                   # PCSS: sharp at contact, soft far away. High preset only
env.ssao_enabled = true; env.ssao_radius = 0.8
var d := Decal.new(); d.size = Vector3(1.4, 1.0, 1.4); d.texture_albedo = soft_dot
d.modulate = Color(0, 0, 0, 0.55); d.upper_fade = 0.1; d.lower_fade = 0.1
d.cull_mask = 1                      # characters on layer 2 are not stained (UNTESTED)

var a := CameraAttributesPractical.new() # focus is about 17.5 m for our camera
a.dof_blur_far_enabled = true; a.dof_blur_far_distance = 23.5; a.dof_blur_far_transition = 6.0
a.dof_blur_near_enabled = true; a.dof_blur_near_distance = 10.5; a.dof_blur_near_transition = 3.0
a.dof_blur_amount = 0.08             # raise for a stronger toy look; costs more
camera.attributes = a

var t := GradientTexture2D.new(); var g := Gradient.new() # soft_dot: decals, dust
g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)]); t.gradient = g
t.fill = GradientTexture2D.FILL_RADIAL; t.fill_from = Vector2(0.5, 0.5); t.fill_to = Vector2(1.0, 0.5)
```
SSIL: `ssil_enabled`, `ssil_radius` 3, High only. SSR: off; for ice try `ssr_enabled`, `ssr_max_steps` 48. Tonemap: `TONE_MAPPER_AGX`, `tonemap_agx_contrast` 1.3, `tonemap_agx_white` 16.29 (default; `tonemap_white` is for the other mappers), `tonemap_exposure` for brightness.

### Procedural materials, no texture files (TESTED)
Plastic needs no shader: `StandardMaterial3D` roughness 0.35, `rim_enabled`, `clearcoat_enabled` (`clearcoat` 0.5, `clearcoat_roughness` 0.2; clearcoat UNTESTED).
`noise.gdshaderinc` (the `sin()` hash made blocky artefacts in our ice, so use this one):
```glsl
float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float vnoise(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
```
Every shader starts `shader_type spatial;`, includes it, and needs `varying vec3 wp; void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }`. Only the `fragment()` bodies follow.
```glsl
// FABRIC: weave plus fuzzy rim
vec2 p = (wp.xz + vec2(wp.y)) * 14.0;
float fade = clamp(1.0 - max(fwidth(p.x), fwidth(p.y)) * 1.5, 0.0, 1.0);
float h = mix(sin(fract(p.x) * PI), sin(fract(p.y) * PI), step(0.5, fract((floor(p.x) + floor(p.y)) * 0.5)));
vec3 c = vec3(0.07, 0.17, 0.6); ALBEDO = c * mix(1.0, 0.82 + 0.28 * h, fade);
ROUGHNESS = 0.92; SPECULAR = 0.15; EMISSION = c * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * 0.18;
```
```glsl
// PAINTED WOOD: grain under paint, a few chips (0.93 threshold = few)
vec2 q = vec2(wp.x, wp.y + wp.z);
float grain = vnoise(q * vec2(1.5, 18.0)); float chip = smoothstep(0.93, 0.95, vnoise(q * 7.0));
ALBEDO = mix(vec3(0.8, 0.1, 0.06) * (0.94 + 0.1 * grain), vec3(0.48, 0.23, 0.09) * (0.8 + 0.4 * grain), chip);
ROUGHNESS = mix(0.38, 0.75, chip);
```
```glsl
// FOAM: pores bump the normal from screen derivatives
vec2 q = (wp.xz + vec2(wp.y)) * 24.0; float h = vnoise(q);
float k = 0.004 * clamp(1.0 - length(fwidth(q)), 0.0, 1.0);
vec3 px = dFdx(VERTEX); vec3 py = dFdy(VERTEX); vec3 r1 = cross(py, NORMAL); vec3 r2 = cross(NORMAL, px); float det = dot(px, r1);
NORMAL = normalize(abs(det) * NORMAL - sign(det) * k * (dFdx(h) * r1 + dFdy(h) * r2));
ALBEDO = vec3(0.17, 0.6, 0.26) * (0.9 + 0.15 * h); ROUGHNESS = 0.95; SPECULAR = 0.1;
```
```glsl
// WALLPAPER (wall facing Z): stripes and offset dots
vec2 p = wp.xy / 1.6; float aa = max(fwidth(p.x), fwidth(p.y));
float s = smoothstep(0.25 - aa, 0.25 + aa, abs(fract(p.x) - 0.5));
vec2 q = p; q.y += 0.5 * step(1.0, mod(q.x, 2.0)); float d = length(fract(q) - 0.5) - 0.11;
ALBEDO = mix(mix(vec3(0.23, 0.39, 0.64), vec3(0.28, 0.46, 0.72), s), vec3(0.9, 0.79, 0.52), 1.0 - smoothstep(-aa, aa, d));
ROUGHNESS = 0.9;
```
```glsl
// ICE floor: parallax "depth" layer, surface scratches, frost rim (arena half-width 7)
vec3 eye = normalize(wp - CAMERA_POSITION_WORLD);
vec2 slide = eye.xz / max(-eye.y, 0.2) * 0.35;
float cloud = vnoise((wp.xz + slide * 2.0) * 0.6) * 0.6 + vnoise((wp.xz + slide) * 1.7) * 0.4;
float marks[3]; vec2 at[3] = {wp.xz + slide, wp.xz, wp.xz}; float ang[3] = {1.1, 0.3, 2.2};
for (int i = 0; i < 3; i++) {
	vec2 r = mat2(vec2(cos(ang[i]), sin(ang[i])), vec2(-sin(ang[i]), cos(ang[i]))) * at[i];
	float n = vnoise(r * vec2(0.7, 11.0));
	marks[i] = (1.0 - smoothstep(0.0, fwidth(n) + 0.01, abs(n - 0.5))) * smoothstep(0.55, 0.8, vnoise(r * 0.9));
}
float top = marks[1] + marks[2];
float frost = smoothstep(0.75, 1.0, max(abs(wp.x), abs(wp.z)) / 7.0 + (vnoise(wp.xz * 3.0) - 0.5) * 0.3);
vec3 c = mix(vec3(0.01, 0.08, 0.26), vec3(0.26, 0.65, 0.82), cloud) + vec3(marks[0] * 0.1);
ALBEDO = mix(c, vec3(0.83, 0.91, 1.0), clamp(top * 0.5 + frost, 0.0, 1.0));
ROUGHNESS = mix(0.06, 0.7, clamp(frost + top, 0.0, 1.0));
```
Glowing line, a whole shader on a thin `PlaneMesh` (UV.x along it), no noise needed:
```glsl
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, shadows_disabled;
void fragment() {
	float d = abs(UV.y - 0.5) * 2.0;
	float core = 1.0 - smoothstep(0.15, 0.15 + fwidth(d) * 2.0, d);
	ALBEDO = vec3(0.07, 0.8, 1.0) * (core + pow(1.0 - d, 2.0) * 0.35) * 3.0 * (0.8 + 0.2 * sin((UV.x * 6.0 - TIME * 0.6) * TAU));
}
```

### Fluffy rug by shell texturing (TESTED)
Same include. Opaque `discard`, not alpha blending. Idea also in [this MIT shader](https://godotshaders.com/shader/multimesh-shell-texturing-fur/); this code is ours.
```glsl
varying float h; varying vec2 wxz;
void vertex() { h = float(INSTANCE_ID) / 23.0; VERTEX += NORMAL * h * 0.12; wxz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }
void fragment() {
	vec2 p = wxz * 28.0; vec2 id = floor(p); float len = 0.4 + 0.6 * hash(id);
	if (h > 0.0 && (h > len || length(fract(p) - 0.5) > 0.72 * (1.0 - h / len * 0.6))) { discard; }
	ALBEDO = mix(vec3(0.17, 0.03, 0.1), vec3(0.89, 0.32, 0.38), h) * (0.85 + 0.3 * hash(id + 7.0));
	AO = mix(0.35, 1.0, h); ROUGHNESS = 1.0; SPECULAR = 0.05;
}
```
```gdscript
var plane := PlaneMesh.new(); plane.size = Vector2(5, 4)
var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
mm.mesh = plane; mm.instance_count = 24       # set format and mesh before the count
for i: int in 24: mm.set_instance_transform(i, Transform3D.IDENTITY)
var rug := MultiMeshInstance3D.new(); rug.multimesh = mm; rug.material_override = rug_material
rug.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; rug.extra_cull_margin = 0.2; add_child(rug)
```

### Dust motes (TESTED)
```gdscript
var p := GPUParticles3D.new(); p.amount = 200; p.lifetime = 12.0; p.preprocess = 12.0
p.visibility_aabb = AABB(Vector3(-9, -5, -6), Vector3(18, 10, 12))
var pm := ParticleProcessMaterial.new()
pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; pm.emission_box_extents = Vector3(6, 3, 4)
pm.gravity = Vector3.ZERO; pm.spread = 180.0; pm.initial_velocity_min = 0.02; pm.initial_velocity_max = 0.08
pm.turbulence_enabled = true; pm.turbulence_noise_strength = 0.2; pm.turbulence_influence_min = 0.02; pm.turbulence_influence_max = 0.05
p.process_material = pm
var quad := QuadMesh.new(); quad.size = Vector2(0.04, 0.04)
var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.billboard_keep_scale = true
m.albedo_texture = soft_dot; m.albedo_color = Color(1.0, 0.9, 0.7, 0.6)
quad.material = m; p.draw_pass_1 = quad; add_child(p)
```

## Costs and presets
GPU ms per frame at 1080p, RTX 4070 laptop, small probe scene. One run, noise about 0.1: rough sizes only. Base 1.2.
| Feature | +ms | Feature | +ms |
|---|---|---|---|
| SSAO | 0.2 | DOF near+far | 0.3 |
| SSIL | 0.5 | Rug, 24 shells 5x4 m | 0.6 |
| SSR | 0.4 | SDFGI 2 cascades | 0.4 |
| Volumetric fog | 0.5 | VoxelGI 128 | 1.4 |
| MSAA 4x | 0.2 | PCSS on spot | under 0.1 |

Whole presets measured: Low 0.85, Medium 2.2, High 4.2 (function below TESTED; DOF not included).
```gdscript
static func apply(level: int, vp: Viewport, env: Environment, sun: DirectionalLight3D, window: SpotLight3D) -> void:
	env.ssao_enabled = level >= 1; env.volumetric_fog_enabled = level >= 1; env.glow_enabled = level >= 1
	env.ssil_enabled = level >= 2; env.sdfgi_enabled = level >= 2; env.ssr_enabled = false
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][level]
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if level == 0 else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if level == 0 else Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = 0.75 if level == 0 else 1.0
	vp.positional_shadow_atlas_size = [1024, 2048, 4096][level]
	RenderingServer.directional_shadow_atlas_set_size([2048, 2048, 4096][level], true)
	var soft: RenderingServer.ShadowQuality = RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW if level == 0 else RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM
	RenderingServer.directional_soft_shadow_filter_set_quality(soft)
	RenderingServer.positional_soft_shadow_filter_set_quality(soft)
	RenderingServer.environment_set_volumetric_fog_volume_size(64 if level < 2 else 96, 64)
	RenderingServer.environment_set_sdfgi_ray_count(RenderingServer.ENV_SDFGI_RAY_COUNT_16)
	RenderingServer.gi_set_use_half_resolution(true)
	sun.light_angular_distance = 0.8 if level >= 2 else 0.0
	window.light_size = 0.3 if level >= 2 else 0.0
```
Low also: rug 8 shells (change the `23.0` too), half the dust, no DOF. Compatibility renderer lacks SDFGI, VoxelGI, volumetric fog, decals and DOF, so weak PCs stay on Forward+ Low.

## In the browser (Compatibility renderer, measured 2026-12-23)
- Everything for it hangs on `Look.simple`. Without ambient shade, haze and the window cookie the same lights come out 10% too
  bright and pale floors turn plain white: sun 0.8, window 0.09, exposure 0.78 bring it back to the Windows pictures.
- The window light on the floor is painted by `play_floor.gdshader` itself (`window_light`, 0 on Windows), the haze is depth fog.
- Compared over all 22 games: brightness 163 (Windows 160), contrast 40 (35), colour 84 (85).
- After every change here: `sh tools/web.sh shaders`. Why, and everything about speed: [[web-performance]].
- A place without a wall shows the plain background as **white** there. Always put something behind the arena (see `RoomKit.bookcase`).
- Check a new map with `node web/browser_test.mjs http://localhost:8787 games`, then `python tools/pictures.py`.
- Measure one game at a time: two pages in one Chrome halve each other's frame rate.

## Traps
- 4.6 changed defaults: glow blends as Screen (much brighter) and volumetric fog looks brighter; old values and tutorials over-glow ([upgrade notes](https://docs.godotengine.org/en/stable/tutorials/migrating/upgrading_to_godot_4.6.html)). SSR was also rewritten in 4.6.
- `light_projector` with shadows off does nothing. DirectionalLight3D cannot make the window pattern; use a spot.
- Temporal reprojection leaves trails behind moving lights and fog volumes; thin fog volumes flicker ([fog](https://docs.godotengine.org/en/stable/tutorials/3d/volumetric_fog.html)).
- SDFGI takes many frames to settle and is wrong for a while after static meshes move: build the room, hide the switch behind a fade.
- Decals cannot change a transparent surface's opacity; their filter is one global project setting ([Decal](https://docs.godotengine.org/en/stable/classes/class_decal.html)).
- Up to 512 lights + decals + probes in view in Forward+ ([lights](https://docs.godotengine.org/en/stable/tutorials/3d/lights_and_shadows.html)).
- DOF does not work on a transparent-background viewport ([docs](https://docs.godotengine.org/en/stable/classes/class_cameraattributespractical.html)).
- A MultiMesh uses one LOD and is culled as one box: split far-apart groups ([LOD](https://docs.godotengine.org/en/stable/tutorials/3d/mesh_lod.html)). Automatic LOD is made at import; do not expect it on SurfaceTool meshes (inferred).
- Headless mode renders nothing: it checks GDScript names, not the look or GPU cost.
- UNTESTED: exported builds, weaker GPUs, motion (shimmer, ghosting, SDFGI settling), decals on `toy_skin`, and whether its custom `light()` picks up the cookie.

## Sources
Godot docs, `docs.godotengine.org/en/stable/`, read 2026-12-22: [post-processing](https://docs.godotengine.org/en/stable/tutorials/3d/environment_and_post_processing.html), [lights](https://docs.godotengine.org/en/stable/tutorials/3d/lights_and_shadows.html), [SDFGI](https://docs.godotengine.org/en/stable/tutorials/3d/global_illumination/using_sdfgi.html), [VoxelGI](https://docs.godotengine.org/en/stable/tutorials/3d/global_illumination/using_voxel_gi.html), [fog](https://docs.godotengine.org/en/stable/tutorials/3d/volumetric_fog.html), [anti-aliasing](https://docs.godotengine.org/en/stable/tutorials/3d/3d_antialiasing.html), [resolution scaling](https://docs.godotengine.org/en/stable/tutorials/3d/resolution_scaling.html), [LOD](https://docs.godotengine.org/en/stable/tutorials/3d/mesh_lod.html), class pages linked above. Property names also checked with `ClassDB` in 4.7.2.
Community: [MultiMesh shell fur](https://godotshaders.com/shader/multimesh-shell-texturing-fur/) (technique only).
