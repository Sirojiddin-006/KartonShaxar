// Shared body of the cardboard surface shaders (cardboard_simple / cardboard_detailed).
// Box projection in world space: each face samples the texture on the plane it faces, so boxes of
// any size get evenly sized fibres without UVs. Ground faces (up-facing, below GROUND_TOP) use the
// street board instead. Cut edges are drawn from the object-space position scaled by the instance
// size, so the band is CUT_WIDTH metres wide on every box.
//
// Cost notes (2026-12-06): boxes have one normal per face, so the projection axis, the texture
// coordinates, the in-face edge axes and the ground flag are chosen per vertex and interpolated;
// the fragment stage keeps one texture read (two in DETAILED) and a handful of ALU operations.
// Cylinders (`smooth_projection`) have smooth normals and still pick the axis per pixel.
// The detail added on top costs only ALU: a contact-shade gradient at the foot of walls, sun-bleached
// tops, and a per-box tint jitter (hashed from the instance origin in the vertex stage) so repeated
// boxes do not look stamped from one sheet.

uniform vec4 tint : source_color = vec4(0.8, 0.6, 0.4, 1.0);
uniform bool instance_tint = false;
uniform bool cut_edges = true;
uniform bool smooth_projection = false;
// Albedo maps sit around 0.8; gain brings them back to the tint (1.0 when no map is bound).
uniform float gain = 1.25;
// 0 turns off the contact shade and the sun bleach (actors: their boxes move up and down).
uniform float weathering = 1.0;
// Per-box tint jitter, only for static boxes (a moving origin would make the tint flicker).
uniform float jitter_amount = 0.0;
uniform sampler2D board_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D street_albedo : source_color, filter_linear_mipmap, repeat_enable;
#ifdef DETAILED
uniform sampler2D board_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D street_normal : hint_normal, filter_linear_mipmap, repeat_enable;
#endif

const float BOARD_REPEAT = 2.4;
const float STREET_REPEAT = 6.0;
const float GROUND_TOP = 0.12;
const float CUT_WIDTH = 0.022;
// Contact shade: vertical faces darken towards the street over the first CONTACT_HEIGHT metres.
const float CONTACT_HEIGHT = 1.6;
const float CONTACT_DARK = 0.3;

varying vec2 board_uv;
varying vec3 world_normal;
varying vec3 surface_tint;
varying float world_height;
// In-face position (metres from the face centre) and half extent along the face's two axes.
varying vec2 face_position;
varying flat vec2 face_half;
varying flat float ground;
varying flat float jitter;
varying vec3 world_position;

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	surface_tint = COLOR.rgb;
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	world_height = world_position.y;
	vec3 size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	vec3 local_metres = VERTEX * size;
	vec3 half_size = size * 0.5;
	vec3 face = abs(NORMAL);
	if (face.x > 0.5) {
		face_position = local_metres.yz;
		face_half = half_size.yz;
	} else if (face.y > 0.5) {
		face_position = local_metres.xz;
		face_half = half_size.xz;
	} else {
		face_position = local_metres.xy;
		face_half = half_size.xy;
	}
	vec3 axis = abs(world_normal);
	vec2 plane;
	if (axis.y >= axis.x && axis.y >= axis.z) {
		plane = world_position.xz;
	} else if (axis.x >= axis.z) {
		plane = vec2(world_position.z, -world_position.y);
	} else {
		plane = vec2(world_position.x, -world_position.y);
	}
	ground = world_normal.y > 0.7 && world_position.y < GROUND_TOP ? 1.0 : 0.0;
	board_uv = plane / (ground > 0.5 ? STREET_REPEAT : BOARD_REPEAT);
	jitter = (hash13(floor(MODEL_MATRIX[3].xyz * 4.0) + 0.5) - 0.5) * jitter_amount;
}

void fragment() {
	vec2 uv = board_uv;
#ifdef DETAILED
	vec3 tangent = vec3(1.0, 0.0, 0.0);
	vec3 bitangent = vec3(0.0, 0.0, 1.0);
#endif
	if (smooth_projection) {
		vec3 axis = abs(world_normal);
		if (axis.y >= axis.x && axis.y >= axis.z) {
			uv = world_position.xz / BOARD_REPEAT;
		} else if (axis.x >= axis.z) {
			uv = vec2(world_position.z, -world_position.y) / BOARD_REPEAT;
		} else {
			uv = vec2(world_position.x, -world_position.y) / BOARD_REPEAT;
		}
	}
#ifdef DETAILED
	vec3 axis_n = abs(world_normal);
	if (!(axis_n.y >= axis_n.x && axis_n.y >= axis_n.z)) {
		tangent = axis_n.x >= axis_n.z ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
		bitangent = vec3(0.0, -1.0, 0.0);
	}
#endif
	bool on_ground = ground > 0.5;
	vec3 detail = on_ground ? texture(street_albedo, uv).rgb : texture(board_albedo, uv).rgb;
	vec3 base = instance_tint ? surface_tint : tint.rgb;
	vec3 colour = base * detail * gain;

	if (!on_ground) {
		// Per-box tint jitter: +-5% brightness, slightly warmer or cooler.
		colour *= 1.0 + jitter * vec3(0.11, 0.09, 0.06);
		// Contact shade near the street and a faint sun bleach towards the roof line (vertical faces).
		float vertical = 1.0 - abs(world_normal.y);
		float foot = 1.0 - smoothstep(0.0, CONTACT_HEIGHT, world_height);
		float bleach = smoothstep(4.0, 12.0, world_height);
		colour *= 1.0 - CONTACT_DARK * weathering * vertical * foot * (0.4 + 0.6 * foot);
		colour = mix(colour, colour * vec3(1.05, 1.04, 1.0) + 0.025, bleach * vertical * weathering);
	}

	// Cut edge: distance to the nearest face border, measured in metres on the two in-face axes.
	if (cut_edges && !on_ground) {
		vec2 gap = face_half - abs(face_position);
		float edge = min(gap.x, gap.y);
		float band = 1.0 - smoothstep(0.0, CUT_WIDTH, edge);
		float line = 1.0 - smoothstep(CUT_WIDTH * 0.15, CUT_WIDTH * 0.55, abs(edge - CUT_WIDTH * 0.9));
		colour = mix(colour, colour * 0.72, band * 0.8);
		colour += vec3(0.06, 0.045, 0.025) * line;
	}
	ALBEDO = colour;
	ROUGHNESS = 0.9 - (detail.r - 0.8) * 0.4;
#ifdef DETAILED
	vec3 n = on_ground ? texture(street_normal, uv).rgb : texture(board_normal, uv).rgb;
	n = n * 2.0 - 1.0;
	vec3 bent = normalize(world_normal + (tangent * n.x - bitangent * n.y) * 0.55);
	NORMAL = normalize((VIEW_MATRIX * vec4(bent, 0.0)).xyz);
#endif
}
