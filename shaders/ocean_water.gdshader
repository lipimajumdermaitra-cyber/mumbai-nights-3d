shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 deep_color : source_color = vec3(0.014, 0.068, 0.13);
uniform vec3 shallow_color : source_color = vec3(0.04, 0.22, 0.28);
uniform vec3 foam_color : source_color = vec3(0.84, 0.90, 0.95);
uniform float wave_strength : hint_range(0.0, 1.5) = 0.55;
uniform float wave_speed : hint_range(0.2, 3.0) = 1.1;
uniform float shore_x : float = -22.5;

varying vec3 v_world;

float wave(vec2 p, vec2 dir, float freq, float t) {
    return sin(dot(p, dir) * freq + t);
}

void vertex() {
    v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    float t = TIME * wave_speed;
    float h = (wave(v_world.xz, vec2(0.85, 0.35), 0.22, t * 1.3)
             + wave(v_world.xz, vec2(0.30, -0.92), 0.34, t * 1.7) * 0.55) * wave_strength * 0.42;
    VERTEX.y += h;
}

void fragment() {
    vec2 p = v_world.xz;
    float t = TIME * wave_speed;
    float w1 = wave(p, vec2(0.92, 0.28), 0.55, t * 1.5);
    float w2 = wave(p, vec2(-0.35, 0.88), 0.95, t * 2.1);
    float w3 = wave(p, vec2(0.62, -0.78), 1.65, t * 2.7);
    float h = (w1 * 0.5 + w2 * 0.32 + w3 * 0.18) * wave_strength;

    float shore_dist = abs(v_world.x - shore_x);
    float shallow = smoothstep(32.0, 0.0, shore_dist);
    float foam_band = smoothstep(5.5, 0.0, shore_dist) * (0.55 + 0.45 * sin(shore_dist * 1.4 - t * 2.4 + w1));
    float crest_foam = smoothstep(0.58, 0.95, h) * 0.32;
    float foam = clamp(foam_band + crest_foam, 0.0, 1.0);

    vec3 base = mix(deep_color, shallow_color, shallow);
    ALBEDO = mix(base, foam_color, foam * 0.72);
    ROUGHNESS = mix(0.08, 0.55, foam);
    METALLIC = mix(0.62, 0.05, foam);
    SPECULAR = 0.9;
    NORMAL = normalize(vec3(w1 * 0.14 + w3 * 0.08, w2 * 0.14 - w3 * 0.08, 1.0));
}
