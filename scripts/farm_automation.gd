extends RefCounted

const Crops = preload("res://scripts/crops.gd")
const Orders = preload("res://scripts/farm_orders.gd")
const Clock = preload("res://scripts/farm_clock.gd")
const PACKHOUSE_COST := 18000
const RESERVE := 10000
const LABOR := 80
const SHIPPING_MS := 20000
const SHIPPING_FEE := 150
const CATCHUP_MS := 8 * 60 * 60 * 1000
const DEFAULTS := {"auto_crop": &"", "packhouse": false, "auto_sell": false, "auto_ship": false, "automation_spent": 0, "labor_spent": 0, "shipping_fees": 0}


static func valid(saved: Dictionary) -> bool:
	var crop: Variant = saved.get("auto_crop", &"")
	if not (crop is String or crop is StringName) or (crop != "" and not Crops.DATA.has(StringName(crop))):
		return false
	if crop != "" and not saved.get("employee", false):
		return false
	for key in ["packhouse", "auto_sell", "auto_ship"]:
		if not saved.get(key, false) is bool:
			return false
	if (saved.get("auto_sell", false) or saved.get("auto_ship", false)) and not saved.get("packhouse", false):
		return false
	for key in ["automation_spent", "labor_spent", "shipping_fees"]:
		var value: Variant = saved.get(key, 0)
		if not value is int or value < 0:
			return false
	if saved.get("labor_spent", 0) > saved.get("automation_spent", 0):
		return false
	var shipment: Variant = saved.get("shipment", {})
	if not shipment is Dictionary:
		return false
	if not shipment.is_empty():
		for key in ["index", "arrival_ms", "reward"]:
			if not shipment.get(key) is int or shipment[key] < 0:
				return false
		if shipment.index >= Orders.SPECS.size():
			return false
		var spec: Dictionary = Orders.SPECS[shipment.index]
		var base := int((Crops.DATA[spec.crop].price - Crops.unit_fee(spec.crop)) * spec.quantity * 125 / 100)
		if shipment.reward not in [base - SHIPPING_FEE, base + int(base / 5) - SHIPPING_FEE] or shipment.arrival_ms > saved.farm_ms + SHIPPING_MS:
			return false
	return true


static func advance(farm: RefCounted, elapsed_ms: int, checkpoint_ms: int) -> int:
	var start: int = farm.data.farm_ms
	var target: int = start + maxi(0, elapsed_ms)
	var end: int = mini(target, start + CATCHUP_MS)
	var paid := settle(farm)
	work(farm)
	while farm.data.farm_ms < end:
		var now: int = farm.data.farm_ms
		var next: int = mini(end, (farm.data.salary_periods + 1) * Clock.PAY_PERIOD_MS)
		if farm.data.employee:
			for index in range(farm.rented_count(), farm.data.plots.size()):
				var plot: Dictionary = farm.data.plots[index]
				if not plot.is_empty():
					var ready: int = plot.planted_ms + plot.growth_ms
					if ready > now:
						next = mini(next, ready)
		if not farm.data.order.is_empty():
			next = mini(next, farm.data.order.due_ms)
		if not farm.data.shipment.is_empty():
			next = mini(next, farm.data.shipment.arrival_ms)
		farm.data.farm_ms = maxi(now + 1, next)
		paid += settle(farm)
		work(farm)
	if target > end:
		farm.data.farm_ms = target
		paid += settle(farm)
	farm.data.wall_ms = checkpoint_ms
	return paid


static func settle(farm: RefCounted) -> int:
	@warning_ignore("integer_division")
	var periods: int = farm.data.farm_ms / Clock.PAY_PERIOD_MS
	var pay: int = (periods - farm.data.salary_periods) * farm.SALARY
	farm.data.salary_periods = periods
	farm.data.cash += pay
	if not farm.data.shipment.is_empty() and farm.data.shipment.arrival_ms <= farm.data.farm_ms:
		var reward: int = farm.data.shipment.reward
		farm.data.shipment = {}
		farm.data.cash += reward
		farm.data.net_sales += reward
		farm.data.orders_done += 1
		farm.data.shipping_fees += SHIPPING_FEE
	farm._expire_order()
	if farm.data.employee:
		for index in range(farm.rented_count(), farm.data.plots.size()):
			farm.harvest(index, true)
	return pay


static func work(farm: RefCounted) -> void:
	if farm.data.packhouse:
		if farm.data.auto_ship:
			farm.send_order()
		if farm.data.auto_sell and farm.data.order.is_empty():
			farm.sell()
	if not farm.data.employee or farm.data.auto_crop == &"":
		return
	var crop: StringName = farm.data.auto_crop
	for index in range(farm.rented_count(), farm.data.plots.size()):
		if not farm.data.plots[index].is_empty():
			continue
		var seed_cost: int = 0 if farm.data.seeds[crop] > 0 else Crops.DATA[crop].seed
		if farm.data.cash < RESERVE + seed_cost + LABOR:
			break
		if seed_cost > 0:
			farm.buy(crop)
		farm.data.cash -= LABOR
		farm.data.automation_spent += seed_cost + LABOR
		farm.data.labor_spent += LABOR
		farm.plant(index, crop)
