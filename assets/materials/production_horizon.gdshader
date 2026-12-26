shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, fog_disabled;

uniform sampler2D panorama : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0);

void fragment() {
    vec2 edge = min(UV, vec2(1.0) - UV);
    ALBEDO = texture(panorama, UV).rgb * tint.rgb;
    ALPHA = smoothstep(0.0, 0.16, edge.x) * smoothstep(0.0, 0.23, edge.y);
}
