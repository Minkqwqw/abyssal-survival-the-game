shader_type canvas_item;

uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float pulse : hint_range(0.0, 1.0) = 0.0;
uniform vec4 aura_color : source_color = vec4(0.92, 0.05, 0.08, 1.0);

void fragment() {
	vec2 centered = (UV - vec2(0.5)) * 2.0;
	// Jarak elips dari tengah layar ke tepi kamera
	float edge_dist = length(centered * vec2(0.95, 1.05));
	float inner = mix(0.68, 0.48, intensity);
	float outer = 1.38;
	float vig = smoothstep(inner, outer, edge_dist);
	// Tambahan garis tepi tipis di pinggir layar
	float border_x = smoothstep(0.76, 1.0, abs(centered.x));
	float border_y = smoothstep(0.72, 1.0, abs(centered.y));
	float frame_glow = max(border_x, border_y);
	float combined = clamp(vig * 0.85 + frame_glow * 0.45, 0.0, 1.0);
	float beat = mix(0.72, 1.0, pulse);
	float alpha = combined * intensity * beat * 0.82;
	COLOR = vec4(aura_color.rgb, alpha);
}
