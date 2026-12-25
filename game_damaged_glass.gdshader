shader_type spatial;
render_mode cull_disabled, shadows_disabled;
uniform bool shattered = false;
varying vec3 panel_point;
varying vec3 panel_normal;

void vertex() {
	panel_point = VERTEX;
	panel_normal = NORMAL;
}

void fragment() {
	vec2 coords = vec2(abs(panel_normal.x) > .63 ? panel_point.z : panel_point.x, panel_point.y);
	vec2 center = vec2(floor(coords.x / .76 + .5) * .76 + .077, floor(coords.y / .70 + .5) * .70);
	vec2 offset = coords - center;
	float r = length(offset);
	float angle = atan(offset.y, offset.x);
	float bands = angle * 1.38 + sin(r * 16.0 + angle * 2.0) * .14;
	float ray = 1.0 - smoothstep(.018, .060, abs(fract(bands) - .5));
	float ring = 1.0 - smoothstep(.027, .074, abs(fract(r * 8.0 + sin(angle * 4.0) * .19) - .46));
	float fractures = max(ray, ring * .75) * (1.0 - smoothstep(.22, .50, r));
	if (shattered && (r < .20 + sin(angle * 5.0) * .056 || (ray > .15 && r < .38))) { discard; }
	ALBEDO = mix(vec3(.047, .092, .12), vec3(.57, .80, .88), fractures);
	ROUGHNESS = .33;
	ALPHA = mix(.50, .96, fractures);
}

