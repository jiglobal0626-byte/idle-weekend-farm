extends Node2D

const Farm = preload("res://scripts/farm_state.gd")
const Crops = preload("res://scripts/crops.gd")
const Face = preload("res://assets/pixel/Galmuri11.ttf")
const Ground = preload("res://assets/pixel/valley.png")
const Greens = preload("res://assets/pixel/greens.png")
const Keeper = preload("res://assets/pixel/keeper.png")
const DARK = Color("#231832")
const PANEL = Color("#432c44")
const LIGHT = Color("#ffebbb")
const GOLD = Color("#ffbe5c")
const RIM = Color("#ad6753")
var farm = Farm.new({},0)
var t := 0.0
var elapsed := 0
var selected := 0
var note := ""
var until := 0.0

func _open_main():
	var window := get_window()
	window.content_scale_size = Vector2i(420,840)
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	get_tree().change_scene_to_file("res://scenes/farm.tscn")

func _ready():
	if not OS.has_feature("web"):
		_open_main.call_deferred()
		return
	var window := get_window()
	window.content_scale_size = Vector2i(240,464)
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for i in 4:
		farm.buy(Crops.IDS[i])
		farm.plant(i,Crops.IDS[i])
	farm.advance(1350000,1350000)
	note = "체험 진행은 새로고침하면 초기화됩니다"
	until = 4.0

func _process(delta):
	t += delta
	var ms := int(t * 1000)
	farm.advance(ms - elapsed,1350000 + ms)
	elapsed = ms
	queue_redraw()

func panel(x,y,w,h,on=false):
	draw_rect(Rect2(x+2,y,w-4,h),DARK)
	draw_rect(Rect2(x,y+2,w,h-4),DARK)
	draw_rect(Rect2(x+1,y+2,w-2,h-5),GOLD if on else PANEL)
	draw_rect(Rect2(x+2,y+1,w-4,1),LIGHT if on else RIM)
	draw_rect(Rect2(x+2,y+h-3,w-4,1),RIM if on else Color("#302137"))

func label(x,y,w,s,c=LIGHT):
	draw_string(Face,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_CENTER,w,12,c)

func plot_pos(i):
	return Vector2(5+130*(i%2),157+101*(i>>1))

func _draw():
	draw_texture(Ground,Vector2.ZERO)
	for i in 14:
		var x := 6 + (i*73)%228
		var y := 95 + (i*37)%60 + roundi(sin(t+i)*3)
		if sin(t*2+i*4)>0.1:
			draw_rect(Rect2(x,y,2,2),GOLD)
			draw_rect(Rect2(x,y,1,1),LIGHT)
	var ready := 0
	for i in 4:
		var pos: Vector2 = plot_pos(i)
		var plot: Dictionary = farm.data.plots[i]
		if plot.is_empty():
			label(pos.x,pos.y+46,100,"+")
			continue
		var fraction: float = 1.0 - float(farm.remaining_ms(i))/plot.growth_ms
		var tile := 4 if fraction < 0.3 else Crops.IDS.find(plot.crop)
		var side := 24 if fraction >= 0.7 else 16
		for row in 3:
			for col in 3:
				var base := pos + Vector2(20 + 30*col,27 + 25*row)
				draw_texture_rect_region(Greens,Rect2(base-Vector2(side/2,side),Vector2(side,side)),Rect2(tile*24,0,24,24))
		if fraction >= 1:
			ready += 1
		else:
			draw_rect(Rect2(pos.x+15,pos.y+78,70,3),DARK)
			draw_rect(Rect2(pos.x+15,pos.y+79,int(70*fraction),1),GOLD)
	var points := [Vector2(120,251),Vector2(120,195),Vector2(120,251),Vector2(120,302)]
	var phase := fmod(t,16.0)/4
	var leg := int(phase)
	var walking := phase-leg > 0.42
	var foot: Vector2 = points[leg].lerp(points[(leg+1)%4],clampf((phase-leg-0.42)/0.58,0,1)).round()
	var frame: int = [0,1,2,1][int(t*9)%4] if walking else 3
	var face := 1 if leg%2==0 else -1
	draw_set_transform(foot,0,Vector2(face,1))
	draw_texture_rect_region(Keeper,Rect2(-22,-45,48,48),Rect2(frame*48,0,48,48))
	if not walking:
		for i in 6:
			var z := fmod(t*1.5+i/6.0,1)
			draw_rect(Rect2(23+int(z*13),-10+int(16*z*z),1,2),Color("#aaeeff"))
	draw_set_transform(Vector2.ZERO)
	panel(0,0,240,27)
	label(0,18,90,"도트 체험")
	draw_rect(Rect2(90,5,1,16),RIM)
	var cash := str(farm.data.cash)
	if cash.length()>3:
		cash = cash.insert(cash.length()-3,",")
	label(91,18,83,cash+"원",GOLD)
	panel(174,2,64,23,true)
	label(174,18,64,"본편",DARK)
	panel(3,28,234,23)
	if farm.data.goal_step >= 4:
		label(3,44,234,"체험 목표 완료")
	else:
		_draw_goal()
	_draw_controls(ready)

func _draw_goal():
	label(3,44,137,Farm.GOALS[farm.data.goal_step].title)
	panel(142,30,93,19,true)
	label(142,44,93,"보상 %d원" % Farm.GOALS[farm.data.goal_step].reward,DARK)

func _draw_controls(ready):
	panel(0,352,240,63)
	label(1,371,237,note if t<until else "주말농장    ·    수확 가능 %d밭" % ready)
	panel(5,380,112,29)
	label(5,399,112,"모두 판매")
	panel(121,380,114,29,true)
	label(121,399,114,"모두 수확",DARK)
	for i in 4:
		panel(i*60,416,60,48,i==selected)
		draw_texture_rect_region(Greens,Rect2(18+i*60,417,24,24),Rect2(i*24,0,24,24))
		label(i*60,456,60,Crops.DATA[Crops.IDS[i]].name,DARK if i==selected else LIGHT)

func _input(event):
	if not (event is InputEventMouseButton and event.pressed and event.button_index==1):
		return
	var m = event.position
	until = t+2
	note = ""
	if m.y < 27 and m.x >= 174:
		_open_main()
		return
	elif m.y >= 28 and m.y < 52 and farm.data.goal_step < 4:
		note = "보상 받기 완료" if farm.claim_goal() else "목표 달성 전"
	elif m.y>=416:
		selected = clampi(int(m.x/60),0,3)
		note = "빈 밭에 %s 심기 · %d원" % [Crops.DATA[Crops.IDS[selected]].name,Crops.DATA[Crops.IDS[selected]].seed]
	elif m.y>=380:
		if m.x>=120:
			note = "수확 완료" if farm.harvest_all(0,4) else "자라는 중"
		else:
			note = "판매 완료" if farm.sell(&"") else "판매할 작물이 없어요"
	else:
		for i in 4:
			if Rect2(plot_pos(i),Vector2(100,84)).has_point(m):
				if farm.data.plots[i].is_empty():
					var crop = Crops.IDS[selected]
					note = "파종 완료" if farm.buy(crop) and farm.plant(i,crop) else "잔액 부족"
				else:
					note = "수확 완료" if farm.harvest(i) else "자라는 중"
	if note=="":
		until = 0
