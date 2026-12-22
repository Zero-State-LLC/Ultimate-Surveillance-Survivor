shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Preserve Runner.ENEMY_PIXEL (1) stencil write so the courier reveal outline renders through MultiMesh hordes.
stencil_mode write, compare_always, 1;

// DENSITY-2: Civic Seam Vertex Animation Texture (VAT) shader driven exclusively by INSTANCE_CUSTOM.
// Material response matches docs/art/CHARACTER_DESIGN_BIBLE.md & lab/corridor/models.gd:
// faceted matte civic hulls with cool rim & subtle self-lift against dark wet asphalt,
// rationed emissive practicals on UV2.y == 1.0, and warm rim hit-flash that preserves silhouette.
// INSTANCE_CUSTOM:
//   .x = animation position: [0, 1) loops with vat_time; [1, 2) is a distance-driven walk phase (1 + phase)
//        that ignores vat_time; [2, 3] is one-shot clip progress (2 + p, frame = p * 15, strike frame 12)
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

uniform bool tatami_enabled = false;
uniform sampler2D tatami_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tatami_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tatami_roughness : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tatami_ao : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tatami_metallic = 0.0;
uniform float tatami_normal_scale = 1.0;
uniform float tatami_roughness_scale = 1.0;

varying vec4 inst_color;
varying float hit_flash;
varying float emissive_mask;
varying float lamp_scale;
varying vec3 tatami_uv_mask;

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
	float code = INSTANCE_CUSTOM.x;
	int track = clamp(int(round(INSTANCE_CUSTOM.y)), 0, tracks - 1);
	float blend = clamp(INSTANCE_CUSTOM.z, 0.0, 1.0);
	float hit = clamp(INSTANCE_CUSTOM.w, 0.0, 1.0);
	bool animate = !reduced_motion;
	float frame_f = 0.0;
	if (code >= 1.999) {
		// Clips never wrap: the last frame is the rest pose. Reduced motion holds one static anticipation pose.
		frame_f = reduced_motion ? 8.0 : clamp(code - 2.0, 0.0, 1.0) * float(frames - 1);
		// Never blend into the release while the crossing is still pending.
		// Track two lands at frame 12 only on the accepted strike.
		if (frame_f < 11.999) {
			frame_f = min(frame_f, 11.0);
		}
		if (reduced_motion && track == 2 && blend > 0.5) {
			animate = true;
			blend = 1.0;
		}
	} else if (!reduced_motion) {
		frame_f = fract(code >= 0.999 ? code : code + vat_time) * float(frames);
	}
	if (!animate) {
		blend = 0.0;
	}

	if (animate) {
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
	// A sustained lit aperture during commitment, then a quieter lens on
	// recovery. Keep the visible hardware under reduced motion and all LODs.
	lamp_scale = 0.63;
	if (track == 2 && code >= 1.999) {
		lamp_scale = mix(lamp_scale, frame_f < 12.01 ? 1.23 : 0.34, blend);
	}
	tatami_uv_mask = CUSTOM0.xyz;
}

void fragment() {
	vec3 base_albedo = inst_color.rgb;
	// Preserve the geometric silhouette for rim cues, independent of surface relief.
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	// UV carries the baked rest finish on each of the six meshes.
	METALLIC = UV.y;
	ROUGHNESS = mix(UV.x, 0.85, emissive_mask);
	SPECULAR = 0.35;
	AO = 1.0;

	if (tatami_enabled && !high_contrast) {
		// Take gradients before branching on a face. Rest UVs follow the VAT,
		// while the view-space frame follows the deformed triangle (including pod spin).
		vec2 uv = tatami_uv_mask.xy;
		vec2 ux = dFdx(uv);
		vec2 uy = dFdy(uv);
		vec3 px = dFdx(VERTEX);
		vec3 py = dFdy(VERTEX);
		if (tatami_uv_mask.z > 0.5 && emissive_mask < 0.5) {
			base_albedo = textureGrad(tatami_albedo, uv, ux, uy).rgb;
			METALLIC = tatami_metallic;
			ROUGHNESS = textureGrad(tatami_roughness, uv, ux, uy).r * tatami_roughness_scale;
			AO = textureGrad(tatami_ao, uv, ux, uy).r;
			float det = ux.x * uy.y - uy.x * ux.y;
			// The thin awning end caps intentionally sample a single stripe column.
			if (abs(det) > 1e-10) {
				vec3 tangent = normalize(px * uy.y - py * ux.y);
				vec3 bitangent = normalize(px * uy.x - py * ux.x); // Normal +Y is UV -V.
				vec2 xy = textureGrad(tatami_normal, uv, ux, uy).rg * 2.0 - 1.0;
				float z = sqrt(max(0.001, 1.0 - dot(xy, xy)));
				vec3 bump = sign(det) * (tangent * xy.x + bitangent * xy.y);
				NORMAL = normalize(NORMAL * z + bump * tatami_normal_scale);
			}
		}
	}

	vec3 paint = mix(base_albedo, vec3(1.0, 0.9, 0.78), hit_flash * 0.22);
	// Matte civic hulls; practical glow surfaces cut albedo so their emissive reads cleanly.
	ALBEDO = paint * mix(1.0, 0.30, emissive_mask);
	float lift = mix(0.08, 0.0, emissive_mask);
	float lamp_glow = emissive_mask * lamp_scale * (2.2 + neon_boost * 0.35);
	vec3 cool_rim = cool_rim_tint * (high_contrast ? 0.55 : 0.26) * edge;
	vec3 warm_flash = vec3(1.0, 0.8, 0.6) * hit_flash * (0.12 + 1.4 * edge);
	EMISSION = base_albedo * (lamp_glow + lift) + cool_rim + warm_flash;
}
