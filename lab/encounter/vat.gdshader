shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Preserve Runner.ENEMY_PIXEL (1) stencil write so the courier reveal outline renders through MultiMesh hordes.
stencil_mode write, compare_always, 1;

// DENSITY-2: Civic Seam Vertex Animation Texture (VAT) shader driven exclusively by INSTANCE_CUSTOM.
// Material response matches docs/art/CHARACTER_DESIGN_BIBLE.md & lab/corridor/models.gd:
// faceted matte civic hulls with cool rim & subtle self-lift against dark wet asphalt,
// rationed emissive practicals on UV2.y == 1.0, and warm rim hit-flash that preserves silhouette.
// INSTANCE_CUSTOM:
//   .x = normalized animation phase [0, 1)
//   .y = track index (0 = idle/patrol, 1 = pursuit/hover, 2 = windup/cast)
//   .z = blend weight between idle track 0 and active track [0, 1]
//   .w = hit flash / recoil intensity [0, 1]
uniform sampler2D vat_pos : filter_nearest, repeat_disable;
uniform sampler2D vat_norm : filter_nearest, repeat_disable;
uniform int vat_frames = 16;
uniform int vat_tracks = 3;
uniform float vat_time = 0.0;
uniform bool high_contrast = false;
uniform bool reduced_motion = false;
uniform float neon_boost = 0.0;
uniform vec3 cool_rim_tint : source_color = vec3(0.56, 0.71, 0.84);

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
	float phase = reduced_motion ? 0.0 : fract(INSTANCE_CUSTOM.x + vat_time);
	float frame_f = phase * float(frames);
	int track = clamp(int(round(INSTANCE_CUSTOM.y)), 0, tracks - 1);
	float blend = reduced_motion ? 0.0 : clamp(INSTANCE_CUSTOM.z, 0.0, 1.0);
	float hit = clamp(INSTANCE_CUSTOM.w, 0.0, 1.0);

	if (!reduced_motion) {
		vec3 delta;
		vec3 mixed_n;
		if (blend <= 0.001 || track == 0) {
			delta = sample_track_pos(vid, 0, frame_f, tex_sz, frames, tracks);
			mixed_n = sample_track_norm(vid, 0, frame_f, NORMAL, tex_sz, frames, tracks);
		} else if (blend >= 0.999) {
			delta = sample_track_pos(vid, track, frame_f, tex_sz, frames, tracks);
			mixed_n = sample_track_norm(vid, track, frame_f, NORMAL, tex_sz, frames, tracks);
		} else {
			vec3 base_delta = sample_track_pos(vid, 0, frame_f, tex_sz, frames, tracks);
			vec3 active_delta = sample_track_pos(vid, track, frame_f, tex_sz, frames, tracks);
			delta = mix(base_delta, active_delta, blend);

			vec3 base_n = sample_track_norm(vid, 0, frame_f, NORMAL, tex_sz, frames, tracks);
			vec3 active_n = sample_track_norm(vid, track, frame_f, NORMAL, tex_sz, frames, tracks);
			mixed_n = mix(base_n, active_n, blend);
		}
		if (length(mixed_n) > 0.001) {
			NORMAL = normalize(mixed_n);
		}

		// Subtle impact squash/recoil on hit without mutating world position.
		float squash = hit * 0.06;
		vec3 scaled = VERTEX * vec3(1.0 + squash, 1.0 - squash * 0.4, 1.0 + squash);
		VERTEX = scaled + delta;
	}

	inst_color = COLOR;
	hit_flash = reduced_motion ? hit * 0.35 : hit;
	emissive_mask = UV2.y;
}

void fragment() {
	vec3 base_albedo = inst_color.rgb;
	vec3 paint = mix(base_albedo, vec3(1.0, 0.9, 0.78), hit_flash * 0.22);
	// Matte civic hulls; practical glow surfaces cut albedo so their emissive reads cleanly.
	ALBEDO = paint * mix(1.0, 0.30, emissive_mask);
	METALLIC = 0.0;
	ROUGHNESS = mix(0.68, 0.85, emissive_mask);
	SPECULAR = 0.35;
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float lift = mix(0.08, 0.0, emissive_mask);
	float lamp_glow = emissive_mask * (2.2 + neon_boost * 0.35);
	vec3 cool_rim = cool_rim_tint * (high_contrast ? 0.55 : 0.26) * edge;
	vec3 warm_flash = vec3(1.0, 0.8, 0.6) * hit_flash * (0.12 + 1.4 * edge);
	EMISSION = base_albedo * (lamp_glow + lift) + cool_rim + warm_flash;
}
