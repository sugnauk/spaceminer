extends Node2D
const Art = preload("res://art.gd")
const SAVE = "user://beltbreaker.save"
const HULL_KEYS = ["prospector","mule","cutter","nomad","dreadminer","wraith"]
var data: Dictionary
var worlds: Array = []
var upgrades: Dictionary = {}
var equipment: Dictionary = {}
var owned: Dictionary = {}
var research: Dictionary = {}
var hull_owned: Array = [0]
var hull_id = 0
var credits = 0.0
var blueprints = 0
var current = 0
var unlocked = 1
var player = Vector2.ZERO
var velocity = Vector2.ZERO
var facing = 0.0
var cargo: Array = []
var zoom = 0.85
var returning = false
var tick = 0.0
var hud_tick = 0.0
var save_tick = 0.0
var sprites: Dictionary = {}
var beams: Array = []
var particles: Array = []
var stars: Array = []
var camera: Camera2D
var hud: Label
var info: Label
var shop: PanelContainer
var list: VBoxContainer
var tab = "Upgrades"
var msg = ""
var msg_time = 0.0
var mined = 0
var sold = 0

func _ready():
	data = JSON.parse_string(FileAccess.get_file_as_string("res://content.json"))
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for h in HULL_KEYS:
		sprites[h] = Art.texture(h)
	for u in data.UNITS:
		sprites[u.key] = Art.texture(u.key)
	for i in range(data.RES.size()):
		for key in ["rock_a","rock_b","rock_c"]:
			sprites[key+str(i)] = Art.texture(key, Color(data.RES[i].color))
	new_game()
	load_game()
	camera = Camera2D.new()
	camera.position = player
	camera.zoom = Vector2.ONE*zoom
	add_child(camera)
	camera.make_current()
	var rng = RandomNumberGenerator.new()
	rng.seed = 881
	for i in range(350):
		stars.append(Vector2(rng.randf_range(-5000,5000),rng.randf_range(-5000,5000)))
	make_ui()
	update_hud()
	if "--smoke" in OS.get_cmdline_user_args():
		run_smoke()

func empty_cargo() -> Array:
	var a: Array = []
	a.resize(data.RES.size())
	a.fill(0)
	return a

func new_game():
	worlds.clear()
	for i in range(data.PLANETS.size()):
		var p = data.PLANETS[i]
		var rng = RandomNumberGenerator.new()
		rng.seed = 5181+i*491
		var rocks: Array = []
		for j in range(int(p.count)):
			var pos = Vector2.from_angle(rng.randf()*TAU)*float(p.radius)*(0.5+sqrt(rng.randf())*0.5)
			var size = rng.randi_range(14,40)+(24 if rng.randf()<0.13 else 0)
			var hp = (32+size*2.7)*float(p.hard)
			rocks.append({"id":j,"p":pos,"size":size,"hp":hp,"max":hp,"type":int(p.resources[rng.randi_range(0,p.resources.size()-1)]),"amount":roundi(size/3.0+4),"spin":rng.randf()*TAU,"speed":rng.randf_range(14,23),"rare":rng.randf()<0.045})
		worlds.append({"rocks":rocks,"ore":[],"units":[],"structures":[],"done":false})
	for u in data.UP:
		upgrades[u.key] = 0
	for k in data.EQUIPMENT:
		equipment[k] = 0
		owned[k] = [0]
	cargo = empty_cargo()

func world() -> Dictionary:
	return worlds[current]

func total(a: Array) -> int:
	var n = 0
	for v in a:
		n += int(v)
	return n

func module(k: String) -> int:
	return int(equipment[k])

func capacity() -> int:
	return 30+int(upgrades.cargo)*18+int(data.HULLS[hull_id].cap)+[0,40,140][module("cargo")]

func price(base: float, growth: float, count: int) -> int:
	return roundi(base*pow(growth,count)/5.0)*5

func spend(n: float) -> bool:
	if credits<n:
		return false
	credits-=n
	return true

func nearest(pos: Vector2, items: Array, max_range: float = INF, sector_id: int = -1) -> Dictionary:
	var best: Dictionary = {}
	var d = max_range*max_range
	for a in items:
		if sector_id>=0 and sector(a.p)!=sector_id:
			continue
		var dd = pos.distance_squared_to(a.p)
		if dd<d:
			d=dd
			best=a
	return best

func sector(p: Vector2) -> int:
	return int(fposmod(p.angle(),TAU)/TAU*8)

func port(w: Dictionary, pos: Vector2) -> Vector2:
	var best = Vector2.ZERO
	for b in w.structures:
		if b.key!="factory" and pos.distance_squared_to(b.p)<pos.distance_squared_to(best):
			best=b.p
	return best

func deliver(w: Dictionary, hold: Array):
	var n = total(hold)
	if n==0:
		return
	var revenue = 0.0
	for i in range(hold.size()):
		revenue+=hold[i]*float(data.RES[i].value)
		hold[i]=0
	var local_bonus=0.0
	for b in w.structures:
		if b.key=="refinery":
			local_bonus+=0.12
	credits+=round(revenue*(1+int(upgrades.refine)*0.18+local_bonus))
	sold+=n

func damage(w: Dictionary, r: Dictionary, amount: float, visible: bool):
	if r.hp<=0:
		return
	r.hp-=amount
	if r.hp>0:
		return
	w.rocks.erase(r)
	mined+=1
	var left=int(r.amount)
	for j in range(6):
		var n=ceili(float(left)/(6-j))
		left-=n
		if n>0:
			w.ore.append({"p":r.p+Vector2.from_angle(j*TAU/6)*float(r.size)*0.65,"type":r.type,"n":n})
	if r.rare:
		blueprints+=1
		credits+=80
		if randf()<0.18:
			w.ore.append({"p":r.p,"type":13 if randf()<0.05 else 12,"n":1})
		if visible:
			notify("Rare blueprint recovered")
	if visible:
		for i in range(15):
			particles.append({"p":r.p,"v":Vector2.from_angle(randf()*TAU)*randf_range(30,130),"life":randf_range(0.2,0.65),"type":r.type})

func collect(w: Dictionary, pos: Vector2, hold: Array, limit: int, reach: float, dt: float):
	var room=limit-total(hold)
	if room<=0:
		return
	for i in range(w.ore.size()-1,-1,-1):
		var o=w.ore[i]
		if pos.distance_to(o.p)>reach:
			continue
		o.p=o.p.move_toward(pos,380*dt)
		if pos.distance_to(o.p)>12:
			continue
		var n=mini(room,int(o.n))
		hold[int(o.type)]+=n
		o.n-=n
		room-=n
		if o.n<=0:
			w.ore.remove_at(i)
		if room<=0:
			break

func orbit(w: Dictionary, dt: float):
	for r in w.rocks:
		r.p=r.p.rotated(float(r.speed)*dt/maxf(1,r.p.length()))
		r.spin=fposmod(float(r.spin)+dt*(0.08+int(r.id)%9*0.015),TAU)

func add_unit(w: Dictionary, kind: int, companion: bool = false):
	w.units.append({"kind":kind,"p":player if companion else Vector2.ZERO,"angle":0.0,"cargo":empty_cargo(),"returning":false,"sector":-1,"companion":companion})

func unit_step(w: Dictionary,u: Dictionary,dt: float,visible: bool):
	var spec=data.UNITS[int(u.kind)]
	var hold=u.cargo
	var stock=total(hold)
	var cap=int(spec.cap)
	var home=port(w,u.p)
	var target: Dictionary={}
	var mining=false
	if spec.key=="refinery" and stock>0:
		deliver(w,hold)
		stock=0
	if u.returning or (cap>0 and stock>=cap) or (stock>0 and w.rocks.is_empty() and w.ore.is_empty()):
		u.returning=true
		if u.p.distance_to(home)<45:
			deliver(w,hold)
			u.returning=false
		else:
			move_unit(u,home,float(spec.spd),dt)
			return
	if cap>0 and not w.ore.is_empty():
		target=nearest(u.p,w.ore,INF,int(u.sector))
		if target.is_empty():
			target=nearest(u.p,w.ore)
	if float(spec.dmg)>0 and not w.rocks.is_empty() and (target.is_empty() or (u.p.distance_to(target.p)>180 and stock<cap*0.65)):
		var pool=w.rocks
		if spec.key=="robot":
			var large=pool.filter(func(r): return r.size>=35)
			if not large.is_empty():
				pool=large
		target=nearest(u.p,pool,INF,int(u.sector))
		if target.is_empty():
			target=nearest(u.p,pool)
		mining=true
	if not target.is_empty():
		var reach=130.0 if spec.key in ["crusher","carrier","excavator"] else 75.0
		if mining and u.p.distance_to(target.p)<reach+float(target.size)*0.35:
			u.angle=u.p.angle_to_point(target.p)
			if visible:
				beams.append([u.p,target.p,Color(spec.color)])
			var dmg=float(spec.dmg)*(1+int(upgrades.droneTech)*0.4)*dt
			damage(w,target,dmg,visible)
			if spec.key=="excavator":
				for r in w.rocks.duplicate():
					if r!=target and r.p.distance_to(target.p)<105:
						damage(w,r,dmg*0.45,visible)
		else:
			move_unit(u,target.p,float(spec.spd),dt)
	elif stock>0:
		u.returning=true
	else:
		move_unit(u,player if u.companion and visible else home+Vector2.from_angle(float(u.kind))*80,float(spec.spd)*0.5,dt)
	if cap>0:
		collect(w,u.p,hold,cap,50,dt)

func move_unit(u: Dictionary,p: Vector2,speed: float,dt: float):
	if u.p.distance_to(p)>1:
		u.angle=u.p.angle_to_point(p)
		u.p=u.p.move_toward(p,speed*dt)

func royalty() -> float:
	var n=0.0
	for i in range(worlds.size()):
		if worlds[i].done:
			n+=2*(i+1)*(i+1)
	return n

func check_finish(w: Dictionary,i: int):
	if w.done or not w.rocks.is_empty() or not w.ore.is_empty():
		return
	if i==current and total(cargo)>0:
		return
	for u in w.units:
		if total(u.cargo)>0:
			return
	w.done=true
	unlocked=maxi(unlocked,mini(i+2,worlds.size()))
	credits+=500*(i+1)*(i+1)
	notify("Contract complete: "+data.PLANETS[i].name)
	save_game()

func _process(dt):
	if data.is_empty():
		return
	tick+=dt
	beams.clear()
	var w=world()
	for i in range(unlocked):
		orbit(worlds[i],dt)
	var direction=Vector2(float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))-float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))-float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
	if direction.length()>0:
		returning=false
	if returning:
		var home=port(w,player)
		direction=player.direction_to(home) if player.distance_to(home)>15 else Vector2.ZERO
		if direction==Vector2.ZERO:
			returning=false
	var speed=(200+int(upgrades.engine)*27)*float(data.HULLS[hull_id].spd)*[1.0,1.32,1.75][module("engine")]
	velocity=velocity.lerp(direction.normalized()*speed,minf(1,dt*5.4))
	player=(player+velocity*dt).limit_length(float(data.PLANETS[current].radius)+300)
	if direction.length()>0:
		facing=direction.angle()
	var fire=Input.is_physical_key_pressed(KEY_SPACE)
	var mouse=Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not shop.visible
	var reach=150+int(upgrades.range)*32+[0,-35,35,95][module("weapon")]
	if fire or mouse:
		var r=nearest(player,w.rocks,reach+30) if fire else nearest(get_global_mouse_position(),w.rocks,75)
		if not r.is_empty() and player.distance_to(r.p)<=reach+float(r.size):
			facing=player.angle_to_point(r.p)
			beams.append([player,r.p,Color("#a1ffe1")])
			var dmg=45*pow(1.65,int(upgrades.laser))*float(data.HULLS[hull_id].hp)*[1.0,2.1,1.6,4.3][module("weapon")]*dt
			damage(w,r,dmg,true)
			if module("weapon")==2:
				for other in w.rocks.duplicate():
					if other!=r and other.p.distance_to(r.p)<100:
						damage(w,other,dmg*0.65,true)
	collect(w,player,cargo,capacity(),42+int(upgrades.tractor)*24+(95 if module("utility")==1 else 0),dt)
	if player.distance_to(port(w,player))<56:
		deliver(w,cargo)
	for i in range(unlocked):
		var q=worlds[i]
		for u in q.units:
			unit_step(q,u,dt,i==current)
		check_finish(q,i)
	credits+=royalty()*dt
	for i in range(particles.size()-1,-1,-1):
		var p=particles[i]
		p.p+=p.v*dt
		p.life-=dt
		if p.life<=0:
			particles.remove_at(i)
	camera.position=camera.position.lerp(player,minf(1,dt*8))
	camera.zoom=Vector2.ONE*zoom
	msg_time=maxf(0,msg_time-dt)
	hud_tick+=dt
	save_tick+=dt
	if hud_tick>0.2:
		hud_tick=0
		update_hud()
	if save_tick>8:
		save_tick=0
		save_game()
	queue_redraw()

func sprite(key: String,pos: Vector2,angle: float,size: float):
	var tex: Texture2D=sprites[key]
	draw_set_transform(pos,angle,Vector2.ONE*size)
	draw_texture(tex,-tex.get_size()/2)
	draw_set_transform(Vector2.ZERO)

func _draw():
	if data.is_empty() or camera==null:
		return
	var w=world()
	for s in stars:
		var q=s+camera.position*0.2
		draw_rect(Rect2(q,Vector2(2,2)),Color("#344a63"))
	var p=data.PLANETS[current]
	var center=camera.position*0.8+Vector2(350,-220)/zoom
	var radius=175/zoom
	draw_circle(center,radius+4/zoom,Color("#1c3349"))
	draw_circle(center,radius,Color(p.shade))
	draw_circle(center-Vector2(13,12)/zoom,radius*0.91,Color(p.color))
	for j in range(12):
		var pos=center+Vector2(sin(j*4.1)*0.55,cos(j*7.2)*0.6)*radius
		draw_rect(Rect2(pos,Vector2(radius*0.25,radius*0.055)),Color(p.land))
	draw_station(Vector2.ZERO,Color("#75d8c2"))
	for b in w.structures:
		draw_station(b.p,Color("#e7b772") if b.key=="refinery" else Color("#a68de8"))
	for r in w.rocks:
		var key=["rock_a","rock_b","rock_c"][int(r.id)%3]+str(int(r.type))
		sprite(key,r.p,float(r.spin),float(r.size)/7)
		if r.hp<r.max:
			draw_rect(Rect2(r.p+Vector2(-r.size, r.size+5),Vector2(r.size*2,3)),Color("#25374b"))
			draw_rect(Rect2(r.p+Vector2(-r.size,r.size+5),Vector2(r.size*2*r.hp/r.max,3)),Color(data.RES[int(r.type)].color))
		if module("utility")==2 and player.distance_to(r.p)<340:
			draw_string(ThemeDB.fallback_font,r.p+Vector2(-20,-r.size-8),("★ " if r.rare else "")+data.RES[int(r.type)].name,HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("#e9e2ad"))
	for o in w.ore:
		draw_rect(Rect2(o.p-Vector2(3,3),Vector2(6,6)),Color(data.RES[int(o.type)].color))
	for u in w.units:
		sprite(data.UNITS[int(u.kind)].key,u.p,float(u.angle),1.6+int(u.kind)*0.22)
	for b in beams:
		draw_line(b[0],b[1],b[2],2)
		draw_line(b[0],b[1],Color("#d6fff0"),0.7)
	for a in particles:
		draw_rect(Rect2(a.p,Vector2(3,3)),Color(data.RES[int(a.type)].color))
	sprite(HULL_KEYS[hull_id],player,facing,2.5+hull_id*0.22)

func draw_station(pos: Vector2,color: Color):
	draw_rect(Rect2(pos-Vector2(36,36),Vector2(72,72)),Color("#253b50"))
	draw_rect(Rect2(pos-Vector2(29,29),Vector2(58,58)),Color("#526b80"))
	draw_rect(Rect2(pos-Vector2(22,22),Vector2(44,44)),Color("#192a3c"))
	draw_rect(Rect2(pos-Vector2(12,12),Vector2(24,24)),color)
	for i in range(4):
		var v=Vector2.from_angle(i*PI/2)
		draw_line(pos+v*34,pos+v*58,Color("#687e90"),14)
		draw_line(pos+v*50,pos+v*58,color,8)

func notify(s: String):
	msg=s
	msg_time=4

func make_ui():
	var layer=CanvasLayer.new()
	add_child(layer)
	var root=Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter=Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	var panel=PanelContainer.new()
	panel.position=Vector2(12,12)
	root.add_child(panel)
	hud=Label.new()
	hud.add_theme_font_size_override("font_size",16)
	panel.add_child(hud)
	info=Label.new()
	info.position=Vector2(12,485)
	info.add_theme_color_override("font_color",Color("#a7e2d6"))
	root.add_child(info)
	var bar=HBoxContainer.new()
	bar.position=Vector2(620,12)
	root.add_child(bar)
	for name in ["Command","Planets","Return"]:
		var button=Button.new()
		button.text=name
		button.pressed.connect(func():
			if name=="Return":
				returning=true
			else:
				tab="Planets" if name=="Planets" else "Upgrades"
				shop.visible=not shop.visible if name=="Command" else true
				refresh_shop()
		)
		bar.add_child(button)
	shop=PanelContainer.new()
	shop.position=Vector2(572,54)
	shop.size=Vector2(376,470)
	root.add_child(shop)
	var v=VBoxContainer.new()
	shop.add_child(v)
	for group in [["Upgrades","Loadout","Fleet","Industry"],["Hulls","Research","Planets","Close"]]:
		var row=HBoxContainer.new()
		v.add_child(row)
		for name in group:
			var btn=Button.new()
			btn.text=name
			btn.pressed.connect(func():
				if name=="Close":
					shop.hide()
				else:
					tab=name
					refresh_shop()
			)
			row.add_child(btn)
	var scroll=ScrollContainer.new()
	scroll.custom_minimum_size=Vector2(350,390)
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	v.add_child(scroll)
	list=VBoxContainer.new()
	list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	shop.hide()

func update_hud():
	var p=data.PLANETS[current]
	hud.text="BELTBREAKER  V0.3 • GODOT 4.8  |  "+p.name.to_upper()+"\n"+str(int(credits))+" CR  |  Cargo "+str(total(cargo))+"/"+str(capacity())+"\nClearance "+str(snappedf(100*(1-float(world().rocks.size())/float(p.count)),0.1))+"%  |  Fleet "+str(world().units.size())+"\nBlueprints "+str(blueprints)+"  |  Royalties "+str(int(royalty()))+"/s"
	info.text=msg if msg_time>0 else "WASD move • SPACE mine • E command • M planets • R return • wheel zoom"

func _unhandled_input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_E:
				shop.visible=not shop.visible
				refresh_shop()
			KEY_M:
				tab="Planets"
				shop.show()
				refresh_shop()
			KEY_R:
				returning=true
			KEY_ESCAPE:
				shop.hide()
	if event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_WHEEL_UP:
			zoom=clampf(zoom*1.13,0.13,1.8)
		if event.button_index==MOUSE_BUTTON_WHEEL_DOWN:
			zoom=clampf(zoom/1.13,0.13,1.8)

func offer(title: String,desc: String,cost: int,action: Callable,locked: bool=false):
	var button=Button.new()
	button.text=title+"  |  "+(str(cost)+" CR" if cost>0 else "SELECT")+"\n"+desc
	button.alignment=HORIZONTAL_ALIGNMENT_LEFT
	button.disabled=locked
	button.pressed.connect(func():
		action.call()
		update_hud()
		refresh_shop()
		save_game()
	)
	list.add_child(button)

func power(slot: String,index: int) -> bool:
	var n=0
	for k in data.EQUIPMENT:
		if k!="reactor":
			n+=int(data.EQUIPMENT[k][index if k==slot else module(k)].power)
	return n<=int(data.EQUIPMENT.reactor[index if slot=="reactor" else module("reactor")].capacity)

func equip(slot: String,i: int):
	var m=data.EQUIPMENT[slot][i]
	if not power(slot,i) or (m.has("research") and not research.get(m.research,false)):
		return
	if slot=="cargo" and total(cargo)>capacity()-[0,40,140][module("cargo")]+[0,40,140][i]:
		return
	if not owned[slot].has(i):
		if not spend(float(m.cost)):
			return
		owned[slot].append(i)
	equipment[slot]=i
	if slot=="bay":
		for u in world().units.duplicate():
			if u.companion:
				deliver(world(),u.cargo)
				world().units.erase(u)
		if i==1 or i==3:
			add_unit(world(),0,true)
		if i==2 or i==3:
			add_unit(world(),1,true)

func refresh_shop():
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	match tab:
		"Upgrades":
			for u in data.UP:
				var cost=price(u.base,u.grow,upgrades[u.key])
				offer(u.name+" Lv "+str(upgrades[u.key]),u.desc,cost,func():
					if upgrades[u.key]<int(u.max) and spend(cost):
						upgrades[u.key]+=1
				,upgrades[u.key]>=int(u.max))
		"Fleet":
			for i in range(data.UNITS.size()):
				var u=data.UNITS[i]
				var count=world().units.filter(func(x): return int(x.kind)==i).size()
				var discount=minf(0.45,world().structures.filter(func(x): return x.key=="factory").size()*0.15)
				var cost=roundi(price(u.price,u.grow,count)*(1-discount))
				offer(u.name+" ×"+str(count),u.desc,cost,func():
					if world().units.size()<100 and (i!=9 or research.get("industrial",false)) and spend(cost):
						add_unit(world(),i)
						if i==7:
							for j in range(4 if research.get("carrier",false) else 2):
								add_unit(world(),j%2)
				,i==9 and not research.get("industrial",false))
		"Hulls":
			for i in range(data.HULLS.size()):
				var h=data.HULLS[i]
				var cost=0 if hull_owned.has(i) else int(h.price)
				offer(h.name+(" [ACTIVE]" if i==hull_id else ""),h.desc,cost,func():
					if total(cargo)<=capacity()-int(data.HULLS[hull_id].cap)+int(h.cap) and spend(cost):
						if not hull_owned.has(i):
							hull_owned.append(i)
						hull_id=i
				,h.has("research") and not research.get(h.research,false))
		"Loadout":
			for slot in data.EQUIPMENT:
				for i in range(data.EQUIPMENT[slot].size()):
					var m=data.EQUIPMENT[slot][i]
					offer(slot.to_upper()+": "+m.name+(" [ACTIVE]" if module(slot)==i else ""),str(m.get("power",m.get("capacity",0)))+" power",0 if owned[slot].has(i) else int(m.cost),func(): equip(slot,i),not power(slot,i) or (m.has("research") and not research.get(m.research,false)))
		"Industry":
			for b in data.STRUCTURES:
				offer(b.name,b.desc,int(b.cost),func():
					if world().structures.size()<16 and spend(float(b.cost)):
						var pos=Vector2.from_angle((sector(player)+0.5)*TAU/8)*float(data.PLANETS[current].radius)*0.67
						pos+=Vector2(65,50)*world().structures.size()
						world().structures.append({"key":b.key,"p":pos})
				)
			for i in range(9):
				offer("Sector "+str(i+1) if i<8 else "All sectors","Fleet priority",0,func():
					for u in world().units:
						u.sector=i if i<8 else -1
				)
		"Research":
			for r in data.RESEARCH:
				offer(r.name,str(int(r.n))+" blueprints",0,func():
					if blueprints>=int(r.n) and not research.get(r.key,false):
						blueprints-=int(r.n)
						research[r.key]=true
				,research.get(r.key,false))
		"Planets":
			for i in range(data.PLANETS.size()):
				var p=data.PLANETS[i]
				offer(p.name,p.type+(" • CLEARED" if worlds[i].done else " • "+str(worlds[i].rocks.size())+" rocks"),0,func():
					if i<unlocked and total(cargo)==0:
						var companions: Array=[]
						for u in world().units.duplicate():
							if u.companion:
								deliver(world(),u.cargo)
								world().units.erase(u)
								u.p=Vector2.ZERO
								companions.append(u)
						current=i
						world().units.append_array(companions)
						player=Vector2.ZERO
						velocity=Vector2.ZERO
						camera.position=player
						particles.clear()
						shop.hide()
				,i>=unlocked or i==current)

func save_game():
	var f=FileAccess.open(SAVE,FileAccess.WRITE)
	if f:
		f.store_var({"worlds":worlds,"upgrades":upgrades,"equipment":equipment,"owned":owned,"research":research,"hull_owned":hull_owned,"hull_id":hull_id,"credits":credits,"blueprints":blueprints,"current":current,"unlocked":unlocked,"player":player,"cargo":cargo,"mined":mined,"sold":sold})

func load_game():
	if not FileAccess.file_exists(SAVE) or "--smoke" in OS.get_cmdline_user_args():
		return
	var f=FileAccess.open(SAVE,FileAccess.READ)
	if not f:
		return
	var s=f.get_var()
	if not s is Dictionary or not s.has("worlds"):
		return
	worlds=s.worlds
	upgrades=s.upgrades
	equipment=s.equipment
	owned=s.owned
	research=s.research
	hull_owned=s.hull_owned
	hull_id=s.hull_id
	credits=s.credits
	blueprints=s.blueprints
	current=s.current
	unlocked=s.unlocked
	player=s.player
	cargo=s.cargo
	mined=s.mined
	sold=s.sold

func run_smoke():
	assert(worlds.size()==8)
	var w=world()
	var r=w.rocks[0]
	var before=r.p
	orbit(w,1.0)
	assert(before.distance_to(r.p)>10)
	assert(absf(before.length()-r.p.length())<0.01)
	damage(w,r,r.hp+1,false)
	assert(not w.rocks.has(r))
	assert(not w.ore.is_empty())
	var hold=empty_cargo()
	for i in range(200):
		collect(w,r.p,hold,100,100,0.033)
	assert(total(hold)>0)
	deliver(w,hold)
	assert(credits>0 and total(hold)==0)
	assert(not power("weapon",3))
	print("Godot smoke: generation, orbit, destruction, collection, delivery and reactor limits passed")
	get_tree().quit()
