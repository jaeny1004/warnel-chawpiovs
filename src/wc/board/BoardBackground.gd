# The board's default background: a navy / slate blue gradient with a soft
# light in the middle, a light vignette and a faint comic halftone towards
# the corners (never behind the cards in the middle). Drawn by a shader on
# the board's wallpaper (Board.tscn), instead of the former teal picture.
# A wallpaper imported by the player (user://Gfx/wallpaper.png) is kept as
# it is (Board.init_wallpaper()).
#
# Display only. The phase light (blue / red) is drawn over it by ZoneTint.
#(no class_name: loaded with preload(), keeps project.godot unchanged)
extends Reference

const SHADER_CODE := """
shader_type canvas_item;

uniform vec4 top_color : hint_color = vec4(0.094, 0.133, 0.239, 1.0);
uniform vec4 middle_color : hint_color = vec4(0.157, 0.212, 0.353, 1.0);
uniform vec4 bottom_color : hint_color = vec4(0.110, 0.153, 0.271, 1.0);
uniform vec4 light_color : hint_color = vec4(0.055, 0.065, 0.095, 1.0);
uniform vec4 dot_color : hint_color = vec4(0.050, 0.060, 0.090, 1.0);
uniform vec2 screen_size = vec2(1920.0, 1080.0);
uniform float dot_spacing = 18.0;

void fragment() {
	vec2 uv = UV;
	vec3 c = uv.y < 0.5 ? mix(top_color.rgb, middle_color.rgb, uv.y * 2.0)
			: mix(middle_color.rgb, bottom_color.rgb, (uv.y - 0.5) * 2.0);
	vec2 p = uv * screen_size;
	float d = distance(p, screen_size * 0.5) / (screen_size.y * 0.5);
	//soft light in the middle, slightly darker edges
	c += light_color.rgb * (1.0 - smoothstep(0.0, 1.4, d));
	c *= 1.0 - 0.22 * smoothstep(0.9, 2.0, d);
	//halftone dots, only towards the corners
	vec2 cell = fract(p / dot_spacing) - 0.5;
	float radius = 0.30 * smoothstep(1.15, 1.9, d);
	float dot_mask = 1.0 - smoothstep(radius, radius + 0.08, length(cell));
	c += dot_color.rgb * dot_mask * step(0.01, radius);
	COLOR = vec4(c, 1.0);
}
"""

static func make_material() -> ShaderMaterial:
	var shader = Shader.new()
	shader.code = SHADER_CODE
	var material = ShaderMaterial.new()
	material.shader = shader
	return material
