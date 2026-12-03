shader_type spatial;
render_mode unshaded, shadows_disabled;

uniform bool sky = false;

float grain(vec2 point) {
    return fract(sin(dot(point, vec2(27.197, 89.129))) * 17548.87);
}

void fragment() {
    if (sky) {
        float skyline = smoothstep(0.10, 0.76, UV.y);
        float haze = sin(UV.y * 21.0 + sin(UV.x * 8.0) * 0.70) * 0.014;
        ALBEDO = mix(vec3(0.055, 0.084, 0.144), vec3(0.245, 0.286, 0.345), skyline) + haze;
    } else {
        float patches = sin(UV.x * 34.0 + UV.y * 11.0) * sin(UV.x * 13.0 - UV.y * 14.0);
        float texture_detail = grain(floor(UV * vec2(450.0, 84.0))) - 0.5;
        float worn_track = 1.0 - smoothstep(0.02, 0.21, abs(fract(UV.y * 2.0) - 0.5));
        vec3 asphalt = vec3(0.105, 0.130, 0.168);
        ALBEDO = asphalt * (0.93 + 0.10 * patches + 0.13 * texture_detail + 0.09 * worn_track);
    }
}
