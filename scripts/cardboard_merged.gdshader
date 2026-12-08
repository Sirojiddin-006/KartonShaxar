shader_type spatial;
// Single-surface weapon model for bots and dropped guns (weapon_model.gd `lite`): every Blender
// material became a vertex colour; alpha 1 marks paper surfaces that get the fibre texture.
// Box projection in object space, like cardboard_object.gdshader.

uniform sampler2D board_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform float repeat_metres = 0.45;
uniform float gain = 1.25;

varying vec3 local_position;
varying vec3 local_normal;
varying vec4 surface;

void vertex() {
	local_position = VERTEX;
	local_normal = NORMAL;
	surface = COLOR;
}

void fragment() {
	vec3 axis = abs(local_normal);
	vec2 plane = axis.y >= axis.x && axis.y >= axis.z ? local_position.xz
		: (axis.x >= axis.z ? local_position.zy : local_position.xy);
	vec3 fibre = texture(board_albedo, plane / repeat_metres).rgb * gain;
	ALBEDO = surface.rgb * mix(vec3(1.0), fibre, surface.a);
	ROUGHNESS = mix(0.45, 0.85, surface.a);
}
