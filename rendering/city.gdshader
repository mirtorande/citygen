shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;

// CUSTOM0 = (from_year, to_year, building_id, era_code)
// era_code = construction_era * 16 + version_era  (indices into Eras.LIST)
uniform float year = 0.0;
uniform float selected_id = -1.0;
uniform int mode = 0;               // 0 materials, 1 construction era, 2 era of current version
uniform vec4 era_colors[16];

varying vec4 v_color;

void vertex() {
	if (year < CUSTOM0.x || year >= CUSTOM0.y) {
		VERTEX = vec3(0.0);         // collapse: element not standing in this year
	}
	v_color = COLOR;
	if (mode == 1) {
		v_color = era_colors[int(floor(CUSTOM0.w / 16.0 + 0.01))];
	} else if (mode == 2) {
		v_color = era_colors[int(mod(CUSTOM0.w + 0.01, 16.0))];
	}
	if (selected_id >= 0.0 && abs(CUSTOM0.z - selected_id) < 0.5) {
		v_color = mix(v_color, vec4(1.0, 0.85, 0.2, 1.0), 0.65);
	}
}

void fragment() {
	ALBEDO = v_color.rgb;
	ROUGHNESS = 1.0;
}
