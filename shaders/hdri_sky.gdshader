shader_type sky;

uniform vec3 zenith_color : source_color = vec3(0.018, 0.032, 0.075);
uniform vec3 horizon_color : source_color = vec3(0.11, 0.13, 0.22);
uniform vec3 city_glow_color : source_color = vec3(0.95, 0.56, 0.20);
uniform vec3 sun_color : source_color = vec3(1.0, 0.84, 0.58);
uniform vec3 moon_dir = vec3(-0.48, 0.42, -0.76);
uniform vec3 sun_dir = vec3(0.55, 0.25, -0.80);
uniform float day_factor : hint_range(0.0, 1.0) = 0.0;
uniform float dusk_factor : hint_range(0.0, 1.0) = 0.0;
uniform float cloud_density : hint_range(0.0, 1.0) = 0.65;
uniform float cloud_speed : hint_range(0.0, 0.2) = 0.022;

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
    vec3 sky_col = mix(horizon_color, zenith_color, pow(up, 0.54));

    // Warm Mumbai city sodium glow at night along the eastern horizon
    float night_factor = 1.0 - max(day_factor, dusk_factor * 0.5);
    float east_mask = smoothstep(-0.3, 0.9, dir.x);
    float glow_band = exp(-abs(dir.y) * 5.0);
    sky_col += city_glow_color * glow_band * (0.14 + 0.16 * east_mask) * night_factor;

    // Dusk / sunrise horizon warm band
    sky_col += sun_color * exp(-abs(dir.y) * 4.2) * dusk_factor * 0.42;

    // Procedural clouds (monsoon storm or fair-weather wisps)
    if (dir.y > 0.02 && cloud_density > 0.05) {
        vec2 cuv = dir.xz / (dir.y + 0.22) * 1.45 + vec2(TIME * cloud_speed, TIME * cloud_speed * 0.45);
        float c = fbm(cuv);
        float thresh = mix(0.68, 0.34, cloud_density);
        float cloud = smoothstep(thresh, thresh + 0.32, c);
        vec3 night_c = mix(vec3(0.06, 0.08, 0.14), vec3(0.24, 0.22, 0.28), east_mask * 0.5 + 0.2);
        vec3 day_c = mix(vec3(0.76, 0.80, 0.86), vec3(0.96, 0.96, 0.98), clamp(dir.y + 0.2, 0.0, 1.0));
        vec3 dusk_c = mix(vec3(0.28, 0.20, 0.26), vec3(0.96, 0.54, 0.28), max(dot(dir, normalize(sun_dir)), 0.0));
        vec3 cloud_col = mix(night_c, day_c, day_factor);
        cloud_col = mix(cloud_col, dusk_c, dusk_factor * 0.85);
        sky_col = mix(sky_col, cloud_col, cloud * (0.45 + 0.38 * cloud_density) * smoothstep(0.02, 0.24, dir.y));
    }

    // Moon disc & atmospheric halo (visible at night/dusk)
    if (night_factor > 0.05) {
        vec3 md = normalize(moon_dir);
        float m_dot = max(dot(dir, md), 0.0);
        sky_col += vec3(0.55, 0.68, 0.95) * pow(m_dot, 22.0) * 0.46 * night_factor;
        sky_col += vec3(0.95, 0.96, 1.0) * smoothstep(0.9985, 0.9996, m_dot) * 2.1 * night_factor;
    }

    // Sun disc & glow (visible at day/sunrise/golden hour/dusk)
    float sun_vis = max(day_factor, dusk_factor);
    if (sun_vis > 0.05) {
        vec3 sd = normalize(sun_dir);
        float s_dot = max(dot(dir, sd), 0.0);
        sky_col += sun_color * pow(s_dot, 18.0) * 0.65 * sun_vis;
        sky_col += vec3(1.0, 0.96, 0.86) * smoothstep(0.9984, 0.9995, s_dot) * 3.8 * sun_vis;
    }

    COLOR = sky_col;
}
