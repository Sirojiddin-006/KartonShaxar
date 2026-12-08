shader_type spatial;

uniform vec4 tint : source_color = vec4(0.8, 0.6, 0.4, 1.0);
uniform bool instance_tint = false;
varying vec3 world_position;
varying vec3 surface_tint;
varying vec3 world_normal;

void vertex() {
	surface_tint = COLOR.rgb;
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 paper_position = world_position * 74.0;
	float footprint = length(fwidth(paper_position));
	float detail = 1.0 - smoothstep(0.3, 1.1, footprint);
	vec3 cells = floor(paper_position);
	float grain = fract(sin(dot(cells, vec3(15.13, 77.43, 39.63))) * 17342.9);
	float corrugation = sin((world_position.x + world_position.z) * 58.0) * 0.017;
	float layers = sin(world_position.y * 91.0) * 0.025 * (1.0 - abs(world_normal.y));
	ALBEDO = (instance_tint ? surface_tint : tint.rgb) * (1.0 + detail * ((grain - 0.5) * 0.10 + corrugation + layers));
	ROUGHNESS = 0.94;
}
