shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform bool layered_weather = false;
uniform bool upward = false;
uniform float rain_clock = 0.0;
uniform float reverse_mix : hint_range(0.0, 1.0) = 0.0;

float variation(float lane) {
    return fract(sin(lane * 12.9898) * 43758.5453);
}

float droplet(float phase) {
    return smoothstep(0.06, 0.15, phase) * (1.0 - smoothstep(0.17, 0.49, phase));
}

float reversible_drop(float phase, float reversal, float length) {
    // Both tails share the same drop head, including as it stalls and turns.
    float from_head = fract(phase + 0.5) - 0.5;
    float falling = 1.0 - reversal;
    float above = 0.024 + length * falling * falling;
    float below = 0.024 + length * reversal * reversal;
    return smoothstep(-above, 0.0, from_head) * (1.0 - smoothstep(0.0, below, from_head));
}

void fragment() {
    vec2 uv = UV;
    float slant = (uv.x + uv.y * 0.029) * 68.0;
    float lane = floor(slant);
    float seed = variation(lane);
    float clock = layered_weather ? rain_clock : (upward ? -TIME : TIME);
    float reversal = layered_weather ? reverse_mix : float(upward);
    float travel = uv.y * (2.1 + seed) - clock * (0.55 + seed * 0.88) + seed * 11.0;
    float fall = fract(travel);
    float streak = (1.0 - smoothstep(0.02, 0.102, abs(fract(slant) - 0.5)));
    streak *= layered_weather ? reversible_drop(fall, reversal, 0.22 + seed * 0.075)
        : mix(droplet(fall), droplet(1.0 - fall), reversal);
    float glass = pow(1.0 - abs(dot(normalize(NORMAL), VIEW)), 2.8);
    float interior = exp(-abs(uv.x - 0.76 - uv.y * 0.07) * 16.0) * glass;
    ALBEDO = mix(vec3(0.37, 0.53, 0.66), vec3(0.55, 0.38, 0.22), interior * 0.6);
    ALPHA = streak * seed * 0.136 + interior * 0.09;
    if (layered_weather) {
        float far_lane = (uv.x + uv.y * 0.056) * 111.0;
        float far_seed = variation(floor(far_lane) + 152.0);
        float phase = fract(uv.y * 2.85 - clock * (1.0 + far_seed * 0.46) + far_seed * 19.0);
        float filament = (1.0 - smoothstep(0.015, 0.22, abs(fract(far_lane) - 0.5)));
        filament *= reversible_drop(phase, reversal, 0.15);
        float fine_rain = filament * smoothstep(0.36, 0.79, far_seed);
        ALPHA += fine_rain * 0.12;
        ALBEDO = mix(ALBEDO, vec3(0.54, 0.76, 0.88), reversal);
        ALPHA += reversal * (streak * (0.21 + seed * 0.09) + fine_rain * 0.06);
    }
}
