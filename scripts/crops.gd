extends RefCounted

const IDS := [&"lettuce", &"potato", &"cabbage", &"scallion"]
const DATA := {
	&"lettuce": {"name": "상추", "seed": 800, "growth_seconds": [15, 45, 120, 240], "yield": 4, "price": 430, "color": Color("#67994b")},
	&"potato": {"name": "감자", "seed": 1500, "growth_seconds": [25, 75, 240, 480], "yield": 5, "price": 710, "color": Color("#ce9d52")},
	&"cabbage": {"name": "배추", "seed": 2600, "growth_seconds": [35, 115, 360, 720], "yield": 5, "price": 1100, "color": Color("#89a450")},
	&"scallion": {"name": "대파", "seed": 3400, "growth_seconds": [45, 180, 600, 1200], "yield": 6, "price": 1280, "color": Color("#477c60")},
}
const FEE_PERCENT := 15


# Each threshold advances the timing for the next planting.
const SALES_MILESTONES := [5000, 20000, 60000]


static func duration_ms(crop: StringName, net_sales := 0) -> int:
	var stage := 0
	for milestone in SALES_MILESTONES:
		if net_sales < milestone:
			break
		stage += 1
	return DATA[crop].growth_seconds[stage] * 1000


static func unit_fee(crop: StringName) -> int:
	@warning_ignore("integer_division")
	var fee: int = (DATA[crop].price * FEE_PERCENT + 99) / 100
	return fee
