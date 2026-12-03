shader_type spatial;
render_mode unshaded, shadows_disabled;

uniform vec4 tone : source_color = vec4(0.12, 0.15, 0.20, 1.0);
uniform bool window_pane = false;
uniform bool illuminated = true;
varying vec3 world;

void vertex() {
    world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
    float recess = max(0.0, world.z - 7.0);
    float mist = min(0.79, 1.0 - exp(-0.036 * recess));
    vec3 haze = mix(vec3(0.100, 0.141, 0.185), vec3(0.062, 0.093, 0.133), smoothstep(-6.0, 20.0, world.y));
    vec3 facade = tone.rgb;
    if (window_pane) {
        float id = UV2.x;
        float sill = smoothstep(0.015, 0.075, UV.y) * (1.0 - smoothstep(0.93, 0.995, UV.y));
        float jambs = smoothstep(0.012, 0.085, UV.x) * (1.0 - smoothstep(0.925, 0.99, UV.x));
        float muntin = smoothstep(0.023, 0.066, abs(UV.x - 0.5));
        float roller = mix(0.12, 0.54, id);
        float shade = mix(0.39, 1.0, smoothstep(roller, roller + 0.07, UV.y));
        vec2 pool = vec2((UV.x - mix(0.32, 0.64, id)) * 1.6, UV.y - 0.62);
        float lamp = 1.0 - clamp(dot(pool, pool) * 0.92, 0.0, 0.68);
        float contrast = (0.74 + 0.29 * id) * lamp;
        if (illuminated) {
            facade *= contrast * mix(shade, 1.0, step(0.37, id));
        } else {
            facade *= mix(0.7, 1.23, UV.y);
        }
        vec3 edge = vec3(0.083, 0.102, 0.121);
        facade = mix(edge, facade, sill * jambs * mix(1.0, muntin, step(0.22, id)));
        mist *= illuminated ? 0.74 : 1.0;
    } else {
        vec3 face = abs(normalize(mat3(INV_VIEW_MATRIX) * NORMAL));
        float trim = smoothstep(0.036, 0.10, fract((world.y + 0.17) / 0.43));
        float stone = fract(sin(dot(floor(world * 3.0), vec3(11.4, 7.27, 29.2))) * 4739.39);
        facade *= (0.87 + 0.11 * face.z + 0.12 * face.y) * (0.84 + 0.12 * trim + 0.08 * stone);
    }
    ALBEDO = mix(facade, haze, mist);
}
