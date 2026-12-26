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
// Orientation, vertical roll, horizontal tracking error, and phosphor brightness.
uniform vec4 crt_signal = vec4(0.0, 0.0, 0.0, 1.0);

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
        float beam = 1.0;
        if (impossible_feed) {
            beam = crt_signal.w;
            if (crt_signal.x > 0.5) {
                fitted = vec2(1.0) - fitted;
                tint = vec3(0.62, 0.88, 1.02);
                // The inverted picture locks slightly low, leaving a narrow phosphor line.
                fitted.y = fitted.y * 0.974 + 0.019;
            }
            if (crt_signal.y > 0.0) {
                fitted.y = fract(fitted.y + crt_signal.y);
            }
            if (crt_signal.z != 0.0) {
                float line = UV.y - (0.47 + crt_signal.z);
                float tear = smoothstep(0.0, 0.025, line) - smoothstep(0.080, 0.107, line);
                fitted.x += tear * crt_signal.z;
                beam *= 1.0 - tear * abs(crt_signal.z) * 2.5;
            }
        }
        vec3 feed = texture(camera_feed, clamp(fitted, vec2(0.0), vec2(1.0))).rgb;
        float gray = dot(feed, vec3(0.24, 0.65, 0.11));
        if (recorded) {
            float noise = fract(sin(dot(floor(UV * vec2(320.0, 180.0)), vec2(12.9898, 78.233)) + floor(TIME * 15.0)) * 43758.5);
            vec3 signal = mix(vec3(gray), feed, 0.82) * (0.965 + 0.008 * sin(TIME * 4.2));
            picture = mix(picture, (signal + (noise - 0.5) * 0.018) * mix(0.84, 1.0, glass) * scan, in_picture);
        } else {
            picture = mix(vec3(gray), feed, 0.39) * tint * scan * mix(0.79, 1.0, glass);
            if (impossible_feed && crt_signal.x > 0.5) {
                float bar = smoothstep(0.965, 0.973, UV.y) - smoothstep(0.976, 0.987, UV.y);
                picture += vec3(0.035, 0.089, 0.115) * bar * glass;
            }
            picture *= (1.0 + 0.115 * roll) * beam;
        }
        picture = max(picture, vec3(0.014, 0.027, 0.021));
    }
    float edge = smoothstep(0.88, 0.995, max(abs(d.x), abs(d.y)) * 2.0);
    ALBEDO = picture + vec3(0.17, 0.10, 0.044) * edge * float(selected);
}
