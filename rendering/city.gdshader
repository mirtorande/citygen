shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;

// CUSTOM0 = (from_year, to_year, building_id, era_code)
//   era_code = construction_era * 16 + version_era; < 0 for terrain (never era-coloured)
// UV      = pattern coordinates (1 unit = one 16×16 tile)
// UV2     = (palette index 0..63, pattern layer)
uniform float year = 0.0;
uniform float selected_id = -1.0;
uniform int mode = 0;               // 0 materials, 1 construction era, 2 era of current version
uniform vec4 era_colors[16];
uniform vec4 palette[64];           // linear colours, index = family * 4 + shade
uniform sampler2DArray patterns : filter_nearest, repeat_enable;

varying flat int v_index;
varying flat int v_layer;
varying flat int v_era;             // -1: use materials
varying flat int v_selected;

void vertex() {
	if (year < CUSTOM0.x || year >= CUSTOM0.y) {
		VERTEX = vec3(0.0);         // collapse: element not standing in this year
	}
	v_index = int(UV2.x + 0.5);
	v_layer = int(UV2.y + 0.5);
	v_era = -1;
	if (CUSTOM0.w >= 0.0 && mode == 1) {
		v_era = int(floor(CUSTOM0.w / 16.0 + 0.01));
	} else if (CUSTOM0.w >= 0.0 && mode == 2) {
		v_era = int(mod(CUSTOM0.w + 0.01, 16.0));
	}
	v_selected = (selected_id >= 0.0 && abs(CUSTOM0.z - selected_id) < 0.5) ? 1 : 0;
}

void fragment() {
	vec3 col;
	if (v_era >= 0) {
		col = era_colors[v_era].rgb;
	} else {
		int index = v_index;
		// Pattern only while a texel covers at least ~1.5 screen pixels (no moiré far away).
		float texels = max(length(dFdx(UV)), length(dFdy(UV))) * 16.0;
		if (texels < 0.66) {
			vec4 t = texture(patterns, vec3(UV, float(v_layer)));
			int fixed_index = int(t.g * 255.0 + 0.5) - 1;
			if (fixed_index >= 0) {
				index = fixed_index;
			} else {
				int step = int(t.r * 2.0 + 0.5) - 1;
				int family = index / 4;
				int shade = clamp(index - family * 4 + step, 0, 3);
				index = family * 4 + shade;
			}
		}
		col = palette[index].rgb;
	}
	if (v_selected == 1) {
		col = mix(col, vec3(1.0, 0.85, 0.2), 0.65);
	}
	ALBEDO = col;
	ROUGHNESS = 1.0;
}
