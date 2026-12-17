shader_type canvas_item;

uniform bool opaque;
uniform float progress : hint_range(0.0, 1.0) = 1.0;
uniform vec2 source_size;
uniform float rail_top;
uniform vec4 caret_rect;
uniform vec4 divider_rect;
uniform vec4 preview_rect;

bool inside_rect(vec2 pixel, vec4 rect) {
	return all(greaterThanEqual(pixel, rect.xy)) && all(lessThan(pixel, rect.xy + rect.zw));
}

void fragment() {
	vec2 pixel = UV * source_size;
	vec2 cell = mod(floor(pixel * 0.25), 2048.0);
	float seed = mod(dot(cell, vec2(1571.0, 2203.0)) + 2.0 * cell.x * cell.y, 4096.0);
	float rank = fract(seed * (seed + 1.0) / 8192.0);
	COLOR = texture(TEXTURE, UV);
	if (opaque) { COLOR.a = 1.0; }
	if (pixel.y >= rail_top || inside_rect(pixel, caret_rect)
			|| inside_rect(pixel, divider_rect) || inside_rect(pixel, preview_rect)) {
		COLOR.a = 0.0;
	} else {
		COLOR.a *= step(progress, rank);
	}
}
