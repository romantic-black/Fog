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
	fade.set_shader_parameter("blind",1.0 if live and p.stun>0 else 0.0)
	fade.set_shader_parameter("hit",maxf(hit,0.7 if live and p.burn>0 else 0.0))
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
				_txt(157,107,"回潮渡口    /    第 07 航站",19,MUTED,1)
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
		_txt(1364,760,"NIGHT   01      /      DEMO   0.1.0",17,PAPER,2,2)
	if expires>0 and not map_open:
		var w=font.get_string_size(notice,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x+62
		var y=160 if page=="play" else 700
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
	_txt(96,393,"投瓶  %d        救起  %d        砸灯  %d"%[s.scores.throws,s.scores.revives,s.scores.breaks],19,MUTED)
	_txt(96,434,"命中  %d        驱散听潮客  %d 次"%[s.scores.hits,s.scores.banish],19,MUTED)
	if app.session.server:
		_button(506,"again","返回候船室" if app.session.net else "再来一局","AGAIN")
	else:
		_txt(96,541,"等待房主返回候船室…",20,CYAN)
	_button(574,"home","返回主菜单","ESC")

func _manual():
	draw_rect(FULL,Color("04121bef"))
	_logo(115,82)
	_txt(155,94,"值班手册    /    FIELD GUIDE",29,PAPER,1)
	_line(96,129,1248)
	_txt(96,197,"01    巡夜人",30,ORANGE,1)
	_txt(768,197,"02    听潮客",30,CYAN,1)
	var left=[
		"四栋楼各有一枚保险丝，拿到三枚就够了。",
		"每次带一枚到钟楼南侧，按 E 装入总闸。",
		"通电后任一人回南闸按 E，全队获胜。",
		"F 开关手电，照准鬼会灼伤它。电池能补电。",
		"E 开路灯，亮 14 秒。关灯后冷却 17 秒。",
		"Q 或左键扔瓶，G 放保险丝，空手时放手电。",
		"Shift 跑 5 秒，Ctrl 轻步。挨两击倒地，队友按 E 救人。"]
	var right=[
		"五分钟内拖住巡夜人，或把他们全部击倒。",
		"你看不清远处的人，但能听到更远的声音。",
		"听脚步和开门声，也要小心飞向别处的瓶子。",
		"左键近身挥爪，右键向前冲刺，冷却 6 秒。",
		"E 砸坏路灯，32 秒后电路会自动恢复。",
		"强光会让你减速、哀嚎，及时躲进转角。",
		"灵体耗尽后，7 秒后从北码头重新出现。"]
	for i in left.size():
		_txt(96,251+i*44,left[i],20,PAPER)
		_txt(768,251+i*44,right[i],20,PAPER)
	_line(96,566,1248)
	_txt(96,613,"WASD  移动       鼠标  转向       E  交互       空格  敲响       Tab  按住看地图       V  按住说话       Esc  菜单",20,CYAN,1)
	_txt(96,658,"戴耳机更容易分辨方向。联机说话时，人能听到约 10 米，鬼能听到约 15 米，隔墙更短。",18,MUTED)
	_button(705,"back","返回","ESC")

func _clock(seconds:float) -> String:
	var sec=maxi(0,ceili(seconds))
	return "%02d:%02d"%[floori(sec/60.0),sec%60]

func _prompt(obj:Dictionary,p:Dictionary,s) -> String:
	var k:int=obj.index
	match obj.kind:
		"rescue":return "E   救起队友"
		"glass":return "空瓶已满" if p.glass>=3 else "E   拾取空瓶"
		"fuse":return "已携带保险丝" if p.fuse else ("总闸已通电" if s.installed>=3 else "E   拾取保险丝")
		"cell":return "需要手电" if not p.torch else ("电量充足" if p.energy>=98 else "E   电池补充  +65")
		"torch":return "已携带手电" if p.torch else "E   拾取手电"
		"door":return "E   关闭卷门" if s.opened[k] else "E   拉起卷门"
		"lamp":
			var l=s.lamps[k]
			if l.broken:
				return "灯已损坏    %d s"%ceili(l.cd)
			if p.id==0:
				return "E   砸坏路灯"
			if l.cd>0:
				return "路灯冷却    %d s"%ceili(l.cd)
			return "E   关闭路灯    %d s"%ceili(l.on) if l.on>0 else "E   点亮路灯    14 s"
		"panel":return "E   装入保险丝" if p.fuse else "总闸缺少保险丝"
		"exit":return "E   拉闸撤离" if s.installed>=3 else "南闸未通电"
	return ""

func _hud():
	var s=app.sim
	var slot:int=app.session.slot
	var p=s.players[slot]
	var ghost=slot==0
	var col=RED if ghost else ORANGE
	if map_open:
		_map(s,p)
		return
	draw_rect(Rect2(35,33,368,103),PANEL)
	draw_rect(Rect2(35,33,4,103),col)
	_txt(60,69,"总闸",21,PAPER,1)
	for i in 3:
		var x=122+32*i
		draw_rect(Rect2(x,51,24,18),CYAN if i<s.installed else Color("32434a"))
		draw_rect(Rect2(x+6,55,12,10),INK)
	_txt(379,71,"探路" if s.practice else _clock(s.ROUND_TIME-s.time),26,ORANGE if s.time>240 else PAPER,1 if s.practice else 2,2)
	var goal="去楼内找保险丝，按住 Tab 看图"
	if ghost:
		goal="听声追猎，阻止巡夜人离港"
	elif p.fuse:
		goal="去钟楼南面，按 E 装入保险丝"
	if s.installed>=3:
		goal="守住南闸" if ghost else "南闸通电，回南闸按 E 撤离"
	_txt(60,111,goal,19,CYAN)
	draw_rect(Rect2(1173,33,232,64),PANEL)
	_txt(1192,74,"听潮客" if ghost else "巡夜人  %02d"%slot,21,col,1)
	_txt(1384,74,"SOLO" if not app.session.net else "LAN",18,MUTED,2,2)
	if not ghost:
		for q in s.players:
			if q.id==0 or q.id==slot:
				continue
			var status="倒地" if q.hp<=0 else ("携带保险丝" if q.fuse else "行动中")
			var index=q.id-(1 if q.id>slot else 0)
			draw_rect(Rect2(1173,69+index*34,232,32),Color("07161ec2"))
			_txt(1191,92+index*34,("%02d   "%q.id)+("AI" if q.owner==0 else "同伴"),16,MUTED,1)
			_txt(1386,92+index*34,status,16,RED if q.hp<=0 else CYAN,1,2)
	var active=app.voice.enabled
	if active or app.sound.muted:
		_txt(720,70,("正在说话" if app.voice.peak>0.008 else "按住通话 · 未检测到声音") if active else "已静音",18,CYAN,1,1)
	if ghost and p.stun>0:
		_txt(720,393,"灵体消散",46,RED,1,1)
		_txt(720,448,"%d 秒后返回北码头"%ceili(p.stun),23,PAPER,1,1)
		return
	if p.hp<=0:
		draw_rect(Rect2(0,510,1440,86),PANEL)
		_txt(720,545,"你已倒地   /   等待救援",24,RED,1,1)
		_txt(720,577,"按 V 向附近的同伴求助，听潮客也能听见。" if app.session.net else "同伴会尝试绕开听潮客来救你。",18,PAPER,0,1)
		return
	var obj=s.target(slot)
	var focus=not obj.is_empty()
	draw_arc(Vector2(720,405),8 if focus else 3,0,TAU,24,INK,3.5,true)
	draw_arc(Vector2(720,405),8 if focus else 3,0,TAU,24,CYAN if focus else PAPER,1.75,true)
	if focus:
		var prompt=_prompt(obj,p,s)
		var w=heavy.get_string_size(prompt,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x+54
		draw_rect(Rect2(720-w/2,459,w,51),PANEL)
		_txt(720,492,prompt,21,CYAN,1,1)
	draw_rect(Rect2(35,682,318,91),PANEL)
	_txt(55,719,"灵体" if ghost else "生命",17,MUTED,1)
	_meter(110,706,216,p.hp,col)
	if ghost:
		_txt(55,754,"冲刺",17,MUTED,1)
		_meter(110,741,216,100.0-p.dash/6*100,CYAN)
	else:
		_txt(55,754,"手电" if p.torch else "无灯",17,MUTED,1)
		_meter(110,741,216,p.energy if p.torch else 0,CYAN if p.lit else MUTED)
		if p.stamina<99.9:
			draw_rect(Rect2(35,638,318,43),PANEL)
			_txt(55,666,"气喘" if p.winded else "耐力",17,RED if p.winded else MUTED,1)
			_meter(110,652,216,p.stamina,RED if p.winded else PAPER)
	if ghost:
		draw_rect(Rect2(1106,682,299,91),PANEL)
		_txt(1128,719,"左键   挥爪    /    右键   冲刺",18,PAPER,1)
		_txt(1128,754,"E   砸灯或开关卷门",17,CYAN)
		if p.burn>0:
			_txt(720,263,"光灼   /   离开亮处",24,RED,1,1)
	else:
		draw_rect(Rect2(1077,682,328,91),PANEL)
		_txt(1098,720,"Q   空瓶     %d / 3"%p.glass,19,PAPER,1)
		_txt(1381,720,"●  保险丝" if p.fuse else "○  保险丝",19,ORANGE if p.fuse else MUTED,1,2)
		_txt(1098,754,"F   手电      G   放下      Ctrl   轻步",16,CYAN)
	_txt(720,755,"Tab  地图     空格  敲响     "+("V  通话     " if app.session.net else "")+"Esc  菜单",17,PAPER,1,1)

func _meter(x:float,y:float,w:float,v:float,col:Color):
	draw_rect(Rect2(x,y,w,10),Color("2d4249"))
	draw_rect(Rect2(x,y,w*clampf(v/100,0,1),10),col)

func _map(s,p):
	draw_rect(FULL,Color("04111cf2"))
	var scale_px=14.0
	var c=Vector2(432,405)
	for i in 4:
		var v:Vector2=Harbor.WINGS[i]
		var center=c+v*12*scale_px
		draw_rect(Rect2(center-Vector2.ONE*98,Vector2.ONE*196),Color(Color(Harbor.TINTS[i]),0.26))
	for obj in s.land.solids:
		var rect=Rect2(c+(obj.pos-obj.size*0.5)*scale_px,obj.size*scale_px)
		draw_rect(rect,Color("87a6ae") if obj.kind in ["wall","rail","tower"] else Color("36505a"))
	for i in 4:
		var v:Vector2=Harbor.WINGS[i]
		var center=c+v*12*scale_px
		_txt(center.x,center.y+6,char(65+i)+" "+Harbor.SIGNS[i].replace(" ",""),17,PAPER,1,1)
		var fuse=c+v*Vector2(11.8,16)*scale_px
		draw_rect(Rect2(fuse-Vector2(5,8),Vector2(10,16)),ORANGE)
	for j in s.land.doors.size():
		var d=s.land.doors[j]
		draw_rect(Rect2(c+d.box.position*scale_px,d.box.size*scale_px),Color("698792"))
	for loc in Harbor.SWITCHES:
		draw_arc(c+loc*scale_px,6,0,TAU,16,CYAN,3,true)
	_txt(c.x,c.y+1,"钟楼",17,INK,1,1)
	draw_circle(c+Harbor.PANEL*scale_px,6,ORANGE)
	_txt(c.x,c.y+329,"南  闸",18,CYAN,1,1)
	_txt(c.x,c.y-328,"北   N",18,MUTED,1,1)
	var arrow=c+app.world.local_pos*scale_px
	var dir=Harbor.forward(app.world.face_yaw)
	draw_circle(arrow,14,INK)
	draw_colored_polygon(PackedVector2Array([arrow+dir*13,arrow-dir*8+dir.orthogonal()*8,arrow-dir*5,arrow-dir*8-dir.orthogonal()*8]),PAPER)
	_txt(843,169,"回潮渡口",44,PAPER,1)
	_txt(845,215,"D O C K    0 7      /      区 域 图",17,MUTED)
	_line(845,252,418)
	_txt(845,312,"橙色方块    保险丝初始位置",20,ORANGE,1)
	_txt(845,357,"青色圆环    路灯开关",20,CYAN,1)
	_txt(845,402,"白色箭头    你的位置与朝向",20,PAPER,1)
	if p.id!=0:
		_txt(845,481,"从四栋楼任选三栋，去钟楼南侧送电。",20,PAPER)
		_txt(845,525,"侧门一直敞开，卷门可以拖住追兵。",20,MUTED)
	else:
		_txt(845,481,"留心卷门和总闸的声音。",20,PAPER)
		_txt(845,525,"靠近灯杆按 E，能让路灯熄灭 32 秒。",20,MUTED)
	_txt(845,652,"松开 Tab 收起    /    对局仍在进行",18,ORANGE,1)
