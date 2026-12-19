shader_type spatial;

render_mode cull_back, diffuse_burley;

varying float wave_height;

void vertex() {
    float x = VERTEX.x;
    float z = VERTEX.z;

    float a = sin(x * 0.45 + TIME * 1.4) * 0.12;
    float b = cos(z * 0.32 + TIME * 1.1) * 0.09;
    float c = sin((x + z) * 0.8 + TIME * 1.7) * 0.035;

    wave_height = a + b + c;

    VERTEX.y += wave_height;

    float dx =
        cos(x * 0.45 + TIME * 1.4) * 0.054
        + cos((x + z) * 0.8 + TIME * 1.7) * 0.028;

    float dz =
        -sin(z * 0.32 + TIME * 1.1) * 0.0288
        + cos((x + z) * 0.8 + TIME * 1.7) * 0.028;

    NORMAL = normalize(vec3(-dx, 1.0, -dz));
}

void fragment() {
    vec3 deep = vec3(0.015, 0.09, 0.12);
    vec3 shallow = vec3(0.06, 0.29, 0.31);

    float fresnel = pow(
        1.0 - max(dot(NORMAL, VIEW), 0.0),
        3.0
    );

    vec3 water_color = mix(
        deep,
        shallow,
        clamp(0.5 + wave_height, 0.0, 1.0)
    );

    ALBEDO = mix(
        water_color,
        vec3(0.27, 0.48, 0.55),
        fresnel
    );

    ROUGHNESS = 0.16;
    METALLIC = 0.28;
    SPECULAR = 0.85;
}
