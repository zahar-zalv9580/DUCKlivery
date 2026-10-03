shader_type spatial;
render_mode unshaded, cull_front;

uniform vec4 outline_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float outline_width : hint_range(0.0, 0.2) = 0.02;
// 0 = роздуваємо по нормалях (гладкі моделі)
// 1 = роздуваємо від центру (кутасті об'єкти з жорсткими ребрами, напр. куби)
uniform float radial_mix : hint_range(0.0, 1.0) = 0.0;

void vertex() {
	vec3 dir = normalize(mix(NORMAL, normalize(VERTEX), radial_mix));
	VERTEX += dir * outline_width;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}