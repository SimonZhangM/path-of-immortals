shader_type canvas_item;

void vertex() {
	// Shift the glyphs one render pixel at every map zoom.
	float pixels_per_unit = length((CANVAS_MATRIX * MODEL_MATRIX)[1].xy);
	VERTEX.y += 1.0 / max(pixels_per_unit, 0.0001);
}
