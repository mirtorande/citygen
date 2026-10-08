class_name CityParams
## Generator inputs. Forces are 0..1 user biases added to each era's own bias.


static func defaults() -> Dictionary:
	return {
		seed = 1234,
		start_year = -1000,
		end_year = 2025,
		river = true,
		hill = true,
		coast = false,
		mercantile = 0.5,
		political = 0.5,
		religious = 0.5,
	}
