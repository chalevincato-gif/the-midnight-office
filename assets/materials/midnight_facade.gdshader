shader_type spatial;
render_mode unshaded, shadows_disabled;

uniform vec4 brick : source_color = vec4(0.22, 0.21, 0.25, 1.0);
uniform vec2 bays = vec2(5.0, 4.0);
uniform float variation = 0.0;
uniform bool synchronized_lights = false;
uniform vec2 formation = vec2(0.0);

float hash(vec2 cell) {
    return fract(sin(dot(cell, vec2(17.67, 49.31))) * 21834.48);
}

void fragment() {
    vec2 tile = UV * bays;
    vec2 room = floor(tile);
    vec2 local = fract(tile);
    float seed = hash(room + variation);
    bool ground_floor = room.y >= bays.y - 1.0;
    vec2 size = ground_floor ? vec2(0.34, 0.37) : vec2(0.22, 0.32);
    vec2 pane_edge = size - abs(local - vec2(0.5, ground_floor ? 0.57 : 0.49));
    float well = smoothstep(-0.035, 0.0, min(pane_edge.x, pane_edge.y));
    float glass = smoothstep(0.0, 0.035, min(pane_edge.x, pane_edge.y));
    float mortar = smoothstep(0.04, 0.14, fract(tile.y * 7.0));
    float cornice = smoothstep(0.92, 0.98, local.y);
    vec3 masonry = brick.rgb * (0.89 + 0.07 * mortar + 0.10 * hash(vec2(room.x, floor(tile.y * 7.0))));
    masonry = mix(masonry, brick.rgb * 1.16, cornice);
    vec3 dark_glass = vec3(0.090, 0.150, 0.205) * (0.75 + 0.36 * local.y);
    vec3 warm_glass = mix(vec3(0.60, 0.37, 0.19), vec3(0.96, 0.74, 0.49), seed);
    warm_glass *= 0.59 + 0.41 * smoothstep(0.0, 0.33, pane_edge.x + pane_edge.y);
    float blind = mix(0.46, 1.0, smoothstep(0.26, 0.29, local.y));
    float mullion = mix(0.30, 1.0, smoothstep(0.012, 0.035, abs(local.x - 0.5)));
    float lit = step(ground_floor ? 0.62 : 0.78, seed);
    vec3 interior = mix(dark_glass, warm_glass * blind, lit) * mullion;
    if (seed > 0.53 && seed < 0.57) {
        float occupancy = smoothstep(0.24, 0.44, sin(TIME * 0.19 + variation + room.y * 2.1));
        interior = mix(interior, warm_glass * blind * mullion, occupancy);
    }
    if (synchronized_lights || formation.y > 0.0) {
        float age = formation.x;
        float floor_level = room.y / max(1.0, bays.y - 1.0);
        float blackout = smoothstep(0.12, 0.95, age);
        float connects = smoothstep(1.02 + floor_level * 1.16, 1.51 + floor_level * 1.16, age);
        float travel = max(0.0, age - 2.65);
        float sweep = abs(fract(travel / 7.0 + 0.5) * 2.0 - 1.0);
        float scan = smoothstep(0.10, 0.90, sweep);
        float strip = 1.0 - smoothstep(0.11, 0.28, abs(floor_level - scan));
        vec3 cold = vec3(0.56, 0.77, 0.89) * mix(0.60, 1.0, blind);
        vec3 coordinated = mix(dark_glass * 0.64, cold, 0.15 + 0.85 * strip) * mullion;
        vec3 dimmed = mix(interior, dark_glass * 0.50 * mullion, blackout);
        interior = mix(interior, mix(dimmed, coordinated, connects), formation.y);
    }
    ALBEDO = mix(mix(masonry, masonry * 0.48, well), interior, glass);
}
