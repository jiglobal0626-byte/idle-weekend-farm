extends Control

const FarmMap = preload("res://scripts/farm_map.gd")
const Clock = preload("res://scripts/farm_clock.gd")
const Crops = preload("res://scripts/crops.gd")
const Farm = preload("res://scripts/farm_state.gd")
const Automation = preload("res://scripts/farm_automation.gd")
const Orders = preload("res://scripts/farm_orders.gd")
const Save = preload("res://scripts/farm_save.gd")
const FONT = preload("res://assets/WeekendSans.otf")

const INK := Color("#403428")
const MUTED := Color("#78624d")
const GREEN := Color("#287454")
const PAPER := Color("#fff2d6")
const CARD := Color("#fffbee")
const WHITE := Color("#fffdf4")
const LINE := Color("#ebcfa0")
const SAVE_INTERVAL_MS := 10000
const TAB_NAMES := ["농장", "씨앗 가게", "판매소", "경영", "납품"]

var farm
var saves
var clock
var speed := 1
var dev := false
var selected := &"lettuce"
var page := 0
var paused := false
var last_save_tick := 0
var last_refresh_tick := 0
var farm_map
var auto_crop_picker: OptionButton
var automation_status: Label
var packhouse_button: Button
var auto_sell_button: Button
var auto_ship_button: Button
var shipment_text: Label
var quality_button: Button
var cooling_button: Button
var order_text: Label
var delivery_button: Button
var cancel_button: Button
var offer_views: Array[Dictionary] = []
var goal_text: Label
var goal_button: Button
var batch_plant: Button
var batch_harvest: Button
var selected_plot := 0
var owned_view := false
var business_status: Label
var loan_button: Button
var repay_button: Button
var land_button: Button
var hire_button: Button
var plot_title: Label
var plot_timing: Label
var plot_action: Button
var crop_views: Dictionary = {}
var tabs: Array[Button] = []
var footer: Label
var wallet: Label
var day_clock: Label
var salary_eta: Label
var seed_picker: OptionButton
var rent_button: Button
var sale_button: Button
var receipt_label: Label
var scroll: ScrollContainer
var content: VBoxContainer


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	dev = "--dev" in OS.get_cmdline_user_args()
	var save_path := "user://developer" if dev else "user://"
	if dev:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(save_path))
	if saves == null:
		saves = Save.new(save_path)
	var tick := Time.get_ticks_msec()
	var wall := Clock.unix_ms()
	farm = Farm.new(saves.read(), wall)
	clock = Clock.new(farm.data.wall_ms, tick)
	var offline_ms: int = clock.offline_elapsed(wall)
	var paid: int = farm.advance(offline_ms, clock.wall_ms)
	_build()
	_open_page(0)
	var ready_count := 0
	for index in range(farm.data.plots.size()):
		if not farm.data.plots[index].is_empty() and farm.remaining_ms(index) == 0:
			ready_count += 1
	if offline_ms >= 1000:
		var notice := "자리 비운 시간 %s · 수확 가능 %d구역" % [_duration(offline_ms), ready_count]
		if paid > 0:
			notice += " · 월급 " + _money(paid)
		_set_status(notice)
	if not _save(tick):
		return
	if saves.recovered:
		_set_status("직전 정상 저장을 불러왔어요.")


func _process(_delta: float) -> void:
	if paused or not is_instance_valid(footer) or saves.blocked:
		return
	var tick := Time.get_ticks_msec()
	if tick - last_refresh_tick < 250:
		return
	_sample(tick)
	last_refresh_tick = tick
	_refresh()


func _notification(what: int) -> void:
	if not is_instance_valid(footer) or saves.blocked:
		return
	match what:
		NOTIFICATION_WM_CLOSE_REQUEST:
			_checkpoint()
		NOTIFICATION_APPLICATION_PAUSED:
			_checkpoint()
			paused = true
		NOTIFICATION_APPLICATION_RESUMED:
			if paused:
				var tick := Time.get_ticks_msec()
				_sample(tick, 1)
				_save(tick)
				paused = false
				_refresh()


func _checkpoint() -> void:
	var tick := Time.get_ticks_msec()
	_sample(tick, 1 if paused else speed)
	_save(tick)


func _sample(tick: int, rate := 0) -> void:
	var elapsed: int = clock.sample(Clock.unix_ms(), tick, speed if rate == 0 else rate)
	var pay: int = farm.advance(elapsed, clock.wall_ms)
	if pay > 0:
		_set_status("월급 " + _money(pay) + " 입금")
	if pay > 0 or tick - last_save_tick >= SAVE_INTERVAL_MS:
		_save(tick)


func _save(tick: int) -> bool:
	last_save_tick = tick
	if saves.write(farm.data):
		return true
	var notice := "저장 파일을 읽을 수 없어요. 기존 파일을 보존했어요." if saves.blocked else "저장 실패 · 저장 공간을 확인해 주세요."
	_set_status(notice)
	return false


func _act(action: Callable, success: String, failure: String) -> bool:
	if saves.blocked:
		return false
	var tick := Time.get_ticks_msec()
	_sample(tick)
	var snapshot: Dictionary = farm.data.duplicate(true)
	if not action.call():
		_set_status(failure)
		_refresh()
		return false
	if not _save(tick):
		farm.data = snapshot
		_refresh()
		return false
	_set_status(success)
	_refresh()
	return true


func _build() -> void:
	var farm_theme := Theme.new()
	farm_theme.default_font = FONT
	farm_theme.default_font_size = 16
	theme = farm_theme

	var background := ColorRect.new()
	background.color = PAPER
	background.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	background.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(background)
	var viewport_center := CenterContainer.new()
	viewport_center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(viewport_center)
	var layout := _column(null, 9)
	viewport_center.add_child(layout)
	viewport_center.resized.connect(func() -> void:
		layout.custom_minimum_size = Vector2(minf(viewport_center.size.x - 20, 500), viewport_center.size.y - 20)
	)
	layout.custom_minimum_size = Vector2(minf(size.x - 20, 500), size.y - 20)

	var stats := _row(layout, 12)
	var balance := _card(stats, 6)
	balance.get_parent().get_parent().size_flags_horizontal = SIZE_EXPAND_FILL
	var account := _row(balance, 6)
	_badge(account, 9, 30)
	wallet = _label(account, "", 21, INK)
	wallet.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var calendar := _column(stats, 0)
	day_clock = _label(calendar, "", 14, INK)
	salary_eta = _label(calendar, "", 12, MUTED)

	var goal_card := _row(_card(layout, 6), 4)
	goal_text = _label(goal_card, "", 13, INK)
	goal_text.size_flags_horizontal = SIZE_EXPAND_FILL
	goal_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	goal_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	goal_button = _button(goal_card, "")
	goal_button.add_theme_font_size_override("font_size", 13)
	goal_button.pressed.connect(func() -> void:
		var progress: Vector2i = farm.goal_progress()
		if progress.y > 0 and progress.x >= progress.y:
			_act(farm.claim_goal, "목표 보상을 받았어요!", "아직 목표를 완료하지 않았어요.")
		else:
			_open_page(1 if farm.data.goal_step == 0 else (2 if farm.data.goal_step == 3 else (3 if farm.data.goal_step >= 5 else 0)))
	)
	var navigation := _row(layout, 6)
	for index in range(TAB_NAMES.size()):
		var tab := _button(navigation, TAB_NAMES[index], false)
		tab.icon = _icon(index)
		tab.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tab.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		tab.add_theme_constant_override("icon_max_width", 33)
		tab.add_theme_font_size_override("font_size", 13)
		tab.custom_minimum_size.y = 62
		tab.size_flags_horizontal = SIZE_EXPAND_FILL
		tab.pressed.connect(_open_page.bind(index))
		tabs.append(tab)

	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.follow_focus = true
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	layout.add_child(scroll)
	content = _column(scroll, 8)
	content.size_flags_horizontal = SIZE_EXPAND_FILL

	if dev:
		var tools := _row(layout, 4)
		_label(tools, "개발 속도", 12, MUTED).size_flags_horizontal = SIZE_EXPAND_FILL
		for rate in [1, 30, 120]:
			var button := _button(tools, "×%d" % rate)
			button.custom_minimum_size.y = 36
			button.pressed.connect(_set_speed.bind(rate))
		var skip := _button(tools, "+1일")
		skip.custom_minimum_size.y = 36
		skip.pressed.connect(_skip_day)
	footer = _label(layout, "씨앗을 사서 빈 밭에 심어 보세요.", 13, MUTED)
	footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.custom_minimum_size.y = 20
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.move_child(navigation, -1)
	footer.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func _open_page(index: int, reset_scroll := true) -> void:
	page = index
	crop_views.clear()
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	for tab_index in range(tabs.size()):
		_paint_button(tabs[tab_index], tab_index == page)
	match page:
		0: _farm_page()
		1: _shop_page()
		2: _market_page()
		3: _business_page()
		4: _orders_page()
	if reset_scroll:
		scroll.set_deferred("scroll_vertical", 0)
	_refresh()


func _farm_page() -> void:
	var heading := _row(content, 8)
	_label(heading, "내 농장" if owned_view else "주말농장", 21, INK).size_flags_horizontal = SIZE_EXPAND_FILL
	if farm.data.land_owned:
		var switch := _button(heading, "주말농장" if owned_view else "내 농장")
		switch.pressed.connect(func() -> void:
			owned_view = not owned_view
			selected_plot = 0
			_open_page(0)
		)
	rent_button = _button(heading, "")
	rent_button.add_theme_font_size_override("font_size", 13)
	rent_button.pressed.connect(_rent_plot)
	var batch := _row(content, 6)
	batch_plant = _button(batch, "", true)
	batch_plant.size_flags_horizontal = SIZE_EXPAND_FILL
	batch_plant.pressed.connect(func() -> void:
		_act(farm.sow_all.bind(selected, _plot_offset(), farm_map.plots.size()), "빈 밭에 씨앗을 심었어요.", "씨앗이나 자금이 부족해요.")
	)
	batch_harvest = _button(batch, "익은 작물 모두 수확")
	batch_harvest.add_theme_font_size_override("font_size", 14)
	batch_plant.add_theme_font_size_override("font_size", 14)
	batch_harvest.pressed.connect(func() -> void:
		_act(farm.harvest_all.bind(_plot_offset(), farm_map.plots.size()), "익은 작물을 모두 수확했어요.", "아직 익은 작물이 없어요.")
	)
	farm_map = FarmMap.new()
	farm_map.custom_minimum_size.y = clampf(size.y - 448, 300, 450)
	farm_map.plot_selected.connect(_select_plot)
	content.add_child(farm_map)
	content.move_child(batch, -1)

	var inspector := _card(content, 9)
	var crop_row := _row(inspector, 8)
	var details := _column(crop_row, 2)
	details.size_flags_horizontal = SIZE_EXPAND_FILL
	plot_title = _label(details, "", 17, INK)
	plot_timing = _label(details, "", 12, MUTED)
	seed_picker = OptionButton.new()
	seed_picker.custom_minimum_size = Vector2(98, 40)
	crop_row.add_child(seed_picker)
	_paint_button(seed_picker, false)
	seed_picker.add_theme_constant_override("icon_max_width", 23)
	for index in range(Crops.IDS.size()):
		var crop: StringName = Crops.IDS[index]
		seed_picker.add_icon_item(_icon(index + 5), Crops.DATA[crop].name)
		seed_picker.get_popup().set_item_icon_max_width(index, 26)
		if crop == selected:
			seed_picker.select(index)
	seed_picker.item_selected.connect(func(index: int) -> void:
		selected = Crops.IDS[index]
		_refresh()
	)
	plot_action = _button(crop_row, "")
	plot_action.custom_minimum_size.x = 90
	plot_action.pressed.connect(func() -> void: _plot_action(_plot_offset() + selected_plot))


func _select_plot(index: int) -> void:
	selected_plot = index
	_refresh_plots()


func _shop_page() -> void:
	_label(content, "씨앗 가게", 21, INK)
	_label(content, "씨앗 한 봉지로 밭 한 구역에 심을 수 있어요.", 13, MUTED)
	for crop in Crops.IDS:
		var spec: Dictionary = Crops.DATA[crop]
		var card := _card(content, 10)
		var heading := _row(card, 8)
		_badge(heading, 5 + Crops.IDS.find(crop), 34)
		_label(heading, spec.name, 18, INK).size_flags_horizontal = SIZE_EXPAND_FILL
		var stock := _label(heading, "", 13, MUTED)
		var details := _row(card, 8)
		var description := _label(details, "%s · 수확 %d개\n판매가 %s/개" % [_duration(farm.next_growth_ms(crop)), spec.yield, _money(spec.price)], 13, MUTED)
		description.size_flags_horizontal = SIZE_EXPAND_FILL
		var button := _button(details, _money(spec.seed) + " 구매", true)
		button.pressed.connect(_buy_seed.bind(crop))
		crop_views[crop] = {"stock": stock, "action": button, "description": description}


func _market_page() -> void:
	_label(content, "판매소", 21, INK)
	_label(content, "농장 관리 수수료 %d%%는 판매할 때 정산해요." % Crops.FEE_PERCENT, 13, MUTED)
	for crop in Crops.IDS:
		var card := _card(content, 9)
		var row := _row(card, 8)
		_badge(row, 5 + Crops.IDS.find(crop), 26)
		_label(row, Crops.DATA[crop].name, 17, INK)
		var stock := _label(row, "", 13, MUTED)
		stock.size_flags_horizontal = SIZE_EXPAND_FILL
		var button := _button(row, "판매")
		button.pressed.connect(_sell.bind(crop))
		crop_views[crop] = {"stock": stock, "action": button}
	var summary := _card(content, 12)
	receipt_label = _label(summary, "", 14, INK)
	sale_button = _button(summary, "", true)
	sale_button.pressed.connect(_sell.bind(&""))


func _plot_offset() -> int:
	return farm.rented_count() if owned_view else 0


func _business_page() -> void:
	_label(content, "농장 경영", 21, INK)
	business_status = _label(content, "", 14, MUTED)
	business_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var banking := _card(content, 12)
	_label(banking, "농장 대출", 18, INK)
	loan_button = _button(banking, "대출 " + _money(Farm.LOAN), true)
	loan_button.pressed.connect(func() -> void:
		_act(farm.borrow, "대출금 입금", "첫 판매 후 한 번 대출할 수 있어요.")
	)
	repay_button = _button(banking, "")
	repay_button.pressed.connect(func() -> void:
		_act(farm.repay, "대출 상환 완료", "상환 조건을 확인해 주세요.")
	)
	var property := _card(content, 12)
	_label(property, "독립 농장", 18, INK)
	land_button = _button(property, "", true)
	land_button.pressed.connect(func() -> void:
		if _act(farm.buy_land, "내 농지 2구역 구매", "농지 구매 조건을 확인해 주세요."):
			owned_view = true
			selected_plot = 0
			_open_page(0)
	)
	_label(property, "직원이 내 농장의 익은 작물을 자동 수확해요.", 13, MUTED)
	hire_button = _button(property, "")
	hire_button.pressed.connect(func() -> void:
		_act(farm.hire, "농장 직원 고용", "고용 조건을 확인해 주세요.")
	)


	var staff := _card(content, 10)
	_label(staff, "직원 재배 계획", 18, INK)
	automation_status = _label(staff, "", 13, MUTED)
	automation_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	auto_crop_picker = OptionButton.new()
	auto_crop_picker.custom_minimum_size.y = 44
	staff.add_child(auto_crop_picker)
	auto_crop_picker.add_item("자동 재파종 끄기")
	for crop in Crops.IDS:
		auto_crop_picker.add_item(Crops.DATA[crop].name + " 자동 재파종")
	auto_crop_picker.item_selected.connect(func(index: int) -> void:
		var crop: StringName = &"" if index == 0 else Crops.IDS[index - 1]
		_act(farm.set_auto_crop.bind(crop), "직원 재배 계획을 변경했어요.", "직원을 먼저 고용해 주세요.")
	)
	var logistics := _card(content, 10)
	_label(logistics, "포장·배송 자동화", 18, INK)
	var details := _label(logistics, "배송은 20초, 운임 150원은 정산액에서 차감해요. 자동 판매는 진행 중인 계약의 물량을 먼저 모아요.", 13, MUTED)
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	packhouse_button = _button(logistics, "")
	packhouse_button.pressed.connect(func() -> void:
		_act(farm.buy_packhouse, "포장 작업대 설치 · 자동 판매/배송을 켤 수 있어요.", "첫 판매 후 자금을 모아 주세요.")
	)
	auto_sell_button = _button(logistics, "")
	auto_sell_button.pressed.connect(func() -> void:
		_act(farm.toggle_auto_sell, "자동 판매 설정을 변경했어요.", "포장 작업대를 먼저 설치해 주세요.")
	)
	auto_ship_button = _button(logistics, "")
	auto_ship_button.pressed.connect(func() -> void:
		_act(farm.toggle_auto_ship, "자동 배송 설정을 변경했어요.", "포장 작업대를 먼저 설치해 주세요.")
	)

	var facilities := _card(content, 10)
	_label(facilities, "납품 준비", 18, INK)
	var help := _label(facilities, "품질 관리는 새로 심는 작물을 우수 등급으로 키워요. 냉장고는 구매 이후 신선도 감소를 절반으로 줄여요.", 13, MUTED)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quality_button = _button(facilities, "")
	quality_button.pressed.connect(func() -> void:
		_act(farm.improve_quality, "앞으로 심는 작물은 우수 등급이에요.", "첫 판매 후 구매할 수 있어요.")
	)
	cooling_button = _button(facilities, "")
	cooling_button.pressed.connect(func() -> void:
		_act(farm.buy_cooling, "냉장 보관 시작 · 신선도가 천천히 줄어요.", "첫 판매 후 구매할 수 있어요.")
	)


func _refresh_business() -> void:
	business_status.text = "첫 판매 후 이용 가능" if farm.data.net_sales == 0 else "대출 잔액 " + _money(farm.data.debt)
	loan_button.disabled = saves.blocked or farm.data.loan_used or farm.data.net_sales == 0
	loan_button.text = "대출 이용 완료" if farm.data.loan_used else "대출 %s · 총 상환 %s" % [_money(Farm.LOAN), _money(Farm.LOAN_DUE)]
	var amount: int = farm.repayment()
	repay_button.text = "상환 " + _money(amount)
	repay_button.disabled = saves.blocked or amount == 0 or farm.data.cash < amount
	land_button.text = "내 농지 2구역 보유" if farm.data.land_owned else "농지 2구역 구매 · " + _money(Farm.LAND_PRICE)
	land_button.disabled = saves.blocked or farm.data.land_owned or farm.data.net_sales == 0 or farm.data.cash < Farm.LAND_PRICE
	hire_button.text = "직원 근무 중" if farm.data.employee else "직원 고용 · " + _money(Farm.HIRE_COST)
	hire_button.disabled = saves.blocked or not farm.data.land_owned or farm.data.employee or farm.data.cash < Farm.HIRE_COST

	quality_button.text = "품질 관리 적용 중" if farm.data.quality_upgrade else "품질 관리 · " + _money(Orders.QUALITY_COST)
	quality_button.disabled = saves.blocked or farm.data.quality_upgrade or farm.data.net_sales == 0 or farm.data.cash < Orders.QUALITY_COST
	cooling_button.text = "냉장 보관 중" if farm.data.cooling_since >= 0 else "냉장고 · " + _money(Orders.COOLING_COST)
	cooling_button.disabled = saves.blocked or farm.data.cooling_since >= 0 or farm.data.net_sales == 0 or farm.data.cash < Orders.COOLING_COST


	auto_crop_picker.disabled = saves.blocked or not farm.data.employee
	var plan: int = Crops.IDS.find(farm.data.auto_crop) + 1
	auto_crop_picker.select(plan)
	automation_status.text = "내 농장만 자동 재배 · 파종마다 인건비 80원\n씨앗은 부족분만 구매 · 잔액 10,000원 보호\n한 번에 최대 8시간 운영 · 누적 비용 %s (인건비 %s)" % [_money(farm.data.automation_spent), _money(farm.data.labor_spent)]
	packhouse_button.text = "포장 작업대 운영 중" if farm.data.packhouse else "포장 작업대 · " + _money(Automation.PACKHOUSE_COST)
	packhouse_button.disabled = saves.blocked or farm.data.packhouse or farm.data.net_sales == 0 or farm.data.cash < Automation.PACKHOUSE_COST
	auto_sell_button.text = "자동 일반 판매 · " + ("켜짐" if farm.data.auto_sell else "꺼짐")
	auto_ship_button.text = "자동 계약 배송 · " + ("켜짐" if farm.data.auto_ship else "꺼짐")
	auto_sell_button.disabled = saves.blocked or not farm.data.packhouse
	auto_ship_button.disabled = saves.blocked or not farm.data.packhouse


func _orders_page() -> void:
	_label(content, "거래처 납품", 21, INK)
	var help := _label(content, "한 번에 계약 하나 · 첫 판매 후 시작\n우수 등급 + 신선도 90% 이상이면 보너스 20%", 13, MUTED)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	shipment_text = _label(content, "", 13, GREEN)
	shipment_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var active := _card(content, 10)
	order_text = _label(active, "", 14, INK)
	order_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	delivery_button = _button(active, "", true)
	delivery_button.pressed.connect(func() -> void:
		var reward: int = farm.order_reward(farm.data.farm_ms + Automation.SHIPPING_MS) - Automation.SHIPPING_FEE
		_act(farm.send_order, "배송 출발 · 도착 후 정산 " + _money(reward), "배송 차량·도착 기한·물량 조건을 확인해 주세요.")
	)
	cancel_button = _button(active, "계약 포기 · 위약금 없음")
	cancel_button.pressed.connect(func() -> void:
		_act(farm.cancel_order, "계약을 포기했어요. 새 거래를 선택할 수 있어요.", "진행 중인 계약이 없어요.")
	)
	offer_views.clear()
	for index in range(Orders.SPECS.size()):
		var spec: Dictionary = Orders.SPECS[index]
		var card := _card(content, 10)
		_label(card, spec.client, 17, INK)
		var description := _label(card, "", 13, MUTED)
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var button := _button(card, "계약 수락")
		button.pressed.connect(func() -> void:
			_act(farm.accept_order.bind(index), "계약 시작 · 기한 내에 납품하세요.", "진행 중인 계약이나 품질 조건을 확인해 주세요.")
		)
		offer_views.append({"text": description, "button": button})


func _refresh_orders() -> void:
	if farm.data.shipment.is_empty():
		shipment_text.text = "배송 차량 대기 · 소요 20초 · 운임 150원"
	else:
		var shipment: Dictionary = farm.data.shipment
		shipment_text.text = "%s 배송 중 · %s 후 도착\n예정 입금 %s · 도착 시 한 번만 정산" % [Orders.SPECS[shipment.index].client, _duration(maxi(0, shipment.arrival_ms - farm.data.farm_ms)), _money(shipment.reward)]
	var active: Dictionary = farm.data.order
	if active.is_empty():
		order_text.text = "진행 중인 계약 없음\n완료 %d건 · 만료/포기 %d건" % [farm.data.orders_done, farm.data.orders_failed]
		delivery_button.text = "아래 거래처에서 계약을 선택하세요"
	else:
		var spec: Dictionary = Orders.SPECS[active.index]
		var available: int = farm.eligible(spec.crop, spec.quality, spec.freshness)
		order_text.text = "%s · %s %d개\n조건 충족 %d/%d개 · %s 등급 · 신선도 %d%% 이상\n마감까지 %s" % [spec.client, Crops.DATA[spec.crop].name, spec.quantity, mini(available, spec.quantity), spec.quantity, "우수" if spec.quality == 2 else "일반", spec.freshness, _duration(maxi(0, active.due_ms - farm.data.farm_ms))]
		delivery_button.text = "배송 보내기 · " + _money(farm.order_reward(farm.data.farm_ms + Automation.SHIPPING_MS) - Automation.SHIPPING_FEE) + " 정산"
	delivery_button.disabled = saves.blocked or not farm.can_send_order()
	cancel_button.visible = not active.is_empty()
	cancel_button.disabled = saves.blocked
	for index in range(offer_views.size()):
		var spec: Dictionary = Orders.SPECS[index]
		offer_views[index].text.text = "%s %d개 · %s 등급 · 신선도 %d%% 이상\n기한 %s · 기본 정산 %s" % [Crops.DATA[spec.crop].name, spec.quantity, "우수" if spec.quality == 2 else "일반", spec.freshness, _duration(farm.order_duration(index)), _money(farm.order_base(index))]
		var locked: bool = spec.quality == 2 and not farm.data.quality_upgrade
		offer_views[index].button.text = "경영 탭에서 품질 관리 필요" if locked else ("첫 판매 후 가능" if farm.data.net_sales == 0 else "계약 수락")
		offer_views[index].button.disabled = saves.blocked or not active.is_empty() or farm.data.net_sales == 0 or locked


func _refresh() -> void:
	var game_ms: int = farm.data.farm_ms
	@warning_ignore("integer_division")
	var days: int = game_ms / Clock.DAY_MS
	@warning_ignore("integer_division")
	var hour: int = ((game_ms % Clock.DAY_MS) * 24) / Clock.DAY_MS
	wallet.text = _money(farm.data.cash)
	if farm.data.goal_step < Farm.GOALS.size():
		var goal: Dictionary = Farm.GOALS[farm.data.goal_step]
		var progress: Vector2i = farm.goal_progress()
		var ready := progress.x >= progress.y
		goal_text.text = "목표 %d/%d · %s (%d/%d)\n%s" % [farm.data.goal_step + 1, Farm.GOALS.size(), goal.title, mini(progress.x, progress.y), progress.y, goal.hint]
		if ready:
			goal_text.text = goal_text.text.get_slice("\n", 0)
		goal_button.text = ("보상 받기\n" if ready else "목표로 이동\n+ ") + _money(goal.reward)
		_paint_button(goal_button, ready)
		goal_button.disabled = saves.blocked
	else:
		goal_text.text = "독립 농장 달성! 작물을 골라 농장을 키워 보세요."
		goal_button.visible = false
	day_clock.text = "%d일차 · %02d시" % [days + 1, hour]
	salary_eta.text = "월급 " + _money(Farm.SALARY) + " · " + _duration(Clock.PAY_PERIOD_MS - game_ms % Clock.PAY_PERIOD_MS)
	match page:
		0: _refresh_plots()
		1:
			for crop in Crops.IDS:
				crop_views[crop].stock.text = "보유 %d봉" % farm.data.seeds[crop]
				var spec: Dictionary = Crops.DATA[crop]
				crop_views[crop].description.text = "%s · 수확 %d개\n판매가 %s/개" % [_duration(farm.next_growth_ms(crop)), spec.yield, _money(spec.price)]
				crop_views[crop].action.disabled = saves.blocked or farm.data.cash < Crops.DATA[crop].seed
		2:
			for crop in Crops.IDS:
				crop_views[crop].stock.text = farm.stock_description(crop)
				crop_views[crop].action.disabled = saves.blocked or farm.data.produce[crop] == 0
			var quote: Vector2i = farm.quote()
			receipt_label.text = "판매액 %s   ·   관리비 −%s" % [_money(quote.x), _money(quote.y)]
			sale_button.text = "모두 판매 · " + _money(quote.x - quote.y)
			sale_button.disabled = saves.blocked or quote.x == 0
		3: _refresh_business()
		4: _refresh_orders()


func _refresh_plots() -> void:
	var displayed: Array[Dictionary] = []
	for index in range(_plot_offset(), farm.data.plots.size() if owned_view else farm.rented_count()):
		var plot: Dictionary = farm.data.plots[index]
		if plot.is_empty():
			displayed.append({"crop": &"", "progress": 0.0})
		else:
			var progress := 1.0 - float(farm.remaining_ms(index)) / float(plot.growth_ms)
			displayed.append({"crop": plot.crop, "progress": progress})
	farm_map.set_plots(displayed, selected_plot)
	var amount: int = farm.batch_count(selected, _plot_offset(), displayed.size())
	var cost: int = maxi(0, amount - farm.data.seeds[selected]) * Crops.DATA[selected].seed
	batch_plant.text = "%s %d밭 심기 · %s" % [Crops.DATA[selected].name, amount, _money(cost)]
	batch_plant.disabled = saves.blocked or amount == 0
	var ready_count := 0
	for plot in displayed:
		if plot.crop != &"" and plot.progress >= 1.0:
			ready_count += 1
	batch_harvest.text = "모두 수확 · %d밭" % ready_count
	_paint_button(batch_harvest, ready_count > 0)
	batch_harvest.disabled = saves.blocked or ready_count == 0
	var active: Dictionary = displayed[selected_plot]
	var empty: bool = active.crop == &""
	var ready: bool = active.progress >= 1.0
	seed_picker.visible = empty
	plot_action.disabled = saves.blocked or (not empty and not ready)
	if empty:
		var seeds: int = farm.data.seeds[selected]
		plot_title.text = "%d번 밭 · 빈 밭" % (selected_plot + 1)
		plot_timing.text = "%s 씨앗 %d봉" % [Crops.DATA[selected].name, seeds]
		plot_action.text = "파종" if seeds > 0 else "씨앗 사기"
		_paint_button(plot_action, seeds > 0)
	else:
		var crop_data: Dictionary = Crops.DATA[active.crop]
		plot_title.text = "%d번 밭 · %s" % [selected_plot + 1, crop_data.name]
		plot_timing.text = "수확 가능 · %d개" % crop_data.yield if ready else _duration(farm.remaining_ms(_plot_offset() + selected_plot)) + " 남음"
		plot_action.text = "수확" if ready else "자라는 중"
		_paint_button(plot_action, ready)

	var price: int = farm.next_rent()
	rent_button.visible = not owned_view and farm.data.net_sales > 0 and price > 0
	rent_button.disabled = saves.blocked or price == 0 or farm.data.net_sales == 0 or farm.data.cash < price
	rent_button.text = "다음 밭 임대 · " + _money(price)



func _plot_action(index: int) -> void:
	var plot: Dictionary = farm.data.plots[index]
	if not plot.is_empty():
		_act(farm.harvest.bind(index), "%s %d개 수확" % [Crops.DATA[plot.crop].name, Crops.DATA[plot.crop].yield], "아직 수확할 수 없어요.")
	elif farm.data.seeds[selected] > 0:
		_act(farm.plant.bind(index, selected), "%d번 밭에 %s 파종" % [index + 1, Crops.DATA[selected].name], "이 밭에는 지금 심을 수 없어요.")
	else:
		_open_page(1)


func _buy_seed(crop: StringName) -> void:
	if _act(farm.buy.bind(crop), Crops.DATA[crop].name + " 씨앗 1봉 구매", "씨앗을 살 자금이 부족해요."):
		selected = crop


func _sell(crop: StringName) -> void:
	var quote: Vector2i = farm.quote(crop)
	_act(farm.sell.bind(crop), "판매 정산 %s · 관리비 %s" % [_money(quote.x - quote.y), _money(quote.y)], "판매할 작물이 없어요.")


func _rent_plot() -> void:
	if _act(farm.rent, "새 밭을 임대했어요.", "밭 임대 조건을 확인해 주세요."):
		_select_plot(farm.rented_count() - 1)
		scroll.ensure_control_visible(plot_action)


func _set_speed(rate: int) -> void:
	_sample(Time.get_ticks_msec())
	speed = rate
	_set_status("개발 속도 ×%d" % rate)


func _skip_day() -> void:
	var snapshot: Dictionary = farm.data.duplicate(true)
	var tick := Time.get_ticks_msec()
	var paid: int = farm.advance(Clock.DAY_MS, clock.wall_ms)
	if _save(tick):
		var notice := "개발 테스트 · 농장 1일 경과"
		if paid > 0:
			notice += " · 월급 " + _money(paid)
		_set_status(notice)
	else:
		farm.data = snapshot
	_refresh()


func _set_status(notice: String) -> void:
	footer.text = notice


func _column(parent: Node, separation: int) -> VBoxContainer:
	var result := VBoxContainer.new()
	result.add_theme_constant_override("separation", separation)
	if parent != null:
		parent.add_child(result)
	return result


func _row(parent: Node, separation: int) -> HBoxContainer:
	var result := HBoxContainer.new()
	result.add_theme_constant_override("separation", separation)
	parent.add_child(result)
	return result


func _card(parent: Node, padding: int) -> VBoxContainer:
	var shell := PanelContainer.new()
	shell.add_theme_stylebox_override("panel", _box(CARD, 12, LINE))
	parent.add_child(shell)
	var margin := MarginContainer.new()
	for edge in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, padding)
	shell.add_child(margin)
	return _column(margin, 4)


func _icon(index: int) -> AtlasTexture:
	var icon := AtlasTexture.new()
	icon.atlas = preload("res://assets/produce.webp")
	icon.region = Rect2(index * 128, 0, 128, 128)
	return icon


func _badge(parent: Control, index: int, width: int) -> void:
	var badge := TextureRect.new()
	badge.texture = _icon(index)
	badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	badge.custom_minimum_size = Vector2(width, width)
	parent.add_child(badge)


func _label(parent: Node, value: String, font_size: int, color: Color) -> Label:
	var result := Label.new()
	result.text = value
	result.add_theme_font_size_override("font_size", font_size)
	result.add_theme_color_override("font_color", color)
	parent.add_child(result)
	return result


func _button(parent: Node, value: String, primary := false) -> Button:
	var button := Button.new()
	button.text = value
	button.add_theme_font_size_override("font_size", 15)
	button.custom_minimum_size.y = 46
	parent.add_child(button)
	_paint_button(button, primary)
	return button


func _paint_button(button: Button, primary: bool) -> void:
	if button.has_meta("primary") and button.get_meta("primary") == primary:
		return
	button.set_meta("primary", primary)
	var base := GREEN if primary else Color("#ffdf95")
	var text := WHITE if primary else INK
	button.add_theme_stylebox_override("normal", _box(base, 8))
	button.add_theme_stylebox_override("hover", _box(base.lightened(0.07), 8))
	button.add_theme_stylebox_override("pressed", _box(base.darkened(0.12), 8))
	button.add_theme_stylebox_override("disabled", _box(Color("#eee4cf"), 8))
	button.add_theme_stylebox_override("focus", _focus())
	button.add_theme_color_override("font_color", text)
	button.add_theme_color_override("font_hover_color", text)
	button.add_theme_color_override("font_pressed_color", text)
	button.add_theme_color_override("font_focus_color", text)
	button.add_theme_color_override("font_disabled_color", Color("#676b59"))


func _focus() -> StyleBoxFlat:
	var style := _box(Color.TRANSPARENT, 8, Color("#b38545"))
	style.set_border_width_all(2)
	return style


func _box(color: Color, radius: int, border := Color.TRANSPARENT) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius + 5)
	if color != Color.TRANSPARENT:
		style.shadow_color = Color("#76441335")
		style.shadow_offset = Vector2(0, 2)
		style.shadow_size = 1
		style.content_margin_top = 3
		style.content_margin_bottom = 3
	style.border_color = border
	style.set_border_width_all(1)
	style.content_margin_left = 8
	style.content_margin_right = 8
	return style


func _money(amount: int) -> String:
	var grouped := str(amount)
	var split := grouped.length() - 3
	while split > 0:
		grouped = grouped.insert(split, ",")
		split -= 3
	return grouped + "원"


func _duration(milliseconds: int) -> String:
	var seconds := ceili(milliseconds / 1000.0)
	@warning_ignore("integer_division")
	var hours := seconds / 3600
	@warning_ignore("integer_division")
	var minutes := (seconds % 3600) / 60
	if hours > 0:
		return "%d시간 %d분" % [hours, minutes]
	if minutes > 0:
		return "%d분 %02d초" % [minutes, seconds % 60]
	return "%d초" % seconds
