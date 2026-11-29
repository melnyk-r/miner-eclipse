shader_type canvas_item;

void fragment() {
	vec4 pixel = texture(TEXTURE, UV) * COLOR;
	float paper_white = min(pixel.r, min(pixel.g, pixel.b));
	float keep_alpha = 1.0 - smoothstep(0.94, 0.995, paper_white);
	COLOR = vec4(pixel.rgb, pixel.a * keep_alpha);
}
