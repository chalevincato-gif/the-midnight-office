shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;

void fragment() {
    vec2 edge = abs(UV * 2.0 - 1.0);
    float footprint = pow(edge.x, 3.0) + pow(edge.y, 3.0);
    ALBEDO = vec3(0.026, 0.019, 0.015);
    ALPHA = (1.0 - smoothstep(0.12, 1.0, footprint)) * 0.255;
}
