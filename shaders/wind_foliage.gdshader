shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec3 tint_color : source_color = vec3(0.11, 0.32, 0.13);
uniform float wind_strength : hint_range(0.0, 1.5) = 0.35;
uniform float wind_speed : hint_range(0.2, 4.0) = 1.6;

void vertex() {
    vec3 wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    float h_mask = clamp(VERTEX.y / 6.0, 0.0, 1.0);
    float sway = sin(TIME * wind_speed + wpos.x * 0.35 + wpos.z * 0.28) * wind_strength * h_mask;
    VERTEX.x += sway * 0.45;
    VERTEX.z += sway * 0.22;
}

void fragment() {
    ALBEDO = tint_color;
    ROUGHNESS = 0.62;
    METALLIC = 0.0;
}
