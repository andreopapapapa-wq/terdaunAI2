shader_type spatial;

render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 base_color : source_color =
    vec4(0.55, 0.55, 0.55, 1.0);

uniform float metal_amount = 0.0;
uniform float surface_roughness = 0.88;
uniform float detail_strength = 0.18;

uniform sampler2D detail_texture :
    repeat_enable, filter_linear_mipmap;

varying vec3 local_position;
varying vec3 local_normal;
varying float variation;

float hash(vec3 p) {
    return fract(
        sin(dot(p, vec3(12.9898, 78.233, 37.719)))
        * 43758.5453
    );
}

void vertex() {
    local_position = VERTEX;
    local_normal = NORMAL;

    variation = hash(floor(MODEL_MATRIX[3].xyz * 1.01));
}

void fragment() {
    vec3 n = abs(local_normal);

    vec2 surface_uv = local_position.xz;

    if (n.x > 0.5) {
        surface_uv = local_position.zy;
    } else if (n.z > 0.5) {
        surface_uv = local_position.xy;
    }

    float large_noise = texture(
        detail_texture,
        surface_uv * 0.65
    ).r;

    float small_noise = texture(
        detail_texture,
        surface_uv * 3.5
    ).r;

    float dirt = mix(
        large_noise,
        small_noise,
        0.35
    );

    vec3 color = base_color.rgb;

    color *= 0.93 + variation * 0.12;
    color *= 1.0 + (dirt - 0.5) * detail_strength;

    float edge_x = abs(fract(UV.x) - 0.5);
    float edge_y = abs(fract(UV.y) - 0.5);

    float edge = smoothstep(
        0.478,
        0.5,
        max(edge_x, edge_y)
    );

    color *= 1.0 - edge * 0.12;

    ALBEDO = color;

    ROUGHNESS = clamp(
        surface_roughness + (small_noise - 0.5) * 0.17,
        0.05,
        1.0
    );

    METALLIC = metal_amount;
}
