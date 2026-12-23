extends RefCounted

const SPECS := [
	{"client": "동네 샐러드 가게", "crop": &"lettuce", "quantity": 8, "quality": 1, "freshness": 70, "minutes": 5},
	{"client": "회사 구내식당", "crop": &"potato", "quantity": 10, "quality": 1, "freshness": 60, "minutes": 8},
	{"client": "우리 동네 김치집", "crop": &"cabbage", "quantity": 10, "quality": 2, "freshness": 80, "minutes": 12},
	{"client": "주말 국밥집", "crop": &"scallion", "quantity": 12, "quality": 2, "freshness": 75, "minutes": 15},
]
const QUALITY_COST := 6500
const COOLING_COST := 12000
const SHELF_MS := 60 * 60 * 1000


static func freshness(batch: Dictionary, now_ms: int, cooling_since: int) -> int:
	var age: int = maxi(0, now_ms - batch.harvest_ms)
	if cooling_since >= 0:
		var cooled: int = maxi(0, now_ms - maxi(batch.harvest_ms, cooling_since))
		age -= int(cooled / 2)
	return maxi(0, 100 - int(age * 100 / SHELF_MS))


static func valid(saved: Dictionary) -> bool:
	if not saved.get("quality_upgrade", false) is bool:
		return false
	var cooling: Variant = saved.get("cooling_since", -1)
	if not cooling is int or cooling < -1 or cooling > saved.farm_ms:
		return false
	for key in ["orders_done", "orders_failed"]:
		var value: Variant = saved.get(key, 0)
		if not value is int or value < 0:
			return false
	var order: Variant = saved.get("order", {})
	if not order is Dictionary:
		return false
	if not order.is_empty():
		var index: Variant = order.get("index")
		var due: Variant = order.get("due_ms")
		if not index is int or index < 0 or index >= SPECS.size() or not due is int or due < 0:
			return false
	if not saved.has("batches"):
		return true
	if not saved.batches is Dictionary:
		return false
	for crop in saved.produce:
		var lots: Variant = saved.batches.get(crop)
		if not lots is Array:
			return false
		var total := 0
		for lot in lots:
			if not lot is Dictionary:
				return false
			for field in ["quantity", "harvest_ms", "quality"]:
				if not lot.get(field) is int:
					return false
			if lot.quantity <= 0 or lot.harvest_ms < 0 or lot.harvest_ms > saved.farm_ms or lot.quality not in [1, 2]:
				return false
			total += lot.quantity
		if total != saved.produce[crop]:
			return false
	return true
