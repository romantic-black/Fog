extends Control

const Harbor=preload("res://scripts/harbor.gd")
const INK=Color("07161e")
const PAPER=Color("f7edd5")
const MUTED=Color("a3bec2")
const CYAN=Color("75e3d4")
const ORANGE=Color("ffb45e")
const RED=Color("ff7257")
const PANEL=Color("06141eeb")
const DIM=Color("55808a55")
const FULL=Rect2(0,0,1440,810)
var app
var font=SystemFont.new()
var heavy=SystemFont.new()
var digits=SystemFont.new()
var page="home"
var hot=0
var buttons=[]
var ip=LineEdit.new()
var notice=""
var expires=0.0
var map_open=false
var hit=0.0
var fade:ShaderMaterial
var addresses=""
var help_from="home"

func setup(game):
	app=game
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=MOUSE_FILTER_IGNORE
	font.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","Arial"])
	heavy.font_names=font.font_names
	heavy.font_weight=850
	digits.font_names=PackedStringArray(["Bahnschrift","Consolas","DejaVu Sans Mono"])
	digits.font_weight=600
	var layer=ColorRect.new()
	layer.mouse_filter=MOUSE_FILTER_IGNORE
	layer.size=FULL.size
	fade=ShaderMaterial.new()
	fade.shader=preload("res://scripts/night.gdshader")
	layer.material=fade
	layer.show_behind_parent=true
	add_child(layer)
	ip.position=Vector2(96,366)
	ip.size=Vector2(418,56)
	ip.placeholder_text="输入房主的局域网 IP"
	ip.text="127.0.0.1"
	ip.max_length=48
	ip.add_theme_font_override("font",font)
	ip.add_theme_font_size_override("font_size",22)
	ip.text_submitted.connect(func(_addr):app.choose("join"))
	add_child(ip)
	var local=[]
	for addr in IP.get_local_addresses():
		if addr.contains(".") and not addr.contains(":") and not addr.begins_with("169.254.") and not addr.begins_with("127."):
			local.append(addr)
	addresses="   /   ".join(local.slice(0,3)) if local else "127.0.0.1"
	show_page("home")

func show_page(id:String):
	page=id
	expires=0.0
	hot=0
	buttons.clear()
	map_open=false
	ip.visible=id=="lan"
	ip.release_focus()
	if id=="play":
		Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	else:
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		app.voice.transmit(false)
	queue_redraw()

func toast(txt:String):
	notice=txt
	expires=2.4

func _process(dt):
	hit=maxf(0,hit-dt*1.35)
	expires=maxf(0,expires-dt)
	var live=app.session.active
	var p=app.sim.players[app.session.slot] if live else null
	fade.set_shader_parameter("menu",0.0 if page=="play" else 1.0)
	fade.set_shader_parameter("shade",1.0 if live and p.id==0 else 0.0)
	fade.set_shader_parameter("blind",app.world.threat*0.22 if live else 0.0)
	fade.set_shader_parameter("hit",maxf(hit,0.7 if live and p.pain>0 else 0.0))
	queue_redraw()

func menu_input(event:InputEvent):
	if event is InputEventMouseMotion or (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed):
		for j in buttons.size():
			if buttons[j][0].has_point(get_local_mouse_position()):
				hot=j
				if event is InputEventMouseButton:
					app.choose(buttons[j][1])
				break
	if event is InputEventKey and event.pressed and not event.echo and not ip.has_focus() and not buttons.is_empty():
		match event.keycode:
			KEY_UP,KEY_W:
				hot=posmod(hot-1,buttons.size())
			KEY_DOWN,KEY_S:
				hot=(hot+1)%buttons.size()
			KEY_ENTER,KEY_SPACE:
				app.choose(buttons[mini(hot,buttons.size()-1)][1])

func _txt(x:float,y:float,txt:String,sz:int=20,col:Color=PAPER,weight:int=0,align:int=0):
	var f:Font=[font,heavy,digits][weight]
	if align!=0:
		x-=f.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x*(0.5 if align==1 else 1.0)
	draw_string(f,Vector2(roundf(x),roundf(y)),txt,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,col)

func _line(x:float,y:float,w:float,col:Color=DIM):
	draw_rect(Rect2(x,y,w,1),col)

func _button(y:int,id:String,txt:String,en:String="",x:int=96,w:int=418):
	var rect=Rect2(x,y,w,54)
	var sel=hot==buttons.size()
	var c=INK if sel else PAPER
	draw_rect(rect,ORANGE if sel else Color("102834e6"))
	if not sel:
		draw_rect(rect,DIM,false,1)
	draw_rect(Rect2(x,y,4,54),PAPER if sel else Color("367581"))
	_txt(x+23,y+35,txt,21,c,1)
	_txt(x+w-25,y+34,en,15,INK if sel else MUTED,2,2)
	buttons.append([rect,id])

func _logo(x:int,y:int):
	draw_arc(Vector2(x,y),20,0.0,TAU,48,ORANGE,2,true)
	draw_colored_polygon(PackedVector2Array([Vector2(x-4,y-6),Vector2(x+4,y-6),Vector2(x+7,y+8),Vector2(x-7,y+8)]),ORANGE)
	draw_rect(Rect2(x-4,y-13,8,5),ORANGE)
	for side in [-1,1]:
		draw_line(Vector2(x+side*6,y-9),Vector2(x+side*13,y-6),ORANGE,1.8)
	_line(x-11,y+11,22,ORANGE)

func _heading(title:String,tag:String):
	_logo(118,91)
	_txt(158,98,"F O G W A T C H    /    "+tag,18,ORANGE,2)
	_txt(91,207,title,58,PAPER,1)
	_line(96,238,418)

func _draw():
	buttons.clear()
	if page=="play":
		_hud()
	elif page=="manual":
		_manual()
	else:
		if app.session.active:
			draw_rect(FULL,Color("03121a7a"))
		match page:
			"home":
				_logo(118,99)
				_txt(157,107,"负二层    /    地下候船区",19,MUTED,1)
				_txt(90,239,"雾港夜班",101,PAPER,1)
				_txt(98,285,"F  O  G  W  A  T  C  H",27,ORANGE,2)
				_line(378,277,137,ORANGE)
				_txt(97,354,"雾里有人喊你。听清是谁，再开门。",21,MUTED)
				_button(416,"solo","单人试玩","SOLO   /   AI")
				_button(482,"lan","局域网联机","LAN   /   2 – 5")
				_button(548,"manual","值班手册","FIELD GUIDE")
				_button(614,"quit","退出","QUIT")
			"solo":
				_heading("选择身份","SOLO")
				_txt(96,286,"巡夜人找齐三枚保险丝，听潮客靠声音追猎。",19,MUTED)
				_txt(96,324,"空位由 AI 接管。安心探路时只有你一人。",18,MUTED)
				_button(368,"human","巡夜人","SURVIVOR")
				_button(433,"ghost","听潮客","HUNTER")
				_button(498,"safe","安心探路","NO HUNTER")
				_button(563,"count","巡夜人总数     %d 人"%app.crew,"CHANGE   +")
				_button(628,"home","返回","ESC")
			"lan":
				_heading("局域网联机","LOCAL NETWORK")
				_button(268,"host","创建房间","HOST")
				_txt(96,353,"或输入房主 IP 地址",17,MUTED)
				_button(439,"join","加入房间","JOIN")
				_txt(96,536,"同一台电脑可用 127.0.0.1 测试。",17,MUTED)
				_txt(96,570,"入局后按住 V 说话，附近的鬼也能听到。",17,ORANGE)
				_button(628,"home","返回","ESC")
			"connecting":
				_heading("正在连接","CONNECTING")
				_txt(96,318,ip.text,23,CYAN,2)
				_button(482,"cancel","取消","ESC")
			"lobby":
				_lobby()
			"pause":
				_heading("值班中" if app.session.net else "已暂停","BREAK")
				_txt(96,287,"联机对局仍在进行" if app.session.net else "单人时间已暂停",19,ORANGE)
				_button(335,"resume","继续","ESC")
				_button(400,"manual","值班手册","FIELD GUIDE")
				_button(465,"sound","声音   "+("关" if app.sound.muted else "开"),"M")
				_button(530,"sensitivity","鼠标灵敏度    %d"%app.sensitivity,"CHANGE   +")
				_button(595,"home","离开本局","LEAVE")
			"end":
				_result()
		_txt(96,760,"F11   全屏       M   静音       Esc   返回",16,MUTED)
		_txt(1364,760,"LEVEL   B2      /      DEMO   0.2.0",17,PAPER,2,2)
	if expires>0 and not map_open:
		var w=font.get_string_size(notice,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x+62
		var y=76 if page=="play" else 700
		draw_rect(Rect2(720-w/2,y-31,w,46),PANEL)
		_txt(720,y,notice,19,ORANGE,0,1)

func _lobby():
	var r=app.session
	_heading("候船室","ROOM")
	_txt(96,278,"本机 IP    "+addresses if r.server else "已连接    "+ip.text,17,CYAN)
	var mine=multiplayer.get_unique_id()
	var g=r.hunter
	var name_ghost="AI" if g==0 else ("你" if g==mine else "%02d 号"%(r.roster.find(g)+1))
	_txt(96,321,"真人 %d / 5      听潮客  ·  %s"%[r.roster.size(),name_ghost],22,PAPER,1)
	_txt(96,360,"巡夜人 %d 位，空位自动补 AI。"%r.crew_size,18,MUTED)
	if r.server:
		_button(397,"start","开始值班","START")
	else:
		_txt(96,433,"等待房主开局…",20,ORANGE)
	if g==0 or g==mine:
		if r.roster.size()==5:
			_txt(96,498,"房间已满，你将扮演听潮客。",18,MUTED)
		else:
			_button(462,"role","改当巡夜人" if g==mine else "申请当听潮客","ROLE")
	else:
		_txt(96,498,"听潮客已有玩家，你将扮演巡夜人。",18,MUTED)
	if r.server:
		_button(527,"size","巡夜人总数     %d 人"%r.crew_size,"CHANGE   +")
	_button(611,"home","退出房间","LEAVE")

func _result():
	var s=app.sim
	var human_win=s.result=="escape"
	_heading("巡夜人撤离" if human_win else "听潮客获胜","SHIFT REPORT")
	_txt(96,285,{"caught":"巡夜人全部倒下","timeout":"末班船已离港","escape":"南闸通电，末班船出发"}[s.result],21,ORANGE,1)
	_txt(96,339,"用时  %s        总闸  %d / 3"%[_clock(s.time),s.installed],21,PAPER)
	_txt(96,393,"投瓶  %d        救起  %d        穿管  %d"%[s.scores.throws,s.scores.revives,s.scores.ducts],19,MUTED)
	_txt(96,434,"扑中  %d        逼退听潮客  %d 次"%[s.scores.hits,s.scores.retreats],19,MUTED)
	if app.session.server:
		_button(506,"again","返回候船室" if app.session.net else "再来一局","AGAIN")
	else:
		_txt(96,541,"等待房主返回候船室…",20,CYAN)
	_button(574,"home","返回主菜单","ESC")

func _manual():
	draw_rect(FULL,Color("04121bf5"))
	_logo(115,82)
	_txt(155,94,"地下候船区    /    B2   FIELD GUIDE",29,PAPER,1)
	_line(96,129,1248)
	_txt(96,197,"01    巡夜人",30,ORANGE,1)
	_txt(768,197,"02    听潮客",30,CYAN,1)
	var left=[
		"从四个房间取三枚保险丝，每次只能带一枚。",
		"在中央配电间南侧按 E 装入，通电后去南闸撤离。",
		"F 开合打火机，只能照近处。Ctrl 轻步可藏起脚步。",
		"按 Q 投瓶误导听潮客。G 可把保险丝留给同伴。",
		"青灯开关能保住一小块地方 18 秒，再等 36 秒。",
		"Shift 快走会暴露你。地板上的格栅能通向别处。",
		"被扑两次会倒下。靠近同伴按 E 扶起，留意身后。"]
	var right=[
		"七分钟内拦住所有人。你能感知墙壁和门的形状。",
		"可听见的脚步和说话会在墙后显出短暂的人形。",
		"安静的人会消失。门、管道和碎瓶只留下波纹。",
		"按住右键凝听，走得更慢，能听见更远的动静。",
		"左键向前扑抓。浓雾时能扑得更远，撞墙会停。",
		"通电的灯会打断扑击，逼你退回暗处，雾也会散。",
		"在上箭头下按 E 钻入天花板。落地前有金属声。"]
	for i in left.size():
		_txt(96,251+i*44,left[i],20,PAPER)
		_txt(768,251+i*44,right[i],20,PAPER)
	_line(96,566,1248)
	_txt(96,613,"WASD  移动       鼠标  转向       E  交互       空格  敲响       Tab  按住看地图       V  按住说话       Esc  菜单",20,CYAN,1)
	_txt(96,658,"联机通话范围约 10 米，鬼能听到约 15 米，隔墙距离更短。说话，即使藏在墙后也会显形。",18,MUTED)
	_button(705,"back","返回","ESC")

func _clock(seconds:float) -> String:
	var sec=maxi(0,ceili(seconds))
	return "%02d:%02d"%[floori(sec/60.0),sec%60]

func _prompt(obj:Dictionary,p:Dictionary,s) -> String:
	var k:int=obj.index
	match obj.kind:
		"rescue":return "E   扶起同伴"
		"glass":return "空瓶已满" if p.glass>=2 else "E   拾取桌上的空瓶"
		"fuse":return "已携带保险丝" if p.fuse else ("总闸已通电" if s.installed>=3 else "E   拾取保险丝")
		"door":return "E   关上隔断门" if s.opened[k] else "E   推开隔断门"
		"lamp":
			var l=s.lamps[k]
			if l.cd>0:
				return "电路恢复中    %d s"%ceili(l.cd)
			return "灯还亮着    %d s"%ceili(l.on) if l.on>0 else "E   接通顶灯   /   18 秒"
		"duct":
			if p.grate_cd>0:
				return "稍作停留    %d s"%ceili(p.grate_cd)
			return ("E   攀入顶管    " if p.id==0 else "E   钻进地管    ")+Harbor.DUCT_NAMES[k>>1]
		"panel":return "E   装入保险丝" if p.fuse else "总闸缺少保险丝"
		"exit":return "E   拉闸撤离" if s.installed>=3 else "南闸尚未通电"
	return ""

func _hud():
	var s=app.sim
	var slot:int=app.session.slot
	var p=s.players[slot]
	var ghost=slot==0
	var col=CYAN if ghost else ORANGE
	if map_open:
		_map(s,p)
		return
	var goal="找三枚保险丝"
	if ghost:
		goal="守住南闸"
	elif p.fuse:
		goal="带往中央配电间南侧"
	if s.installed>=3 and not ghost:
		goal="南闸已通电，按 E 撤离"
	_txt(54,65,"B2     /     "+goal,20,PAPER,1)
	_line(54,79,224,Color(col,0.45))
	for i in 3:
		var x=62+i*22
		draw_rect(Rect2(x-6,95,13,8),col if i<s.installed else Color("4a5656"))
	_txt(136,106,"安心探路" if s.practice else _clock(s.ROUND_TIME-s.time),17,ORANGE if s.time>360 else MUTED,1 if s.practice else 2)
	if not ghost:
		var index=0
		for q in s.players:
			if q.id==0 or q.id==slot:
				continue
			var status="倒地" if q.hp<=0 else ("带着保险丝" if q.fuse else "同行")
			_txt(1384,61+27*index,("%02d   "%q.id)+("AI   " if q.owner==0 else "")+status,16,RED if q.hp<=0 else MUTED,1,2)
			index+=1
	if app.voice.enabled:
		_txt(720,69,"正在说话" if app.voice.peak>0.008 else "通话中 · 未检测到声音",18,CYAN,1,1)
	elif app.sound.muted:
		_txt(720,69,"已静音",18,MUTED,1,1)
	if p.vent>=0:
		_txt(720,596,"正在穿过    "+Harbor.DUCT_NAMES[p.vent],22,PAPER,1,1)
		draw_rect(Rect2(548,622,344,3),DIM)
		draw_rect(Rect2(548,622,344*p.progress,3),col)
		_txt(720,662,"W   加速        S   放慢        出口会发出声响",18,MUTED,1,1)
		return
	if p.hp<=0:
		_txt(720,532,"你已倒地    /    等待救援",25,RED,1,1)
		_txt(720,574,"按 V 呼救，听潮客也能听见。" if app.session.net else "同伴会设法来救你。",18,PAPER,0,1)
		return
	var obj=s.target(slot)
	if not obj.is_empty():
		var prompt=_prompt(obj,p,s)
		var w=heavy.get_string_size(prompt,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x+60
		draw_rect(Rect2(720-w/2,553,w,48),PANEL)
		_txt(720,584,prompt,20,PAPER,1,1)
	if ghost:
		var charged=p.mist>=50
		var status="凝听中" if p.keys&s.LISTEN else ("浓雾" if charged else "薄雾")
		_txt(54,741,status,23,CYAN,1)
		_txt(54,771,"右键  凝听     左键  扑抓",17,MUTED)
		_txt(1384,741,("等待  %.1f s"%p.dash) if p.dash>0 else ("可远扑" if charged else "可近扑"),21,PAPER,1,2)
		if p.pain>0:
			_txt(720,227,"灯光刺痛了你，正在退回暗处",22,ORANGE,1,1)
	else:
		var status="轻步" if p.keys&s.SNEAK else ("气喘" if p.winded else ("快走" if p.speed>2.6 else "巡夜人"))
		_txt(54,753,status+("    ·    受伤" if p.hp<100 else ""),19,RED if p.hp<100 else MUTED,1)
		_txt(1384,741,"空瓶   %d / 2"%p.glass+("      保险丝" if p.fuse else ""),21,ORANGE if p.fuse else PAPER,1,2)
		_txt(1384,771,"Q   投瓶      F   火机      Ctrl   轻步",16,MUTED,0,2)
		for j in s.lamps.size():
			if s.lamps[j].on>0 and Harbor.LIGHTS[j].distance_to(p.pos)<s.LAMP_R and s.protected_at(p.pos):
				_txt(720,690,"灯下安全     %d s"%ceili(s.lamps[j].on),18,ORANGE,1,1)
				break
	_txt(720,761,"Tab  地图     空格  敲响     "+("V  通话     " if app.session.net else "")+"Esc  菜单",16,MUTED,0,1)

func _map(s,p):
	draw_rect(FULL,Color("04111cf5"))
	var scale_px=14.0
	var c=Vector2(421,405)
	for i in 4:
		var v:Vector2=Harbor.WINGS[i]
		var center=c+v*12*scale_px
		draw_rect(Rect2(center-Vector2.ONE*98,Vector2.ONE*196),Color(Color(Harbor.TINTS[i]),0.29))
	for obj in s.land.solids:
		var rect=Rect2(c+(obj.pos-obj.size*0.5)*scale_px,obj.size*scale_px)
		draw_rect(rect,Color("87a6ae") if obj.kind in ["wall","outer","divider","breaker"] else Color("36505a"))
	for j in Harbor.DUCTS.size():
		var duct=Harbor.DUCTS[j]
		if (p.id==0)!=duct[2]:
			continue
		var a=c+duct[0]*scale_px
		var b=c+duct[1]*scale_px
		draw_dashed_line(a,b,Color("ab8abc"),1.9,5)
		for pt in [a,b]:
			draw_circle(pt,10,Color("392c4c"))
			_txt(pt.x,pt.y+5,str(j-2 if p.id==0 else j+1),14,PAPER,2,1)
	for i in 4:
		var v:Vector2=Harbor.WINGS[i]
		var center=c+v*12*scale_px
		_txt(center.x,center.y+6,char(65+i)+" "+Harbor.SIGNS[i],16,PAPER,1,1)
		var fuse=c+Harbor.FUSES[i]*scale_px
		draw_rect(Rect2(fuse-Vector2(5,8),Vector2(10,16)),ORANGE)
	for d in s.land.doors:
		draw_rect(Rect2(c+d.box.position*scale_px,d.box.size*scale_px),Color("698792"))
	for loc in Harbor.SWITCHES:
		draw_arc(c+loc*scale_px,6,0,TAU,16,CYAN,3,true)
	_txt(c.x,c.y+1,"总闸",17,INK,1,1)
	draw_circle(c+Harbor.PANEL*scale_px,6,ORANGE)
	_txt(c.x,c.y+329,"南  闸",18,CYAN,1,1)
	_txt(c.x,c.y-328,"北   N",18,MUTED,1,1)
	var arrow=c+app.world.local_pos*scale_px
	var dir=Harbor.forward(app.world.face_yaw)
	draw_circle(arrow,14,INK)
	draw_colored_polygon(PackedVector2Array([arrow+dir*13,arrow-dir*8+dir.orthogonal()*8,arrow-dir*5,arrow-dir*8-dir.orthogonal()*8]),PAPER)
	_txt(835,153,"地下候船区",42,PAPER,1)
	_txt(837,204,"B 2     /     疏 散 平 面 图",18,MUTED)
	_line(837,236,435)
	_txt(837,287,"橙色方块     保险丝原位",20,ORANGE,1)
	_txt(837,332,"青色圆环     可用顶灯的开关",20,CYAN,1)
	_txt(837,377,"紫色虚线     "+("天花板通道" if p.id==0 else "地板通风管"),20,Color("cdb0db"),1)
	_txt(837,422,"白色箭头     你的位置与朝向",20,PAPER,1)
	if p.id!=0:
		_txt(837,501,"任取三枚，回中央总闸南面逐枚装入。",20,PAPER)
		_txt(837,545,"档案室、医务室的顶灯无法修复。",19,MUTED)
	else:
		_txt(837,501,"听见响动，抄近路去堵住出口。",20,PAPER)
		_txt(837,545,"听不到人声或脚步，人形就会消失。",19,MUTED)
	_txt(837,660,"松开 Tab 收起    /    对局仍在进行",18,ORANGE,1)
