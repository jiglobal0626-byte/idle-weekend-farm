extends RefCounted

const IDS := [&"lettuce", &"potato", &"cabbage", &"scallion"]
const DATA := {
	&"lettuce": {"name": "상추", "seed": 800, "minutes": 8, "yield": 4, "price": 430, "color": Color("#67994b")},
	&"potato": {"name": "감자", "seed": 1500, "minutes": 20, "yield": 5, "price": 710, "color": Color("#ce9d52")},
	&"cabbage": {"name": "배추", "seed": 2600, "minutes": 38, "yield": 5, "price": 1100, "color": Color("#89a450")},
	&"scallion": {"name": "대파", "seed": 3400, "minutes": 60, "yield": 6, "price": 1280, "color": Color("#477c60")},
}
const FEE_PERCENT := 15


static func duration_ms(crop: StringName) -> int:
	return DATA[crop].minutes * 60 * 1000


static func unit_fee(crop: StringName) -> int:
	@warning_ignore("integer_division")
	var fee: int = (DATA[crop].price * FEE_PERCENT + 99) / 100
	return fee
