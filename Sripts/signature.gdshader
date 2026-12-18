shader_type canvas_item;
varying float across;

void vertex() {
	across = (VERTEX.x - 576.0) / 260.0;
	VERTEX.y += 2.6 * sin(across * 8.0 - TIME * 3.2);
}

void fragment() {
	vec3 neon = 0.75 + 0.25 * cos(TIME * 2.1 - across * 5.0 + vec3(0.0, 2.1, 4.2));
	float sweep = mod(TIME * 0.9, 2.6) - 0.8;
	float shine = 1.0 - smoothstep(0.0, 0.13, abs(across - sweep));
	COLOR.rgb *= mix(neon, vec3(1.0), shine);
}
