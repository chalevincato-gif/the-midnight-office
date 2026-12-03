shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform bool layered_weather = false;
uniform bool upward = false;

float variation(float lane) {
    return fract(sin(lane * 12.9898) * 43758.5453);
}

void fragment() {
    vec2 uv = UV;
    float slant = (uv.x + uv.y * 0.029) * 68.0;
    float lane = floor(slant);
    float seed = variation(lane);
    float direction = upward ? -1.0 : 1.0;
    float travel = uv.y * (2.1 + seed) - direction * TIME * (0.55 + seed * 0.88) + seed * 11.0;
    float fall = fract(travel);
    float streak = (1.0 - smoothstep(0.02, 0.102, abs(fract(slant) - 0.5)));
    float head = upward ? 1.0 - fall : fall;
    streak *= smoothstep(0.06, 0.15, head) * (1.0 - smoothstep(0.17, 0.49, head));
    float glass = pow(1.0 - abs(dot(normalize(NORMAL), VIEW)), 2.8);
    float interior = exp(-abs(uv.x - 0.76 - uv.y * 0.07) * 16.0) * glass;
    ALBEDO = mix(vec3(0.37, 0.53, 0.66), vec3(0.55, 0.38, 0.22), interior * 0.6);
    ALPHA = streak * seed * 0.136 + interior * 0.09;
    if (layered_weather) {
        float far_lane = (uv.x + uv.y * 0.056) * 111.0;
        float far_seed = variation(floor(far_lane) + 152.0);
        float phase = fract(uv.y * 2.85 - direction * TIME * (1.0 + far_seed * 0.46) + far_seed * 19.0);
        float filament = (1.0 - smoothstep(0.015, 0.22, abs(fract(far_lane) - 0.5)));
        filament *= smoothstep(0.08, 0.14, phase) * (1.0 - smoothstep(0.16, 0.42, phase));
        float fine_rain = filament * smoothstep(0.36, 0.79, far_seed);
        ALPHA += fine_rain * 0.12;
        if (upward) {
            ALBEDO = vec3(0.51, 0.75, 0.88);
            ALPHA += streak * (0.19 + seed * 0.14) + fine_rain * 0.10;
        }
    }
}
