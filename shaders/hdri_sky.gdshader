shader_type sky;

uniform vec3 zenith_color : source_color = vec3(0.018, 0.032, 0.075);
uniform vec3 horizon_color : source_color = vec3(0.11, 0.13, 0.22);
uniform vec3 city_glow_color : source_color = vec3(0.95, 0.56, 0.20);
uniform vec3 moon_dir = vec3(-0.48, 0.42, -0.76);
uniform float cloud_speed : hint_range(0.0, 0.2) = 0.018;

float hash21(vec2 p) {
    p = fract(p * vec2(127.1, 311.7));
    p += dot(p, p + 41.2);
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
    float a = 0.5;
    for (int i = 0; i < 4; i++) {
        v += a * noise(p);
        p *= 2.08;
        a *= 0.5;
    }
    return v;
}

void sky() {
    vec3 dir = normalize(EYEDIR);
    float up = clamp(dir.y, 0.0, 1.0);
    vec3 sky_col = mix(horizon_color, zenith_color, pow(up, 0.52));

    // Warm Mumbai city sodium glow concentrated along the eastern horizon
    float east_mask = smoothstep(-0.3, 0.9, dir.x);
    float glow_band = exp(-abs(dir.y) * 5.2);
    sky_col += city_glow_color * glow_band * (0.14 + 0.16 * east_mask);

    // Procedural monsoon storm clouds
    if (dir.y > 0.02) {
        vec2 cuv = dir.xz / (dir.y + 0.22) * 1.45 + vec2(TIME * cloud_speed, TIME * cloud_speed * 0.45);
        float c = fbm(cuv);
        float cloud = smoothstep(0.42, 0.78, c);
        vec3 cloud_col = mix(vec3(0.06, 0.08, 0.14), vec3(0.24, 0.22, 0.28), east_mask * 0.5 + 0.2);
        sky_col = mix(sky_col, cloud_col, cloud * 0.72 * smoothstep(0.02, 0.25, dir.y));
    }

    // Moon disc & atmospheric halo behind storm mist
    vec3 md = normalize(moon_dir);
    float m_dot = max(dot(dir, md), 0.0);
    sky_col += vec3(0.55, 0.68, 0.95) * pow(m_dot, 22.0) * 0.48;
    sky_col += vec3(0.95, 0.96, 1.0) * smoothstep(0.9985, 0.9996, m_dot) * 2.2;

    COLOR = sky_col;
}
