shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 asphalt_color : source_color = vec3(0.055, 0.06, 0.072);
uniform vec3 puddle_tint : source_color = vec3(0.025, 0.032, 0.048);
uniform vec3 lane_color : source_color = vec3(0.85, 0.78, 0.56);
uniform float puddle_amount : hint_range(0.0, 1.0) = 0.52;
uniform float rain_speed : hint_range(0.5, 6.0) = 2.6;
uniform float world_scale : hint_range(0.05, 1.0) = 0.14;

varying vec3 v_world_pos;

float hash21(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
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
    float phase = fract(t * 0.45 + rnd);
    float dist = length(f);
    float ring = sin((dist - phase * 0.48) * 38.0) * smoothstep(0.45, 0.0, abs(dist - phase * 0.48));
    return ring * (1.0 - phase) * smoothstep(0.05, 0.25, phase);
}

void vertex() {
    v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
    vec2 wp = v_world_pos.xz;
    float n1 = noise(wp * world_scale);
    float n2 = noise(wp * world_scale * 2.6 + vec2(3.1, 7.4));
    float puddle = smoothstep(1.0 - puddle_amount - 0.12, 1.0 - puddle_amount + 0.14, n1 * 0.7 + n2 * 0.3);

    // Subtle aggregate grain on dry patches
    float grain = noise(wp * 4.5);
    vec3 col = mix(asphalt_color * (0.85 + grain * 0.3), puddle_tint, puddle * 0.65);

    // Dashed center road divider along Z axis on main avenue (x near 0)
    float center_line = step(abs(wp.x), 0.14) * step(0.45, fract(wp.y * 0.12));
    float edge_l = step(abs(wp.x + 8.5), 0.16);
    float edge_r = step(abs(wp.x - 8.5), 0.16);
    float paint = clamp(center_line + edge_l + edge_r, 0.0, 1.0);
    col = mix(col, lane_color * 0.8, paint * (0.72 - puddle * 0.25));

    // Rain ripples inside puddles
    float rip = ripple(wp * 0.85, TIME * rain_speed) + ripple(wp * 1.15 + vec2(4.3, 1.7), TIME * rain_speed * 0.82);
    float bump_x = (noise(wp * 5.0) - 0.5) * (1.0 - puddle) * 0.16 + rip * puddle * 0.30;
    float bump_z = (noise(wp * 5.0 + vec2(8.2, 2.1)) - 0.5) * (1.0 - puddle) * 0.16 + rip * puddle * 0.30;

    ALBEDO = col;
    METALLIC = puddle * 0.18;
    ROUGHNESS = mix(0.56, 0.045, puddle);
    SPECULAR = mix(0.5, 0.95, puddle);
    NORMAL = normalize(vec3(bump_x, bump_z, 1.0));
}
