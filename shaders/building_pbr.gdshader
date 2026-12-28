shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 base_color : source_color = vec3(0.18, 0.19, 0.21);
uniform float wet_roughness : hint_range(0.05, 1.0) = 0.34;
uniform float noise_scale : hint_range(0.2, 8.0) = 1.4;

varying vec3 v_world;

float hash21(vec2 p) {
    p = fract(p * vec2(127.1, 311.7));
    p += dot(p, p + 19.3);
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

void vertex() {
    v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
    vec2 p = v_world.xz * noise_scale;
    float n1 = noise(p);
    float n2 = noise(p * 3.1 + vec2(5.2, 1.9));
    float n = n1 * 0.65 + n2 * 0.35;

    // Concrete tile seam pattern
    vec2 tile = abs(fract(v_world.xz * 0.5) - 0.5);
    float seam = smoothstep(0.46, 0.495, max(tile.x, tile.y));

    float eps = 0.05;
    float hx = noise((v_world.xz + vec2(eps, 0.0)) * noise_scale * 2.5);
    float hz = noise((v_world.xz + vec2(0.0, eps)) * noise_scale * 2.5);
    float hc = noise(v_world.xz * noise_scale * 2.5);

    ALBEDO = mix(base_color * (0.82 + n * 0.36), base_color * 0.45, seam);
    AO = mix(1.0, 0.48, seam);
    ROUGHNESS = clamp(mix(wet_roughness - 0.14, wet_roughness + 0.24, n), 0.06, 0.92);
    METALLIC = 0.08 * (1.0 - n);
    NORMAL = normalize(vec3((hc - hx) * 1.4, (hc - hz) * 1.4, 1.0));
}
