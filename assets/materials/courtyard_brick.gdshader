shader_type spatial;
render_mode unshaded, cull_disabled;

void fragment() {
    vec2 bricks = UV * vec2(9.0, 25.0);
    bricks.x += mod(floor(bricks.y), 2.0) * 0.5;
    vec2 cell = floor(bricks);
    float tint = fract(sin(dot(cell, vec2(18.73, 49.23))) * 5579.47);
    vec2 border = min(fract(bricks), 1.0 - fract(bricks));
    float mortar = 1.0 - smoothstep(0.014, 0.039, min(border.x, border.y));
    float chips = fract(sin(dot(floor(UV * vec2(251.0, 355.0)), vec2(46.41, 17.7))) * 3592.31);
    vec3 walls = mix(vec3(0.104, 0.132, 0.155), vec3(0.168, 0.203, 0.225), tint * 0.64 + chips * 0.14);
    walls += vec3(0.028, 0.038, 0.047) * smoothstep(0.84, 0.99, fract(bricks.y));
    ALBEDO = mix(walls, vec3(0.068, 0.093, 0.122), mortar) * mix(1.08, 0.73, UV.y);
}
