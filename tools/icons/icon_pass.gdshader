// Flat passes for tools/render_weapon_icons.gd: view-space normals (mode 0) or linear depth (mode 1).
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform int mode = 0;
uniform float near_depth = 0.0;
uniform float depth_range = 1.0;

void fragment() {
	if (mode == 0) {
		ALBEDO = NORMAL * 0.5 + 0.5;
	} else {
		ALBEDO = vec3(clamp((-VERTEX.z - near_depth) / depth_range, 0.0, 1.0));
	}
}
