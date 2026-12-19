shader_type spatial;

render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 wall_color : source_color =
    vec4(0.65, 0.64, 0.60, 1.0);

uniform vec4 glass_color : source_color =
    vec4(0.12, 0.22, 0.29, 1.0);

uniform float floor_height = 3.2;
uniform float window_width = 2.4;
uniform float building_seed = 0.0;
uniform float glass_amount = 0.65;

varying vec3 world_position;
varying vec3 world_normal;

float hash(vec2 p) {
    return fract(
        sin(dot(p, vec2(127.1, 311.7)))
        * 43758.5453123
    );
}

void vertex() {
    world_position = (
        MODEL_MATRIX * vec4(VERTEX, 1.0)
    ).xyz;

    world_normal = normalize(
        MODEL_NORMAL_MATRIX * NORMAL
    );
}

void fragment() {
    vec3 n = abs(world_normal);

    float horizontal = world_position.x;

    if (n.x > 0.5) {
        horizontal = world_position.z;
    }

    vec2 facade = vec2(
        horizontal / window_width,
        world_position.y / floor_height
    );

    vec2 cell = floor(facade);
    vec2 uv = fract(facade);

    float random_value = hash(
        cell + building_seed
    );

    float window_mask =
        step(0.11, uv.x) *
        step(uv.x, 0.89) *
        step(0.16, uv.y) *
        step(uv.y, 0.87);

    float frame =
        1.0 - smoothstep(
            0.012,
            0.026,
            abs(uv.x - 0.5)
        );

    float cross_frame =
        1.0 - smoothstep(
            0.012,
            0.024,
            abs(uv.y - 0.69)
        );

    float panel_line =
        1.0 - smoothstep(
            0.0,
            0.018,
            min(uv.x, uv.y)
        );

    float dirt = hash(
        floor(world_position.xy * 15.0)
    );

    vec3 wall = wall_color.rgb;

    wall *= 0.96 + dirt * 0.06;
    wall *= 1.0 - panel_line * 0.25;

    vec3 glass = glass_color.rgb;

    glass *= 0.65 + random_value * 0.5;

    float fresnel = pow(
        1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0),
        3.0
    );

    glass += vec3(
        0.15,
        0.24,
        0.32
    ) * fresnel;

    float blind =
        step(0.72, random_value) *
        step(0.52, uv.y);

    glass = mix(
        glass,
        vec3(0.45, 0.44, 0.38),
        blind * 0.8
    );

    float lit = step(
        0.925,
        random_value
    );

    float frames = max(
        frame,
        cross_frame
    );

    glass = mix(
        glass,
        vec3(0.045, 0.055, 0.065),
        frames
    );

    vec3 result = mix(
        wall,
        glass,
        window_mask
    );

    float roof = step(0.7, n.y);

    result = mix(
        result,
        vec3(0.17, 0.18, 0.19),
        roof
    );

    ALBEDO = result;

    ROUGHNESS = mix(
        0.92,
        0.19,
        window_mask * (1.0 - roof)
    );

    METALLIC =
        window_mask *
        glass_amount *
        0.34 *
        (1.0 - roof);

    EMISSION =
        vec3(1.0, 0.68, 0.34) *
        lit *
        window_mask *
        (1.0 - frames) *
        (1.0 - roof) *
        0.48;
}