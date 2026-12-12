shader_type canvas_item;

// 0.0 = normal sprite colours, 1.0 = solid white.
// The enemy tweens this to white and back when it takes damage.
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0);

void fragment() {
	// COLOR already contains the texture multiplied by the CanvasItem's modulate.
	COLOR = vec4(mix(COLOR.rgb, flash_color.rgb, flash_amount), COLOR.a);
}
