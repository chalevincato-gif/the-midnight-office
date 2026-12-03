shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

uniform sampler2D camera_feed : filter_linear;
uniform bool live = false;
uniform bool selected = false;
uniform bool recorded = false;
uniform float picture_ratio = 1.333;
uniform float glass_ratio = 1.333;
uniform float standby_phase = -1.0;
uniform bool impossible_feed = false;

void fragment() {
    vec2 d = UV - 0.5;
    float glass = 1.0 - min(0.55, dot(d, d) * 1.80);
    float scan = 0.91 + 0.09 * smoothstep(0.16, 0.68, fract(UV.y * 108.0));
    vec3 tint = vec3(0.76, 0.97, 0.88);
    vec3 picture = vec3(0.028, 0.051, 0.047) * glass;
    if (live) {
        vec2 fitted = UV;
        float roll = 0.0;
        if (standby_phase >= 0.0) {
            float line = fract(TIME * 0.17 + standby_phase);
            roll = 1.0 - smoothstep(0.012, 0.16, abs(UV.y - line));
            fitted.x += 0.0026 * roll * sin(UV.y * 43.0 + TIME);
        }
        if (recorded) {
            fitted = 0.5 + d * max(vec2(1.0), vec2(glass_ratio / picture_ratio, picture_ratio / glass_ratio));
        }
        float in_picture = step(0.0, min(fitted.x, fitted.y)) * step(max(fitted.x, fitted.y), 1.0);
        if (impossible_feed) {
            fitted = vec2(1.0) - fitted;
            float split = step(0.65, fitted.y) - step(0.78, fitted.y);
            fitted.x += split * (0.10 + 0.035 * sin(TIME * 1.7));
            tint = vec3(1.25, 0.55, 0.42);
        }
        vec3 feed = texture(camera_feed, clamp(fitted, vec2(0.0), vec2(1.0))).rgb;
        float gray = dot(feed, vec3(0.24, 0.65, 0.11));
        if (recorded) {
            float noise = fract(sin(dot(floor(UV * vec2(320.0, 180.0)), vec2(12.9898, 78.233)) + floor(TIME * 15.0)) * 43758.5);
            vec3 signal = mix(vec3(gray), feed, 0.82) * (0.965 + 0.008 * sin(TIME * 4.2));
            picture = mix(picture, (signal + (noise - 0.5) * 0.018) * mix(0.84, 1.0, glass) * scan, in_picture);
        } else {
            picture = mix(vec3(gray), feed, 0.39) * tint * scan * mix(0.79, 1.0, glass);
            picture *= 1.0 + 0.115 * roll;
            if (impossible_feed) {
                picture += vec3(0.09, 0.01, 0.008) * (0.67 + 0.33 * roll);
            }
        }
        picture = max(picture, vec3(0.014, 0.027, 0.021));
    }
    float edge = smoothstep(0.88, 0.995, max(abs(d.x), abs(d.y)) * 2.0);
    ALBEDO = picture + vec3(0.17, 0.10, 0.044) * edge * float(selected);
}
