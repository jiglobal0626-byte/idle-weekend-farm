extends RefCounted

const Automation = preload("res://scripts/farm_automation.gd")
const Clock = preload("res://scripts/farm_clock.gd")
const Orders = preload("res://scripts/farm_orders.gd")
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

const PROGRESS_DEFAULTS := {"sown": 0, "harvested": 0, "goal_step": 0}
const GOALS := [
	{"title": "씨앗 첫 구매", "hint": "씨앗 가게에서 씨앗 한 봉지를 사세요", "reward": 500},
	{"title": "밭 4구역에 파종", "hint": "빈 밭 한 번에 심기를 이용해 보세요", "reward": 1500},
	{"title": "작물 16개 수확", "hint": "성장하면 익은 작물 모두 수확을 누르세요", "reward": 2000},
	{"title": "판매 정산 5,000원", "hint": "판매소에서 수확한 작물을 판매하세요", "reward": 2500},
	{"title": "밭 5구역 운영", "hint": "주말농장에서 추가 밭을 임대하세요", "reward": 3500},
	{"title": "내 농장 구매", "hint": "경영 탭에서 대출과 토지 구매를 이용하세요", "reward": 6000},
	{"title": "직원 고용", "hint": "경영 탭에서 내 농장 수확 직원을 고용하세요", "reward": 4000},
]

const ORDER_DEFAULTS := {"quality_upgrade": false, "cooling_since": -1, "orders_done": 0, "orders_failed": 0}

var data: Dictionary


func _init(saved: Dictionary, now_ms: int) -> void:
	data = saved
	if not data.is_empty():
		data.merge(BUSINESS_DEFAULTS)
		data.merge(PROGRESS_DEFAULTS)
		_init_orders()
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
	data.merge(PROGRESS_DEFAULTS)
	for crop in Crops.IDS:
		data.seeds[crop] = 0
		data.produce[crop] = 0
	_init_orders()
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
	for field in PROGRESS_DEFAULTS:
		var value: Variant = saved.get(field, 0)
		if not value is int or value < 0:
			return false
	if saved.get("goal_step", 0) > GOALS.size():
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
		var quality: Variant = plot.get("quality", 1)
		if not quality is int or quality not in [1, 2]:
			return false
		var growth: Variant = plot.get("growth_ms", 1)
		if not growth is int or growth <= 0:
			return false
	return Orders.valid(saved) and Automation.valid(saved)


func advance(elapsed_ms: int, checkpoint_ms: int) -> int:
	return Automation.advance(self, elapsed_ms, checkpoint_ms)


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
	data.sown += 1
	data.seeds[crop] -= 1
	data.plots[index] = {"crop": crop, "planted_ms": data.farm_ms, "growth_ms": next_growth_ms(crop), "quality": 2 if data.quality_upgrade else 1}
	return true


func next_growth_ms(crop: StringName) -> int:
	return Crops.duration_ms(crop, data.net_sales)


func remaining_ms(index: int) -> int:
	var plot: Dictionary = data.plots[index]
	if plot.is_empty():
		return 0
	return maxi(0, plot.planted_ms + plot.growth_ms - data.farm_ms)


func harvest(index: int, automatic := false) -> bool:
	if not _has_plot(index) or data.plots[index].is_empty() or remaining_ms(index) > 0:
		return false
	var crop: StringName = data.plots[index].crop
	var plot: Dictionary = data.plots[index]
	var picked_ms: int = plot.planted_ms + plot.growth_ms if automatic else data.farm_ms
	data.batches[crop].append({"quantity": Crops.DATA[crop].yield, "harvest_ms": picked_ms, "quality": plot.get("quality", 1)})
	data.harvested += Crops.DATA[crop].yield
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
			data.batches[id] = []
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


func goal_progress() -> Vector2i:
	match data.goal_step:
		0:
			var seeds := 0
			for crop in Crops.IDS:
				seeds += data.seeds[crop]
			return Vector2i(1 if seeds > 0 or data.sown > 0 or data.net_sales > 0 else 0, 1)
		1: return Vector2i(data.sown, 4)
		2: return Vector2i(data.harvested, 16)
		3: return Vector2i(data.net_sales, 5000)
		4: return Vector2i(rented_count(), 5)
		5: return Vector2i(1 if data.land_owned else 0, 1)
		6: return Vector2i(1 if data.employee else 0, 1)
	return Vector2i.ZERO


func claim_goal() -> bool:
	if data.goal_step >= GOALS.size():
		return false
	var progress := goal_progress()
	if progress.x < progress.y:
		return false
	data.cash += GOALS[data.goal_step].reward
	data.goal_step += 1
	return true


func batch_count(crop: StringName, start: int, count: int) -> int:
	if not Crops.DATA.has(crop) or start < 0 or count <= 0 or start + count > data.plots.size():
		return 0
	var empty := 0
	for index in range(start, start + count):
		if data.plots[index].is_empty():
			empty += 1
	return mini(empty, data.seeds[crop] + int(data.cash / Crops.DATA[crop].seed))


func sow_all(crop: StringName, start: int, count: int) -> bool:
	var amount := batch_count(crop, start, count)
	if amount == 0:
		return false
	for index in range(start, start + count):
		if amount == 0:
			break
		if not data.plots[index].is_empty():
			continue
		if data.seeds[crop] == 0:
			buy(crop)
		plant(index, crop)
		amount -= 1
	return true


func harvest_all(start: int, count: int) -> bool:
	if start < 0 or count <= 0 or start + count > data.plots.size():
		return false
	var changed := false
	for index in range(start, start + count):
		if harvest(index):
			changed = true
	return changed


func _init_orders() -> void:
	data.merge(ORDER_DEFAULTS)
	data.merge(Automation.DEFAULTS)
	if not data.has("shipment"):
		data.shipment = {}
	if not data.has("order"):
		data.order = {}
	if not data.has("batches"):
		data.batches = {}
		for crop in Crops.IDS:
			data.batches[crop] = []
			if data.produce[crop] > 0:
				data.batches[crop].append({"quantity": data.produce[crop], "harvest_ms": data.farm_ms, "quality": 1})


func improve_quality() -> bool:
	if data.quality_upgrade or data.net_sales == 0 or data.cash < Orders.QUALITY_COST:
		return false
	data.cash -= Orders.QUALITY_COST
	data.quality_upgrade = true
	return true


func buy_cooling() -> bool:
	if data.cooling_since >= 0 or data.net_sales == 0 or data.cash < Orders.COOLING_COST:
		return false
	data.cash -= Orders.COOLING_COST
	data.cooling_since = data.farm_ms
	return true


func order_duration(index: int) -> int:
	var spec: Dictionary = Orders.SPECS[index]
	return maxi(spec.minutes * 60000, next_growth_ms(spec.crop) * 2 + 60000)


func accept_order(index: int) -> bool:
	if index < 0 or index >= Orders.SPECS.size() or not data.order.is_empty() or data.net_sales == 0:
		return false
	var spec: Dictionary = Orders.SPECS[index]
	if spec.quality == 2 and not data.quality_upgrade:
		return false
	data.order = {"index": index, "due_ms": data.farm_ms + order_duration(index)}
	return true


func _expire_order() -> void:
	if not data.order.is_empty() and data.farm_ms >= data.order.due_ms:
		data.orders_failed += 1
		data.order = {}


func eligible(crop: StringName, quality: int, freshness: int, when_ms := -1) -> int:
	var amount := 0
	for batch in data.batches[crop]:
		if batch.quality >= quality and Orders.freshness(batch, data.farm_ms if when_ms < 0 else when_ms, data.cooling_since) >= freshness:
			amount += batch.quantity
	return amount


func order_ready() -> bool:
	if data.order.is_empty() or data.farm_ms >= data.order.due_ms:
		return false
	var spec: Dictionary = Orders.SPECS[data.order.index]
	return eligible(spec.crop, spec.quality, spec.freshness) >= spec.quantity


func order_base(index: int) -> int:
	var spec: Dictionary = Orders.SPECS[index]
	return int((Crops.DATA[spec.crop].price - Crops.unit_fee(spec.crop)) * spec.quantity * 125 / 100)


func order_bonus(when_ms := -1) -> bool:
	if data.order.is_empty():
		return false
	var spec: Dictionary = Orders.SPECS[data.order.index]
	return eligible(spec.crop, 2, 90, when_ms) >= spec.quantity


func order_reward(when_ms := -1) -> int:
	if data.order.is_empty():
		return 0
	var base := order_base(data.order.index)
	return base + int(base / 5) if order_bonus(when_ms) else base


func _consume_order(when_ms: int) -> void:
	var spec: Dictionary = Orders.SPECS[data.order.index]
	var bonus := order_bonus(when_ms)
	var quality: int = 2 if bonus else spec.quality
	var freshness: int = 90 if bonus else spec.freshness
	var remaining: int = spec.quantity
	for batch in data.batches[spec.crop]:
		if batch.quality < quality or Orders.freshness(batch, when_ms, data.cooling_since) < freshness:
			continue
		var used := mini(remaining, batch.quantity)
		batch.quantity -= used
		remaining -= used
		if remaining == 0:
			break
	data.batches[spec.crop] = data.batches[spec.crop].filter(func(batch: Dictionary) -> bool: return batch.quantity > 0)
	data.produce[spec.crop] -= spec.quantity


func deliver_order() -> bool:
	# Immediate handover is retained for core settlement tests; gameplay dispatches a shipment.
	if not order_ready():
		return false
	var reward := order_reward()
	_consume_order(data.farm_ms)
	data.cash += reward
	data.net_sales += reward
	data.orders_done += 1
	data.order = {}
	return true


func can_send_order() -> bool:
	if not data.shipment.is_empty() or data.order.is_empty():
		return false
	var arrival: int = data.farm_ms + Automation.SHIPPING_MS
	if arrival >= data.order.due_ms:
		return false
	var spec: Dictionary = Orders.SPECS[data.order.index]
	return eligible(spec.crop, spec.quality, spec.freshness, arrival) >= spec.quantity


func send_order() -> bool:
	if not can_send_order():
		return false
	var arrival: int = data.farm_ms + Automation.SHIPPING_MS
	var reward: int = order_reward(arrival) - Automation.SHIPPING_FEE
	var index: int = data.order.index
	_consume_order(arrival)
	data.order = {}
	data.shipment = {"index": index, "arrival_ms": arrival, "reward": reward}
	return true


func buy_packhouse() -> bool:
	if data.packhouse or data.net_sales == 0 or data.cash < Automation.PACKHOUSE_COST:
		return false
	data.cash -= Automation.PACKHOUSE_COST
	data.packhouse = true
	return true


func set_auto_crop(crop: StringName) -> bool:
	if not data.employee or (crop != &"" and not Crops.DATA.has(crop)):
		return false
	data.auto_crop = crop
	return true


func toggle_auto_sell() -> bool:
	if not data.packhouse:
		return false
	data.auto_sell = not data.auto_sell
	return true


func toggle_auto_ship() -> bool:
	if not data.packhouse:
		return false
	data.auto_ship = not data.auto_ship
	return true


func cancel_order() -> bool:
	if data.order.is_empty():
		return false
	data.order = {}
	data.orders_failed += 1
	return true


func stock_description(crop: StringName) -> String:
	if data.produce[crop] == 0:
		return "0개 보유"
	var fresh := 100
	var premium := 0
	for batch in data.batches[crop]:
		fresh = mini(fresh, Orders.freshness(batch, data.farm_ms, data.cooling_since))
		if batch.quality == 2:
			premium += batch.quantity
	return "%d개 · 우수 %d개\n최저 신선도 %d%%" % [data.produce[crop], premium, fresh]
