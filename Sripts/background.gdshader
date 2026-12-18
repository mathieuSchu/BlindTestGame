shader_type canvas_item;
render_mode unshaded;

float snow(vec2 uv, float density, float speed) {
	vec2 p = uv * vec2(1.778, 1.0) * density;
	p.y -= TIME * speed;
	p.x += 0.18 * sin(TIME * 0.45 + p.y);
	vec2 cell = floor(p);
	vec2 seed = fract(sin(vec2(dot(cell, vec2(41.3,17.1)),dot(cell,vec2(23.7,61.5)))) * 4321.0);
	vec2 d = fract(p) - 0.15 - 0.7 * seed;
	return (1.0 - smoothstep(0.006, 0.026, length(d))) * seed.x;
}

void fragment() {
	vec3 base = mix(vec3(0.031,0.231,0.224), vec3(0.024,0.18,0.188), UV.y);
	float glow = 1.0 - smoothstep(0.0, 0.72, length(UV - vec2(0.5,0.32)));
	vec3 sky = mix(base, vec3(0.078,0.376,0.329), glow);
	sky += vec3(0.83,1.0,0.96) * (snow(UV, 6.0, 0.15)*0.65 + snow(UV, 11.0, 0.19)*0.42);
	COLOR = vec4(sky,1.0);
}
