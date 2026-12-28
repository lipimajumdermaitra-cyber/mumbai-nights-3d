shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 asphalt_color : source_color = vec3(0.055, 0.06, 0.072);
uniform vec3 puddle_tint : source_color = vec3(0.022, 0.028, 0.046);
uniform vec3 lane_color : source_color = vec3(0.90, 0.80, 0.54);
uniform float puddle_amount : hint_range(0.0, 1.0) = 0.56;
uniform float wetness : hint_range(0.0, 1.0) = 0.85;
uniform float rain_speed : hint_range(0.5, 6.0) = 2.6;
uniform float world_scale : hint_range(0.05, 1.0) = 0.12;
uniform float ao_edge_width : hint_range(0.5, 4.0) = 2.2;

varying vec3 v_world_pos;

float hash21(vec2 p) {
    p = fract(p * vec2(127.1, 311.7));
    p += dot(p, p + 34.5);
    return fract(p.x * p.y);
}

float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float a = hash21(i);
    float b = hash21(i + vec2(1.0, 0.0));
    float c = hash21(i + vec2(0.0, 1.0));
    float d = hash21(i + vec2(1.0, 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float ripple(vec2 uv, float t) {
    vec2 cell = floor(uv);
    vec2 f = fract(uv) - 0.5;
    float rnd = hash21(cell);
    float phase = fract(t * 0.5 + rnd);
    float dist = length(f);
    float ring = sin((dist - phase * 0.46) * 38.0) * smoothstep(0.42, 0.0, abs(dist - phase * 0.46));
    return ring * (1.0 - phase) * smoothstep(0.05, 0.22, phase);
}

void vertex() {
    v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
    vec2 wp = v_world_pos.xz;
    float macro = noise(wp * world_scale) * 0.68 + noise(wp * world_scale * 2.1 + vec2(3.1, 7.4)) * 0.32;
    float micro = noise(wp * 3.4);
    float eff_puddle = puddle_amount * wetness;
    float puddle = smoothstep(1.0 - eff_puddle - 0.14, 1.0 - eff_puddle + 0.12, macro) * step(0.05, wetness);

    vec3 dry_col = asphalt_color * (1.28 + micro * 0.44);
    vec3 wet_col = asphalt_color * (0.76 + micro * 0.36);
    vec3 col = mix(dry_col, wet_col, wetness);
    col = mix(col, puddle_tint, puddle * 0.68);

    // Road markings (dashed center + solid shoulders + crosswalks)
    float center_line = step(abs(wp.x), 0.15) * step(0.44, fract(wp.y * 0.11));
    float edge_l = step(abs(wp.x + 9.2), 0.18);
    float edge_r = step(abs(wp.x - 9.2), 0.18);
    float crosswalk = step(abs(mod(wp.y + 30.0, 60.0) - 30.0), 2.2) * step(0.5, fract(wp.x * 0.9)) * step(abs(wp.x), 8.8);
    float paint = clamp(center_line + edge_l + edge_r + crosswalk * 0.72, 0.0, 1.0);
    col = mix(col, lane_color * 0.88, paint * (0.82 - puddle * 0.28));

    // Curb Ambient Occlusion
    float edge_dist = min(abs(wp.x + 12.0), abs(wp.x - 12.0));
    float ao = mix(0.48, 1.0, smoothstep(0.0, ao_edge_width, edge_dist));

    // Normal perturbation + dynamic rain ripples
    float rip = ripple(wp * 0.88, TIME * rain_speed) * wetness;
    float nx = (micro - 0.5) * (1.0 - puddle) * 0.22 + rip * puddle * 0.30;
    float nz = (noise(wp * 3.4 + vec2(4.2, 1.9)) - 0.5) * (1.0 - puddle) * 0.22 + rip * puddle * 0.30;

    float base_rough = mix(mix(0.76, 0.92, micro), mix(0.42, 0.68, micro), wetness);
    ALBEDO = col;
    AO = ao;
    METALLIC = puddle * 0.32;
    ROUGHNESS = mix(base_rough, 0.04, puddle);
    SPECULAR = mix(0.32, 0.96, max(puddle, wetness * 0.45));
    NORMAL = normalize(vec3(nx, nz, 1.0));
}
