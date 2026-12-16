extends Node2D

const NAMES = ["기사","그림자","등불술사","약초꾼","묘지 늑대","뼈의 파수꾼","붉은 망령"]
const X = [590,430,266,99,857,1060,1275]
const HEIGHT = [274,238,280,228,200,310,255]
const SKILL = [
	[["강타","피해  8~11"],["철벽","아군 보호막 +12"],["전열 돌파","적 전체 피해  5"]],
	[["기습","피해  7~12"],["독니","피해  4  ·  중독 3턴"],["처형","반피 이하에  17"]],
	[["푸른 불꽃","피해  9~12"],["별비","적 전체 피해  6"],["봉인","피해  3  ·  기절 1턴"]],
	[["가시덩굴","피해  6~9"],["치유","아군 회복  13"],["봄비","아군 전체 회복  5"]]]
const GOLD = Color("e6be77")
const IVORY = Color("f6ead2")
const RED = Color("ff7967")
const MINT = Color("87e0cb")
const DIM = Color("b9ac99")
const FONT = preload("res://serif.otf")
const BG = preload("res://hall.png")
var art = []
var cap = [42,31,29,28,23,39,22]
var hp = cap.duplicate()
var shield = [0,0,0,0,0,0,0]
var poison = shield.duplicate()
var stun = shield.duplicate()
var wave = 1
var turn = 1
var actor = 0
var skill = 0
var busy = false
var ending = ""
var logline = "성소의 문이 열렸다."
var t = 0.0
var motion = 0.0
var hits = {}
var mouse = Vector2.ZERO

func _ready():
	for sheet in [preload("res://heroes.png"), preload("res://foes.png")]:
		var src = sheet.get_image()
		var count = 4 if art.is_empty() else 3
		var width = int(src.get_width() / count)
		for column in count:
			var part = src.get_region(Rect2i(column*width,0,width,src.get_height()))
			art.append(ImageTexture.create_from_image(part.get_region(part.get_used_rect())))

func _process(delta):
	t += delta
	motion = maxf(0,motion-delta*1.8)
	mouse = get_local_mouse_position()
	queue_redraw()

func living(side):
	var result = []
	for i in (range(4) if side == 0 else range(4,7)):
		if hp[i] > 0:
			result.append(i)
	return result

func friendly():
	return (actor == 0 and skill == 1) or (actor == 3 and skill > 0)

func group_action():
	return (actor in [0,3] and skill == 2) or (actor == 2 and skill == 1)

func slot(i):
	return Rect2(323+i*231,656,217,108)

func hovered(i):
	return Rect2(X[i]-79,509-HEIGHT[i],158,HEIGHT[i]+68).has_point(mouse)

func _input(event):
	if busy:
		return
	var click = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	var key = event.keycode if event is InputEventKey and event.pressed and not event.echo else 0
	if key == KEY_R or (click and Rect2(1270,21,150,52).has_point(event.position)):
		get_tree().reload_current_scene()
		return
	if ending:
		if click or key == KEY_ENTER:
			get_tree().reload_current_scene()
		return
	if key >= KEY_1 and key <= KEY_3:
		skill = key-KEY_1
	if click:
		mouse = event.position
		for j in 3:
			if slot(j).has_point(mouse):
				skill = j
				return
		for i in living(0 if friendly() else 1):
			if hovered(i):
				play(i)
				return

func change(i,amount):
	var old = hp[i]
	if amount < 0:
		var block = mini(shield[i],-amount)
		shield[i] -= block
		amount += block
	hp[i] = clampi(old+amount,0,cap[i])
	hits[i] = "%+d" % (hp[i]-old)

func pause_action(title):
	logline = title
	motion = 1.0
	await get_tree().create_timer(0.72).timeout
	hits.clear()

func play(target):
	busy = true
	var targets = living(0 if friendly() else 1) if group_action() else [target]
	for i in targets:
		match actor*3+skill:
			0: change(i,-randi_range(8,11))
			1:
				shield[i] += 12
				hits[i] = "보호 +12"
			2: change(i,-5)
			3: change(i,-randi_range(7,12))
			4:
				change(i,-4)
				poison[i] = 3
			5: change(i,-17 if hp[i]*2 <= cap[i] else -5)
			6: change(i,-randi_range(9,12))
			7: change(i,-6)
			8:
				change(i,-3)
				stun[i] = 1
			9: change(i,-randi_range(6,9))
			10: change(i,13)
			11: change(i,5)
	await pause_action(NAMES[actor]+"   /   "+SKILL[actor][skill][0])
	actor += 1
	while actor < 7 and living(1) and living(0):
		if hp[actor] > 0:
			if actor < 4:
				break
			if poison[actor]:
				poison[actor] -= 1
				change(actor,-4)
				await pause_action("중독 피해")
			if stun[actor]:
				stun[actor] = 0
				await pause_action(NAMES[actor]+"   /   기절")
			elif hp[actor] > 0:
				var victim = living(0).pick_random()
				change(victim,-randi_range(6,10)-(3 if actor == 5 else 0))
				await pause_action(NAMES[actor]+"   /   "+NAMES[victim]+" 공격")
		actor += 1
	if not living(0):
		ending = "원정 실패"
	elif not living(1):
		if wave == 2:
			ending = "성소 정화 완료"
		else:
			wave = 2
			cap = [42,31,29,28,34,58,32]
			for i in 7:
				if i >= 4:
					hp[i] = cap[i]
					poison[i] = 0
					stun[i] = 0
				elif hp[i]:
					change(i,7)
			actor = 7
			await pause_action("두 번째 무리 등장   /   생존자 회복 +7")
	if actor >= 7 and not ending:
		turn += 1
		actor = living(0)[0]
	skill = 0
	busy = false

func label_at(s,x,y,size,c=IVORY):
	var p = Vector2(x-FONT.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x/2,y)
	draw_string_outline(FONT,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,5,Color("09090b"))
	draw_string(FONT,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,c)

func box(r,border,fill=Color("151419")):
	draw_rect(r,fill)
	draw_rect(r,border,false,1.5)

func diamond(x,y,r,c):
	draw_colored_polygon(PackedVector2Array([Vector2(x-r,y),Vector2(x,y-r),Vector2(x+r,y),Vector2(x,y+r)]),c)

func _draw():
	draw_texture_rect(BG,Rect2(0,-60,1440,720),false)
	draw_rect(Rect2(0,0,1440,620),Color("09070d38"))
	for j in 55:
		draw_circle(Vector2(fposmod(j*379+12*sin(t+j),1440),540-fposmod(j*71+t*13,480)),1.4,Color(1,.68,.28,.48))
	draw_rect(Rect2(0,0,1440,84),Color("0a090ce6"))
	draw_line(Vector2(0,84),Vector2(1440,84),Color("937149"),2)
	label_at("잿빛 성소",119,54,32,GOLD)
	label_at("제 %d 전투  /  2"%wave,319,51,19)
	label_at("라운드   %02d"%turn,720,55,29)
	for x in [604,836]:
		diamond(x,44,7,GOLD)
	label_at("다시 시작   R",1341,50,18,DIM)
	for i in 7:
		if not hp[i] and not hits.has(i):
			continue
		var x = X[i]
		var active = actor == i and not ending
		var valid = not busy and not ending and (friendly() == (i<4))
		var focus = valid and (hovered(i) or group_action())
		var color = MINT if i<4 else RED
		var h = HEIGHT[i]
		var w = minf(222,art[i].get_width()*float(h)/art[i].get_height())
		h = w*art[i].get_height()/art[i].get_width()
		var dx = (1 if i<4 else -1)*sin(motion*PI)*52 if active else 0.0
		if hits.has(i):
			dx += 10*sin(40*motion)*motion
		draw_set_transform(Vector2(x,503),0,Vector2(1,.19))
		draw_circle(Vector2.ZERO,81,Color("000000ac"))
		if active or focus:
			draw_arc(Vector2.ZERO,78,0,TAU,64,GOLD if active else color,6)
		draw_set_transform(Vector2(x+dx,504+2*sin(2*t+i)),0,Vector2(-1 if i<4 else 1,1))
		draw_texture_rect(art[i],Rect2(-w/2,-h,w,h),false,Color.WHITE if active or focus or busy else Color("d1c6c3"))
		draw_set_transform(Vector2.ZERO)
		var y = 482-h
		if active:
			diamond(x,y-9,12,GOLD)
			diamond(x,y-9,6,Color.BLACK)
		if valid:
			diamond(x,y-9,8,color)
		if hits.has(i):
			label_at(hits[i],x,y-30*(1-motion),32,MINT if hits[i].begins_with("+") or hits[i].begins_with("보") else RED)
		var status = ""
		if shield[i]: status += " 보호%d"%shield[i]
		if poison[i]: status += " 독%d"%poison[i]
		if stun[i]: status += " 기절"
		label_at(NAMES[i]+status,x,538,17,GOLD if active else IVORY)
		box(Rect2(x-68,547,136,10),Color("4e4036"))
		draw_rect(Rect2(x-66,549,132.0*hp[i]/cap[i],6),Color("53bba5" if i<4 else "db5046"))
		label_at("%d / %d"%[hp[i],cap[i]],x,579,16)
	draw_rect(Rect2(0,595,1440,215),Color("100f13"))
	draw_line(Vector2(0,595),Vector2(1440,595),GOLD,2)
	label_at(logline,720,628,19,DIM)
	if ending:
		label_at(ending,720,703,43,GOLD)
		label_at("클릭하여 다시 시작",720,760,21)
	elif actor < 4:
		label_at("현재 행동",153,686,18,GOLD)
		label_at(NAMES[actor],153,736,34)
		for j in 3:
			var r = slot(j)
			box(r,GOLD if skill == j else Color("675448"),Color("362820") if skill == j or r.has_point(mouse) else Color("1d1b20"))
			label_at(str(j+1),r.position.x+22,685,17,GOLD)
			label_at(SKILL[actor][j][0],r.get_center().x,702,25,GOLD if skill == j else IVORY)
			label_at(SKILL[actor][j][1],r.get_center().x,740,17,DIM)
		label_at("아군 선택" if friendly() else "적 선택",1216,695,25,MINT if friendly() else RED)
		label_at("표시된 대상을 클릭하세요",1216,737,17,DIM)
	else:
		label_at("전투 진행 중",720,722,27,GOLD)
