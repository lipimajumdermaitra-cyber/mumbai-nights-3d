shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec3 beam_color : source_color = vec3(1.0, 0.74, 0.30);
uniform float intensity : hint_range(0.0, 1.5) = 0.22;
uniform float fade_power : hint_range(0.5, 4.0) = 1.8;

void fragment() {
    // Vertical falloff from emitter (UV.y=0) to ground (UV.y=1)
    float v_fade = pow(clamp(1.0 - UV.y, 0.0, 1.0), fade_power);
    // Soft edge Fresnel so cone edges never look sharp
    float fres = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.6);
    float alpha = v_fade * fres * intensity;
    ALBEDO = beam_color * alpha * 1.4;
    ALPHA = alpha;
}
