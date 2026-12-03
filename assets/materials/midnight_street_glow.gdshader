shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.83, 0.55, 0.26, 1.0);

void fragment() {
    vec2 d = UV * 2.0 - 1.0;
    float glow = 1.0 - smoothstep(0.0, 1.0, dot(d, d));
    ALBEDO = tint.rgb;
    ALPHA = 0.19 * glow * glow * tint.a;
}
