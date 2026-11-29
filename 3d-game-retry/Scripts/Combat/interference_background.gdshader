
shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;

void fragment() {
    vec2 uv = SCREEN_UV;

    // Very subtle horizontal interference
    float glitch = step(
        0.997,
        fract(sin(floor(uv.y * 45.0) + floor(TIME * 5.0)) * 43758.5453)
    );

    vec2 offset = vec2(glitch * 0.002, 0.0);

    vec3 screen_color = texture(screen_texture, uv + offset).rgb;

    // Subtle red and blue separation
    float red = texture(screen_texture, uv + offset + vec2(0.001, 0.0)).r;
    float blue = texture(screen_texture, uv + offset - vec2(0.001, 0.0)).b;

    vec3 result = vec3(red, screen_color.g, blue);

    // Very faint scanlines
    float scanlines = sin(uv.y * 900.0) * 0.012;
    result -= scanlines;

    COLOR = vec4(result, 1.0);
}
