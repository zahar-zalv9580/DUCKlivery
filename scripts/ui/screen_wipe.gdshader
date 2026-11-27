shader_type canvas_item;

uniform float wipe_progress : hint_range(0.0, 1.0) = 0.0;
uniform vec4 wipe_color : source_color = vec4(0.16, 0.18, 0.17, 1.0);

void fragment() {
	vec2 centered = UV - vec2(0.5);
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	centered.x *= aspect;
	float distance_from_center = length(centered);
	float radius = wipe_progress * length(vec2(aspect * 0.5, 0.5)) * 1.08;
	float edge = 0.025;
	float covered = 1.0 - smoothstep(radius - edge, radius + edge, distance_from_center);
	if (covered <= 0.001) {
		discard;
	}
	COLOR = vec4(wipe_color.rgb, covered);
}