
shader_type canvas_item;

float random_value(vec2 uv) {
    return fract(sin(dot(uv, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
    vec2 uv = UV;

    vec3 color = vec3(0.0);
    float alpha = 0.65;

    // Fine scanlines
    float scanline = sin(uv.y * 900.0 + TIME * 4.0);
    color += vec3(0.025) * scanline;

    // Dense, thin horizontal RGB fragments
    float line_id = floor(uv.y * 100.0);
    float line_time = floor(TIME * 24.0);

    float fragment_noise = random_value(vec2(line_id, line_time));
    float fragment_length = random_value(vec2(line_id, line_time + 5.0));

    float fragment_line = step(0.99, fragment_noise);
    float fragment_width = mix(0.04, 0.35, fragment_length);

    float x_position = fract(
        uv.x * (1.0 / fragment_width) +
        random_value(vec2(line_id, line_time + 10.0))
    );

    float fragment_visible = fragment_line * step(0.15, x_position);

// Red and grey signal interference
float red = step(0.82, random_value(vec2(line_id, line_time + 20.0)));
float grey = step(0.82, random_value(vec2(line_id, line_time + 30.0)));

color.r += fragment_visible * red * 0.35;
color.g += fragment_visible * grey * 0.22;
color.b += fragment_visible * grey * 0.22;

    // Fine monochrome static
    float noise = random_value(
        floor(uv * vec2(500.0, 300.0)) + floor(TIME * 30.0)
    );
    color += vec3(noise * 0.035);

    COLOR = vec4(color, alpha);
}
