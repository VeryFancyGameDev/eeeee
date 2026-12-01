extends CanvasLayer
## Cheap full-screen film look: dark vignette + fine animated grain.
## Does not sample the screen texture, so it is inexpensive on mobile GPUs.

func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform float vignette_strength = 0.62;
uniform float grain_strength = 0.045;
float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}
void fragment() {
	vec2 uv = UV - 0.5;
	uv.x *= 1.15;
	float d = dot(uv, uv);
	float v = smoothstep(0.10, 0.55, d) * vignette_strength;
	float n = hash(floor(FRAGCOORD.xy * 0.5) + floor(TIME * 24.0) * 17.0);
	float g = grain_strength * (1.0 - v);
	float a = v + g * (1.0 - v);
	vec3 rgb = (vec3(n) * g * (1.0 - v)) / max(a, 0.0001);
	COLOR = vec4(rgb, a);
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	r.material = m
	add_child(r)
