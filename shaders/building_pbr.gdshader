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
    float n = noise(v_world.xz * noise_scale);
    vec2 tile = abs(fract(v_world.xz * 0.5) - 0.5);
    float seam = smoothstep(0.46, 0.495, max(tile.x, tile.y));

    ALBEDO = mix(base_color * (0.85 + n * 0.30), base_color * 0.48, seam);
    AO = mix(1.0, 0.52, seam);
    ROUGHNESS = clamp(mix(wet_roughness - 0.12, wet_roughness + 0.22, n), 0.08, 0.90);
    METALLIC = 0.06 * (1.0 - n);
}
