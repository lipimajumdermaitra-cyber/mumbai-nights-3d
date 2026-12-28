shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 asphalt_color : source_color = vec3(0.052, 0.056, 0.068);
uniform vec3 puddle_tint : source_color = vec3(0.020, 0.026, 0.042);
uniform vec3 lane_color : source_color = vec3(0.90, 0.80, 0.54);
uniform float puddle_amount : hint_range(0.0, 1.0) = 0.58;
uniform float rain_speed : hint_range(0.5, 6.0) = 2.8;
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

float fbm(vec2 p) {
    float v = 0.0;
    float amp = 0.5;
    for (int i = 0; i < 4; i++) {
        v += amp * noise(p);
        p *= 2.03;
        amp *= 0.5;
    }
    return v;
}

float ripple(vec2 uv, float t) {
    vec2 cell = floor(uv);
    vec2 f = fract(uv) - 0.5;
    float rnd = hash21(cell);
    float phase = fract(t * 0.52 + rnd);
    float dist = length(f);
    float ring = sin((dist - phase * 0.48) * 42.0) * smoothstep(0.45, 0.0, abs(dist - phase * 0.48));
    return ring * (1.0 - phase) * smoothstep(0.04, 0.22, phase);
}

void vertex() {
    v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
    vec2 wp = v_world_pos.xz;
    float macro = fbm(wp * world_scale);
    float micro = fbm(wp * 3.8);
    float crack = smoothstep(0.47, 0.50, abs(fbm(wp * 0.45) - 0.5));
    float puddle = smoothstep(1.0 - puddle_amount - 0.14, 1.0 - puddle_amount + 0.12, macro);

    // Asphalt albedo + wear + subtle crack darkening
    vec3 col = asphalt_color * (0.78 + micro * 0.44);
    col *= mix(0.68, 1.0, crack);
    col = mix(col, puddle_tint, puddle * 0.68);

    // Road markings (dashed center + solid shoulders + crosswalks)
    float center_line = step(abs(wp.x), 0.15) * step(0.44, fract(wp.y * 0.11));
    float edge_l = step(abs(wp.x + 9.2), 0.18);
    float edge_r = step(abs(wp.x - 9.2), 0.18);
    float crosswalk = step(abs(mod(wp.y + 30.0, 60.0) - 30.0), 2.2) * step(0.5, fract(wp.x * 0.9)) * step(abs(wp.x), 8.8);
    float paint = clamp(center_line + edge_l + edge_r + crosswalk * 0.75, 0.0, 1.0);
    col = mix(col, lane_color * 0.85, paint * (0.78 - puddle * 0.28));

    // Curb Ambient Occlusion (darker along both edges of the road)
    float edge_dist = min(abs(wp.x + 12.0), abs(wp.x - 12.0));
    float ao = smoothstep(0.0, ao_edge_width, edge_dist);
    ao = mix(0.42, 1.0, ao) * mix(0.75, 1.0, crack);

    // Procedural tangent-space Normal Map + animated rain ripples
    float eps = 0.08;
    float h_c = fbm(wp * 3.8);
    float h_x = fbm((wp + vec2(eps, 0.0)) * 3.8);
    float h_z = fbm((wp + vec2(0.0, eps)) * 3.8);
    float rip = ripple(wp * 0.92, TIME * rain_speed) + ripple(wp * 1.28 + vec2(4.3, 1.7), TIME * rain_speed * 0.86);

    float nx = (h_c - h_x) * (1.0 - puddle) * 2.2 + rip * puddle * 0.34;
    float nz = (h_c - h_z) * (1.0 - puddle) * 2.2 + rip * puddle * 0.34;

    // Roughness map: dry=0.72, damp=0.35, puddle=0.03
    float dry_rough = mix(0.48, 0.80, micro);
    float rough = mix(dry_rough, 0.032, puddle);

    // Fresnel boost for glossy monsoon reflections
    float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);

    ALBEDO = col;
    AO = ao;
    METALLIC = puddle * 0.32 + fres * puddle * 0.25;
    ROUGHNESS = rough;
    SPECULAR = mix(0.45, 0.98, puddle);
    NORMAL = normalize(vec3(nx, nz, 1.0));
}
