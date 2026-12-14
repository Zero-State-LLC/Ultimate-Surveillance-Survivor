shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// DENSITY-2: Vertex Animation Texture (VAT) shader driven exclusively by INSTANCE_CUSTOM.
// INSTANCE_CUSTOM:
//   .x = normalized animation phase [0, 1)
//   .y = track index (0 = idle/patrol, 1 = pursuit/hover, 2 = windup/cast)
//   .z = blend weight between idle track 0 and active track [0, 1]
//   .w = hit flash / recoil intensity [0, 1]
uniform sampler2D vat_pos : filter_nearest, repeat_disable;
uniform sampler2D vat_norm : filter_nearest, repeat_disable;
uniform int vat_frames = 16;
uniform int vat_tracks = 3;
uniform bool high_contrast = false;
uniform bool reduced_motion = false;
uniform float neon_boost = 0.0;

varying vec4 inst_color;
varying float hit_flash;
varying float emissive_mask;

vec3 sample_track_pos(int vid, int track, float frame_f, ivec2 tex_sz, int frames, int tracks) {
	int f0 = int(floor(frame_f)) % frames;
	int f1 = (f0 + 1) % frames;
	float frac = fract(frame_f);
	int r0 = clamp(clamp(track, 0, tracks - 1) * frames + f0, 0, tex_sz.y - 1);
	int r1 = clamp(clamp(track, 0, tracks - 1) * frames + f1, 0, tex_sz.y - 1);
	vec3 p0 = texelFetch(vat_pos, ivec2(vid, r0), 0).xyz;
	vec3 p1 = texelFetch(vat_pos, ivec2(vid, r1), 0).xyz;
	return mix(p0, p1, frac);
}

vec3 sample_track_norm(int vid, int track, float frame_f, vec3 fallback_n, ivec2 tex_sz, int frames, int tracks) {
	int f0 = int(floor(frame_f)) % frames;
	int f1 = (f0 + 1) % frames;
	float frac = fract(frame_f);
	int r0 = clamp(clamp(track, 0, tracks - 1) * frames + f0, 0, tex_sz.y - 1);
	int r1 = clamp(clamp(track, 0, tracks - 1) * frames + f1, 0, tex_sz.y - 1);
	vec3 n0 = texelFetch(vat_norm, ivec2(vid, r0), 0).xyz;
	vec3 n1 = texelFetch(vat_norm, ivec2(vid, r1), 0).xyz;
	vec3 blended = mix(n0, n1, frac);
	return length(blended) > 0.001 ? normalize(blended) : fallback_n;
}

void vertex() {
	ivec2 tex_sz = max(textureSize(vat_pos, 0), ivec2(1, 1));
	int frames = max(1, vat_frames);
	int tracks = max(1, vat_tracks);
	int vid = clamp(int(round(UV2.x)), 0, tex_sz.x - 1);
	float phase = reduced_motion ? 0.0 : fract(INSTANCE_CUSTOM.x);
	float frame_f = phase * float(frames);
	int track = clamp(int(round(INSTANCE_CUSTOM.y)), 0, tracks - 1);
	float blend = reduced_motion ? 0.0 : clamp(INSTANCE_CUSTOM.z, 0.0, 1.0);
	float hit = clamp(INSTANCE_CUSTOM.w, 0.0, 1.0);

	if (!reduced_motion) {
		vec3 base_delta = sample_track_pos(vid, 0, frame_f, tex_sz, frames, tracks);
		vec3 active_delta = sample_track_pos(vid, track, frame_f, tex_sz, frames, tracks);
		vec3 delta = mix(base_delta, active_delta, blend);

		vec3 base_n = sample_track_norm(vid, 0, frame_f, NORMAL, tex_sz, frames, tracks);
		vec3 active_n = sample_track_norm(vid, track, frame_f, NORMAL, tex_sz, frames, tracks);
		vec3 mixed_n = mix(base_n, active_n, blend);
		if (length(mixed_n) > 0.001) {
			NORMAL = normalize(mixed_n);
		}

		// Subtle impact squash/flare on hit without mutating world position.
		float squash = hit * 0.12;
		vec3 scaled = VERTEX * vec3(1.0 + squash, 1.0 - squash * 0.6, 1.0 + squash);
		VERTEX = scaled + delta;
	}

	inst_color = COLOR;
	hit_flash = reduced_motion ? hit * 0.45 : hit;
	emissive_mask = UV2.y;
}

void fragment() {
	vec3 base_albedo = inst_color.rgb;
	if (high_contrast) {
		base_albedo = mix(base_albedo, vec3(1.0, 0.92, 0.62), 0.22);
	}
	vec3 flash_tint = vec3(1.0, 0.96, 0.78);
	ALBEDO = mix(base_albedo, flash_tint, hit_flash * 0.65);
	ROUGHNESS = high_contrast ? 0.35 : 0.42;
	METALLIC = 0.24;
	float glow = emissive_mask * (0.85 + neon_boost * 0.55) + hit_flash * 1.45;
	EMISSION = mix(base_albedo, flash_tint, hit_flash) * glow;
}
