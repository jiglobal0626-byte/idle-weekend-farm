extends RefCounted

const Clock = preload("res://scripts/farm_clock.gd")
const Crops = preload("res://scripts/crops.gd")
const OPENING_CASH := 24000
const SALARY := 12000
const INITIAL_PLOTS := 4
const RENT_PRICES := [6500, 11000, 17000, 24000]

const LOAN := 30000
const LOAN_DUE := 33000
const LAND_PRICE := 48000
const HIRE_COST := 8500
const OWNED_PLOTS := 2
const BUSINESS_DEFAULTS := {"loan_used": false, "debt": 0, "land_owned": false, "employee": false}

var data: Dictionary


func _init(saved: Dictionary, now_ms: int) -> void:
	data = saved
	if not data.is_empty():
		data.merge(BUSINESS_DEFAULTS)
		for plot in data.plots:
			if not plot.is_empty() and not plot.has("growth_ms"):
				plot.growth_ms = next_growth_ms(plot.crop)
		return
	data = {
		"cash": OPENING_CASH,
		"farm_ms": 0,
		"wall_ms": now_ms,
		"salary_periods": 0,
		"net_sales": 0,
		"seeds": {},
		"produce": {},
		"plots": [],
	}
	data.merge(BUSINESS_DEFAULTS)
	for crop in Crops.IDS:
		data.seeds[crop] = 0
		data.produce[crop] = 0
	for index in range(INITIAL_PLOTS):
		data.plots.append({})


static func is_valid(saved: Variant) -> bool:
	if not saved is Dictionary:
		return false
	for field in ["cash", "farm_ms", "wall_ms", "salary_periods", "net_sales"]:
		if not saved.get(field) is int or saved[field] < 0:
			return false
	@warning_ignore("integer_division")
	if saved.salary_periods != int(saved.farm_ms / Clock.PAY_PERIOD_MS):
		return false
	for field in ["seeds", "produce"]:
		if not saved.get(field) is Dictionary:
			return false
		for crop in Crops.IDS:
			if not saved[field].get(crop) is int or saved[field][crop] < 0:
				return false
	for flag in ["loan_used", "land_owned", "employee"]:
		if not saved.get(flag, false) is bool:
			return false
	var debt: Variant = saved.get("debt", 0)
	if not debt is int or debt < 0 or debt > LOAN_DUE:
		return false
	if (debt > 0 and not saved.get("loan_used", false)) or (saved.get("employee", false) and not saved.get("land_owned", false)):
		return false
	var owned := OWNED_PLOTS if saved.get("land_owned", false) else 0
	if not saved.get("plots") is Array or saved.plots.size() < INITIAL_PLOTS + owned \
			or saved.plots.size() > INITIAL_PLOTS + RENT_PRICES.size() + owned:
		return false
	for plot in saved.plots:
		if not plot is Dictionary:
			return false
		if plot.is_empty():
			continue
		if not Crops.DATA.has(plot.get("crop")) or not plot.get("planted_ms") is int \
				or plot.planted_ms < 0 or plot.planted_ms > saved.farm_ms:
			return false
		var growth: Variant = plot.get("growth_ms", 1)
		if not growth is int or growth <= 0:
			return false
	return true


func advance(elapsed_ms: int, checkpoint_ms: int) -> int:
	data.wall_ms = checkpoint_ms
	data.farm_ms += maxi(0, elapsed_ms)
	@warning_ignore("integer_division")
	var periods: int = data.farm_ms / Clock.PAY_PERIOD_MS
	var pay: int = (periods - data.salary_periods) * SALARY
	data.salary_periods = periods
	data.cash += pay
	if data.employee:
		for index in range(rented_count(), data.plots.size()):
			harvest(index)
	return pay


func buy(crop: StringName) -> bool:
	if not Crops.DATA.has(crop):
		return false
	var price: int = Crops.DATA[crop].seed
	if data.cash < price:
		return false
	data.cash -= price
	data.seeds[crop] += 1
	return true


func plant(index: int, crop: StringName) -> bool:
	if not _has_plot(index) or not data.plots[index].is_empty() or data.seeds.get(crop, 0) < 1:
		return false
	data.seeds[crop] -= 1
	data.plots[index] = {"crop": crop, "planted_ms": data.farm_ms, "growth_ms": next_growth_ms(crop)}
	return true


func next_growth_ms(crop: StringName) -> int:
	return Crops.duration_ms(crop, data.net_sales)


func remaining_ms(index: int) -> int:
	var plot: Dictionary = data.plots[index]
	if plot.is_empty():
		return 0
	return maxi(0, plot.planted_ms + plot.growth_ms - data.farm_ms)


func harvest(index: int) -> bool:
	if not _has_plot(index) or data.plots[index].is_empty() or remaining_ms(index) > 0:
		return false
	var crop: StringName = data.plots[index].crop
	data.produce[crop] += Crops.DATA[crop].yield
	data.plots[index] = {}
	return true


func quote(crop: StringName = &"") -> Vector2i:
	var total := Vector2i.ZERO
	for id in Crops.IDS:
		if crop != &"" and crop != id:
			continue
		var count: int = data.produce[id]
		total.x += count * Crops.DATA[id].price
		total.y += count * Crops.unit_fee(id)
	return total


func sell(crop: StringName = &"") -> bool:
	var receipt := quote(crop)
	if receipt.x == 0:
		return false
	for id in Crops.IDS:
		if crop == &"" or crop == id:
			data.produce[id] = 0
	var net := receipt.x - receipt.y
	data.cash += net
	data.net_sales += net
	return true


func next_rent() -> int:
	var rented := rented_count() - INITIAL_PLOTS
	return RENT_PRICES[rented] if rented < RENT_PRICES.size() else 0


func rent() -> bool:
	var price := next_rent()
	if price == 0 or data.net_sales == 0 or data.cash < price:
		return false
	data.cash -= price
	data.plots.insert(rented_count(), {})
	return true


func _has_plot(index: int) -> bool:
	return index >= 0 and index < data.plots.size()


func rented_count() -> int:
	return data.plots.size() - (OWNED_PLOTS if data.land_owned else 0)


func borrow() -> bool:
	if data.loan_used or data.net_sales == 0:
		return false
	data.loan_used = true
	data.debt = LOAN_DUE
	data.cash += LOAN
	return true


func repayment() -> int:
	return mini(5000, data.debt)


func repay() -> bool:
	var amount := repayment()
	if amount <= 0 or data.cash < amount:
		return false
	data.cash -= amount
	data.debt -= amount
	return true


func buy_land() -> bool:
	if data.land_owned or data.net_sales == 0 or data.cash < LAND_PRICE:
		return false
	data.cash -= LAND_PRICE
	data.land_owned = true
	for index in range(OWNED_PLOTS):
		data.plots.append({})
	return true


func hire() -> bool:
	if not data.land_owned or data.employee or data.cash < HIRE_COST:
		return false
	data.cash -= HIRE_COST
	data.employee = true
	return true
