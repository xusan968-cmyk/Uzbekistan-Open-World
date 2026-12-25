extends RefCounted

const TEAM_SIZE = 11
const TOTAL = TEAM_SIZE*2
const DURATION = 300.0
const HUMAN_SLOTS = [9,10,7,6,5,8,3,2,4,1,0]
const ROLE_SLOTS = {"keeper":[0],"defender":[1,2,3,4],"midfielder":[7,6,5,8],"forward":[9,10]}
const ROLE_NAMES = {"keeper":"Вратарь","defender":"Защитник","midfielder":"ЦП","forward":"Нападающий"}
var hands_owner = -1
var hands_left = 0.0
var half_length = 52.5
var half_width = 34.0
var players: Dictionary = {}
var positions: Array[Vector3] = []
var velocities: Array[Vector3] = []
var targets: Array[Vector3] = []
var headings: Array[float] = []
var cooldowns: Array[float] = []
var kick_poses: Array[float] = []
var ball = Vector3(0,.12,0)
var ball_velocity = Vector3.ZERO
var score = [0,0]
var elapsed = 0.0
var half = 1
var phase = "idle"
var phase_left = 0.0
var restart_team = 0
var last_touch = -1
var ai_left = 0.0
var ai_cursor = 0
var sequence = 0
var ball_owner = -1
var possession_time = 0.0
var release_left = 0.0
var pass_request_slot = -1
var request_left = 0.0
var slides: Array[float] = []
var slide_directions: Array[Vector3] = []
var slide_cooldowns: Array[float] = []
var duel_time: Array[float]=[]
var pass_receiver=-1
var receive_left=0.0

func _init() -> void:
	for i in TOTAL:
		positions.append(Vector3.ZERO); velocities.append(Vector3.ZERO); targets.append(Vector3.ZERO)
		headings.append(0.0); cooldowns.append(0.0); kick_poses.append(0.0)
		slides.append(0.0); slide_directions.append(Vector3.RIGHT); slide_cooldowns.append(0.0)
		duel_time.append(0.0)
	reset_positions()

func attack(team: int) -> float:
	return (1.0 if team==0 else -1.0)*(1.0 if half==1 else -1.0)

func formation(index: int) -> Vector3:
	var slot = index%TEAM_SIZE
	var d = attack(index/TEAM_SIZE)
	var line = -1.0
	var spread = 0.0
	if slot==0: line = -.92
	elif slot<=4: line = -.58; spread = (slot-2.5)/2.4
	elif slot<=8: line = -.27; spread = (slot-6.5)/2.4
	else: line = -.07; spread = (slot-9.5)*.5
	return Vector3(line*half_length*d,0,spread*half_width)

func reset_positions() -> void:
	for i in TOTAL:
		positions[i] = formation(i)
		velocities[i] = Vector3.ZERO
		targets[i] = positions[i]
		headings[i] = PI*.5*attack(i/TEAM_SIZE)
	ball = Vector3(0,.12,0)
	ball_velocity = Vector3.ZERO
	ball_owner = -1; possession_time = 0; release_left = .15
	pass_request_slot = -1; request_left = 0
	pass_receiver=-1; receive_left=0
	for i in TOTAL: duel_time[i]=0
	for i in TOTAL: slides[i] = 0; slide_cooldowns[i] = 0
	var taker = restart_team*TEAM_SIZE+9
	for slot in players.values():
		if slot/TEAM_SIZE==restart_team and slot%TEAM_SIZE!=0: taker = slot; break
	positions[taker] = Vector3(-attack(restart_team)*.62,0,0)
	targets[taker] = positions[taker]
	claim(taker)
	ai_left = 0

func role(index: int) -> String:
	var slot = index%TEAM_SIZE
	return "keeper" if slot==0 else ("defender" if slot<=4 else ("midfielder" if slot<=8 else "forward"))

func in_penalty_area(index: int) -> bool:
	return absf(positions[index].x)<=half_length and attack(index/TEAM_SIZE)*positions[index].x < -half_length+minf(16.5,half_length*.42) and absf(positions[index].z)<minf(20.16,half_width*.75)

func catch_ball(i: int) -> bool:
	if phase!="play" or role(i)!="keeper" or not in_penalty_area(i) or cooldowns[i]>0 or slides[i]>0 or hands_owner==i: return false
	if ball_owner>=0 and ball_owner!=i: return false
	var reach=2.1 if players.find_key(i)!=null else 1.45
	if ball.y>2.5 or Vector2(ball.x-positions[i].x,ball.z-positions[i].z).length()>reach: return false
	claim(i); hands_owner = i; hands_left = 6.0; cooldowns[i] = .35
	ball = positions[i]+Vector3(sin(headings[i])*.45,1.05,cos(headings[i])*.45)
	return true

func add_player(peer: int,team: int,position_role: String="forward") -> bool:
	if team not in [0,1] or not ROLE_SLOTS.has(position_role): return false
	var used = players.values()
	if players.has(peer): used.erase(players[peer])
	var chosen = -1
	for slot in ROLE_SLOTS[position_role]:
		if team*TEAM_SIZE+slot not in used: chosen = team*TEAM_SIZE+slot; break
	if chosen<0: return false
	players[peer] = chosen
	if phase=="idle": start()
	return true

func remove_player(peer: int) -> void:
	players.erase(peer)
	if players.is_empty(): phase = "idle"

func start() -> void:
	score = [0,0]; elapsed = 0.0; half = 1; last_touch = -1
	restart_team = 0
	reset_positions()
	phase = "kickoff"; phase_left = 2.0

func human_position(peer: int,at: Vector3,heading: float,delta: float) -> void:
	if not players.has(peer) or not at.is_finite() or not is_finite(heading): return
	var i: int = players[peer]
	var target = Vector3(clampf(at.x,-half_length-2,half_length+2),0,clampf(at.z,-half_width-2,half_width+2))
	velocities[i] = ((target-positions[i])/maxf(delta,.01)).limit_length(8.0)
	positions[i] = target
	headings[i] = heading

func kick(peer: int,kind: String,forward: Vector3) -> bool:
	if not players.has(peer): return false
	if kind=="request": return request_pass(players[peer])
	if kind=="tackle": return start_slide(players[peer],forward)
	if kind=="catch": return catch_ball(players[peer])
	return kick_slot(players[peer],kind,forward)

func kick_slot(i: int,kind: String,forward: Vector3) -> bool:
	if phase!="play" or kind not in ["shot","pass"] or cooldowns[i]>0 or slides[i]>0 or ball.y>1.65: return false
	if ball_owner>=0 and ball_owner!=i: return false
	if Vector2(ball.x-positions[i].x,ball.z-positions[i].z).length()>2.35: return false
	if not forward.is_finite() or forward.length_squared()<.01: return false
	var team: int = i/TEAM_SIZE
	var direction = Vector3(forward.x,0,forward.z).normalized()
	if direction.length_squared()<.01:return false
	if kind=="pass":
		var best = -INF
		var recipient = -1
		for j in range(team*TEAM_SIZE,(team+1)*TEAM_SIZE):
			if j==i: continue
			var offset = positions[j]-positions[i]
			var distance = offset.length()
			var alignment=offset.normalized().dot(direction)
			# A requested pass behind the player must not override their aim.
			if alignment<.94:continue
			var merit = alignment-distance*.002
			if request_left>0 and pass_request_slot==j:merit+=.02
			var reach = 75 if role(i)=="keeper" else (60 if role(i)=="midfielder" else 34)
			if distance>4 and distance<reach and merit>best:
				best = merit
				recipient = j
		if recipient>=0: return pass_to(i,recipient)
	ball_velocity = direction*((25.0 if role(i)=="forward" else 22.0) if kind=="shot" else (24.0 if role(i)=="keeper" else 14.0))
	ball_velocity.y = 4.2 if kind=="shot" else (1.0 if kind=="pass" else .3)
	if kind=="shot" and role(i)=="forward": ball_velocity.y = 2.8
	hands_owner = -1
	last_touch = i; cooldowns[i] = .45; kick_poses[i] = .34
	pass_receiver=-1; receive_left=0
	ball_owner = -1; possession_time = 0; release_left = .22
	return true

func request_pass(i: int) -> bool:
	if phase!="play" or i==ball_owner: return false
	pass_request_slot = i; request_left = 3.0
	if ball_owner>=0 and ball_owner/TEAM_SIZE==i/TEAM_SIZE and ball_owner not in players.values():
		return pass_to(ball_owner,i)
	return true

func pass_to(from: int,to: int) -> bool:
	if phase!="play" or from==to or from/TEAM_SIZE!=to/TEAM_SIZE or cooldowns[from]>0 or slides[from]>0: return false
	if ball_owner>=0 and ball_owner!=from: return false
	var distance = positions[from].distance_to(positions[to])
	var reach = 75 if role(from)=="keeper" else (60 if role(from)=="midfielder" else 45)
	if distance<1.2 or distance>reach: return false
	var speed = clampf(distance*.5+5,7,24 if role(from)=="keeper" else (20 if role(from)=="midfielder" else 16))
	var lead = minf(1.4,distance/speed) if role(from)=="midfielder" else minf(.3,distance/28)
	var target = positions[to]+velocities[to]*lead
	var direction = (target-Vector3(ball.x,0,ball.z)).normalized()
	if role(from)!="midfielder" and players.find_key(from)==null: direction = direction.rotated(Vector3.UP,sin(float(sequence+from*13+to*7))*.035)
	ball_velocity = direction*speed
	ball_velocity.y = 3.5 if role(from)=="keeper" and distance>30 else .45
	hands_owner = -1
	ball_owner = -1; possession_time = 0; release_left = .18
	last_touch = from; cooldowns[from] = .5; kick_poses[from] = .34
	pass_receiver=to; receive_left=clampf(distance/speed+.7,.8,3.5)
	return true

func start_slide(i: int,forward: Vector3) -> bool:
	if phase!="play" or slide_cooldowns[i]>0 or not forward.is_finite() or Vector2(forward.x,forward.z).length_squared()<.01: return false
	slides[i] = .95; slide_cooldowns[i] = 1.25 if role(i)=="defender" else 1.8
	if players.find_key(i)==null: slide_cooldowns[i]=2.6 if role(i)=="defender" else 3.2
	slide_directions[i] = Vector3(forward.x,0,forward.z).normalized()
	if ball_owner==i:
		hands_owner = -1
		ball_owner = -1; release_left = .3; ball_velocity = slide_directions[i]*4
	return true

func claim(i: int) -> void:
	hands_owner = -1
	ball_owner = i; possession_time = 0; last_touch = i
	pass_receiver=-1; receive_left=0
	for j in TOTAL: duel_time[j]=0
	ball_velocity = Vector3.ZERO

func think() -> void:
	preload("res://game_football_brain.gd").think(self)
	ai_cursor += 1

func step(delta: float) -> void:
	if phase=="idle" or phase=="full_time": return
	for i in TOTAL:
		cooldowns[i] = maxf(0,cooldowns[i]-delta)
		kick_poses[i] = maxf(0,kick_poses[i]-delta)
		slides[i] = maxf(0,slides[i]-delta)
		slide_cooldowns[i] = maxf(0,slide_cooldowns[i]-delta)
	release_left = maxf(0,release_left-delta)
	receive_left=maxf(0,receive_left-delta)
	if receive_left<=0: pass_receiver=-1
	request_left = maxf(0,request_left-delta)
	if request_left<=0: pass_request_slot = -1
	if phase!="play":
		phase_left -= delta
		if phase_left<=0:
			if phase=="goal" or phase=="half_time": reset_positions(); sequence += 1
			phase = "play"
		return
	if ball_owner>=0: possession_time += delta
	if hands_owner>=0:
		hands_left -= delta
		if ball_owner!=hands_owner or not in_penalty_area(hands_owner) or hands_left<=0: hands_owner = -1
	elapsed += delta
	if half==1 and elapsed>=DURATION*.5:
		half = 2; restart_team = 1; phase = "half_time"; phase_left = 3; return
	if elapsed>=DURATION: phase = "full_time"; return
	ai_left -= delta
	if ai_left<=0: ai_left += .20; think()
	var humans = players.values()
	for i in TOTAL:
		if i in humans: continue
		var offset = targets[i]-positions[i]
		if slides[i]>.25: velocities[i] = slide_directions[i]*7.3*slides[i]
		elif slides[i]>0: velocities[i] = Vector3.ZERO
		else:
			var top_speed = 6.05 if i==ball_owner else (5.4 if i%TEAM_SIZE!=0 else 4.5)
			var desired = offset.limit_length(1.0)*top_speed
			velocities[i] = velocities[i].move_toward(desired,delta*17.0)
		positions[i] += velocities[i]*(delta if slides[i]>.25 else minf(delta,offset.length()/maxf(.01,velocities[i].length())))
		var watch = velocities[i] if velocities[i].length_squared()>1.0 else Vector3(ball.x,0,ball.z)-positions[i]
		if watch.length_squared()>.01: headings[i] = rotate_toward(headings[i],atan2(watch.x,watch.z),delta*7.5)
	var old = ball
	if ball_owner>=0:
		var i = ball_owner
		var forward = Vector3(sin(headings[i]),0,cos(headings[i]))
		var distance = .58+minf(.17,velocities[i].length()*.022)
		var target = positions[i]+forward*(.45 if hands_owner==i else distance)+Vector3.UP*(1.05 if hands_owner==i else (.12+.012*absf(sin(possession_time*10))*minf(1,velocities[i].length())))
		ball = ball.move_toward(target,maxf(10,velocities[i].length()+4)*delta)
		ball_velocity = velocities[i]
	else:
		ball_velocity.y -= 9.8*delta
		ball += ball_velocity*delta
	if ball.y<.12:
		ball.y = .12
		ball_velocity.y = -ball_velocity.y*.48 if ball_velocity.y<-.6 else 0
		var horizontal = Vector2(ball_velocity.x,ball_velocity.z).move_toward(Vector2.ZERO,2.4*delta)
		ball_velocity.x = horizontal.x; ball_velocity.z = horizontal.y
	for i in TOTAL:
		var separation = Vector2(ball.x-positions[i].x,ball.z-positions[i].z)
		var contest=false
		# Both controlled keepers and NPC keepers use their hands in their own area.
		if i%TEAM_SIZE==0 and ball_owner<0 and in_penalty_area(i):
			var closest = Geometry3D.get_closest_point_to_segment(positions[i]+Vector3.UP*1.05,old,ball)
			var catch_reach=1.5 if i in humans else 1.05
			if closest.distance_to(positions[i]+Vector3.UP*1.05)<catch_reach and closest.y<2.5 and cooldowns[i]<=0:
				ball = closest
			if catch_ball(i): continue
		if slides[i]>.25 and ball.y<.75 and separation.length()<(2.35 if role(i)=="defender" else 1.8) and ball_owner!=i:
			var offset = Vector3(ball.x-positions[i].x,0,ball.z-positions[i].z)
			if offset.normalized().dot(slide_directions[i])>.25 and (ball_owner<0 or ball_owner/TEAM_SIZE!=i/TEAM_SIZE):
				ball_owner = -1; release_left = .25; last_touch = i
				ball_velocity = slide_directions[i]*4+Vector3.UP*.4
		var receiving=i==pass_receiver and receive_left>0 and ball_owner<0
		if ball.y<(.95 if receiving else .75) and separation.length()<(1.4 if receiving else .95) and cooldowns[i]<=0 and slides[i]<=0:
			if i%TEAM_SIZE==0 and ball_owner!=i and ball_velocity.length()>5:
				ball_velocity = Vector3(attack(i/TEAM_SIZE)*9,2,-ball.z*.3)
				cooldowns[i] = .6; last_touch = i; ball_owner = -1; release_left = .3
			elif ball_owner<0 and release_left<=0 and ball_velocity.length()<(25 if receiving else 17):
				claim(i)
			elif ball_owner>=0 and i/TEAM_SIZE!=ball_owner/TEAM_SIZE and possession_time>1.0 and separation.length()<(.64 if role(i)=="defender" else .46):
				var owner_forward=Vector2(sin(headings[ball_owner]),cos(headings[ball_owner]))
				var challenger=Vector2(positions[i].x-positions[ball_owner].x,positions[i].z-positions[ball_owner].z)
				contest=challenger.normalized().dot(owner_forward)>-.05
				if contest:
					duel_time[i]+=delta
					if duel_time[i]>(.30 if role(i)=="defender" else .42): claim(i); cooldowns[i]=.65
		if not contest: duel_time[i]=0
	if absf(ball.x)>half_length:
		var edge = signf(ball.x)*half_length
		var crossing = old.lerp(ball,clampf((edge-old.x)/(ball.x-old.x),0,1)) if absf(ball.x-old.x)>.00001 else ball
		if absf(crossing.z)<3.66-.11 and crossing.y<2.44-.11:
			var team = 0 if attack(0)*edge>0 else 1
			score[team] += 1; restart_team = 1-team; phase = "goal"; phase_left = 2.6
			ball_velocity = Vector3.ZERO
			ball_owner = -1
		else: restart(Vector3(signf(ball.x)*(half_length-5),.12,clampf(ball.z,-half_width+1,half_width-1)))
	elif absf(ball.z)>half_width:
		restart(Vector3(clampf(ball.x,-half_length+2,half_length-2),.12,signf(ball.z)*(half_width-.7)))

func restart(at: Vector3) -> void:
	ball = at; ball_velocity = Vector3.ZERO
	ball_owner = -1; release_left = .2
	phase = "restart"; phase_left = 1.3
	var team = 1-int(last_touch/TEAM_SIZE) if last_touch>=0 else 0
	var nearest = team*TEAM_SIZE+9
	var best = INF
	for i in range(team*TEAM_SIZE+1,(team+1)*TEAM_SIZE):
		if i in players.values(): continue
		var distance = positions[i].distance_squared_to(at)
		if distance<best: nearest = i; best = distance
	positions[nearest] = Vector3(at.x-attack(team)*.6,0,at.z)
	headings[nearest] = PI*.5*attack(team)
	claim(nearest)

func snapshot() -> Dictionary:
	return {"players":players.duplicate(),"positions":positions.duplicate(),"headings":headings.duplicate(),
		"velocities":velocities.duplicate(),"kick_poses":kick_poses.duplicate(),"ball":ball,"ball_velocity":ball_velocity,
		"score":score.duplicate(),"elapsed":elapsed,"half":half,"phase":phase,"sequence":sequence,
		"phase_left":phase_left,"restart_team":restart_team,"last_touch":last_touch,"ball_owner":ball_owner,
		"possession_time":possession_time,"release_left":release_left,"pass_request_slot":pass_request_slot,"request_left":request_left,
		"slides":slides.duplicate(),"slide_directions":slide_directions.duplicate(),"slide_cooldowns":slide_cooldowns.duplicate(),"hands_owner":hands_owner,"hands_left":hands_left,
		"duel_time":duel_time.duplicate(),"pass_receiver":pass_receiver,"receive_left":receive_left}

func receive(state: Dictionary) -> bool:
	if state.get("positions") is PackedVector3Array:
		if state.positions.size()!=TOTAL or not state.get("velocities") is PackedByteArray or state.velocities.size()!=TOTAL: return false
		if not state.get("headings") is PackedFloat32Array or state.headings.size()!=TOTAL or not state.get("kick_poses") is PackedByteArray or state.kick_poses.size()!=TOTAL: return false
		state = state.duplicate()
		state.positions = Array(state.positions); state.headings = Array(state.headings)
		var decoded_velocities = []
		for i in TOTAL: decoded_velocities.append(Vector3(sin(state.headings[i]),0,cos(state.headings[i]))*float(state.velocities[i])*9/255)
		state.velocities = decoded_velocities
		var poses = []
		for value in state.kick_poses: poses.append(float(value)*.34/255)
		state.kick_poses = poses
		if not state.get("slides") is PackedByteArray or state.slides.size()!=TOTAL or not state.get("slide_directions") is PackedFloat32Array or state.slide_directions.size()!=TOTAL: return false
		var timers = []; var directions = []
		for i in TOTAL:
			timers.append(float(state.slides[i])/255)
			directions.append(Vector3(sin(state.slide_directions[i]),0,cos(state.slide_directions[i])))
		state.slides = timers; state.slide_directions = directions
	if not state.get("ball") is Vector3 or not state.ball.is_finite() or not state.get("positions") is Array or state.positions.size()!=TOTAL: return false
	for p in state.positions:
		if not p is Vector3 or not p.is_finite(): return false
	if not state.get("players") is Dictionary or state.players.size()>TOTAL: return false
	var slots = []
	for peer in state.players:
		var index = state.players[peer]
		if not peer is int or not index is int or index<0 or index>=TOTAL or index in slots: return false
		slots.append(index)
	for key in ["headings","velocities","kick_poses"]:
		if not state.get(key) is Array or state[key].size()!=TOTAL: return false
	for i in TOTAL:
		if not state.headings[i] is float or not is_finite(state.headings[i]) or not state.velocities[i] is Vector3 or not state.velocities[i].is_finite(): return false
		if not state.kick_poses[i] is float or not is_finite(state.kick_poses[i]): return false
	if not state.get("ball_velocity") is Vector3 or not state.ball_velocity.is_finite(): return false
	if not state.get("score") is Array or state.score.size()!=2: return false
	for value in state.score:
		if not value is int or value<0 or value>1000: return false
	if state.get("phase","") not in ["idle","kickoff","play","goal","restart","half_time","full_time"]: return false
	if not state.get("elapsed") is float or not is_finite(state.elapsed): return false
	players = state.players.duplicate()
	positions.assign(state.positions); headings.assign(state.headings); velocities.assign(state.velocities); kick_poses.assign(state.kick_poses)
	ball = state.ball; ball_velocity = state.ball_velocity; score = state.score.duplicate()
	elapsed = state.elapsed; half = state.half; phase = state.phase; sequence = state.sequence
	phase_left = maxf(0,float(state.get("phase_left",0)))
	restart_team = clampi(int(state.get("restart_team",0)),0,1); last_touch = clampi(int(state.get("last_touch",-1)),-1,21)
	ball_owner = clampi(int(state.get("ball_owner",-1)),-1,21)
	hands_owner = clampi(int(state.get("hands_owner",-1)),-1,21); hands_left = clampf(float(state.get("hands_left",0)),0,6)
	possession_time = maxf(0,float(state.get("possession_time",0))); release_left = maxf(0,float(state.get("release_left",0)))
	pass_request_slot = clampi(int(state.get("pass_request_slot",-1)),-1,21); request_left = maxf(0,float(state.get("request_left",0)))
	if state.get("slides") is Array and state.slides.size()==TOTAL: slides.assign(state.slides)
	if state.get("slide_directions") is Array and state.slide_directions.size()==TOTAL: slide_directions.assign(state.slide_directions)
	if state.get("slide_cooldowns") is Array and state.slide_cooldowns.size()==TOTAL: slide_cooldowns.assign(state.slide_cooldowns)
	if state.get("duel_time") is Array and state.duel_time.size()==TOTAL: duel_time.assign(state.duel_time)
	pass_receiver=clampi(int(state.get("pass_receiver",-1)),-1,21); receive_left=clampf(float(state.get("receive_left",0)),0,3.5)
	return true

func network_snapshot() -> Dictionary:
	var state = snapshot()
	state.positions = PackedVector3Array(positions)
	var speeds = PackedByteArray()
	for value in velocities: speeds.append(clampi(roundi(value.length()/9*255),0,255))
	state.velocities = speeds
	state.headings = PackedFloat32Array(headings)
	var poses = PackedByteArray()
	for value in kick_poses: poses.append(clampi(roundi(value/.34*255),0,255))
	state.kick_poses = poses
	var timers = PackedByteArray(); var angles = PackedFloat32Array()
	for i in TOTAL:
		timers.append(clampi(roundi(slides[i]*255),0,255))
		angles.append(atan2(slide_directions[i].x,slide_directions[i].z))
	state.slides = timers; state.slide_directions = angles
	state.erase("slide_cooldowns"); state.erase("possession_time"); state.erase("release_left")
	state.erase("duel_time"); state.erase("pass_receiver"); state.erase("receive_left")
	return state
