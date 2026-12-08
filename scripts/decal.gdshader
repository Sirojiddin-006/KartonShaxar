shader_type spatial;
// Printed ink marks from assets/textures/decals.png (4x4 atlas). Batched decals pass the atlas
// cell in INSTANCE_CUSTOM.x and a brightness in INSTANCE_CUSTOM.y; single quads use `cell`.
render_mode cull_back;

uniform sampler2D atlas : source_color, filter_linear_mipmap;
uniform float cell = 0.0;
uniform bool use_custom = false;
uniform float fade = 1.0;

varying float atlas_cell;
varying float shade;

void vertex() {
	atlas_cell = use_custom ? INSTANCE_CUSTOM.x : cell;
	shade = use_custom ? INSTANCE_CUSTOM.y : 1.0;
}

void fragment() {
	float index = floor(atlas_cell + 0.5);
	vec2 origin = vec2(mod(index, 4.0), floor(index / 4.0)) * 0.25;
	vec4 ink = texture(atlas, origin + clamp(UV, 0.01, 0.99) * 0.25);
	ALBEDO = ink.rgb * shade;
	ALPHA = ink.a * fade;
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	ROUGHNESS = 0.8;
}
