extends RefCounted
## Pure match-space decisions, called by the authority at 5 Hz in every city.
static func pressure(r: RefCounted,at: Vector3,team: int) -> float:
	var nearest = INF
	for j in range((1-team)*11,(2-team)*11): nearest = minf(nearest,at.distance_to(r.positions[j]))
	return nearest

static func lane_clear(r: RefCounted,from: Vector3,to: Vector3,team: int,width: float = 1.8,shot: bool=false) -> bool:
	var a = Vector2(from.x,from.z); var b = Vector2(to.x,to.z)
	for j in range((1-team)*11,(2-team)*11):
		if shot and j%11==0: continue # A keeper is a reason to aim, not to refuse every shot.
		var p: Vector3 = r.positions[j]
		if Vector2(p.x,p.z).distance_to(Geometry2D.get_closest_point_to_segment(Vector2(p.x,p.z),a,b))<width: return false
	return true

static func recipient(r: RefCounted,i: int) -> int:
	var team: int = i/11
	var best = -INF; var chosen = -1
	var from: Vector3 = r.positions[i]
	var reach = 70.0 if i%11==0 else (55.0 if r.role(i)=="midfielder" else 40.0)
	for j in range(team*11,(team+1)*11):
		if j==i: continue
		var to: Vector3 = r.positions[j]+r.velocities[j]*.35
		var distance = from.distance_to(to)
		if distance<4 or distance>reach or not lane_clear(r,from,to,team): continue
		var space = minf(pressure(r,to,team),10)
		var advance = (to.x-from.x)*r.attack(team)
		var score = space*.65+advance*.65-distance*.045
		if advance< -5: score-=4
		if r.request_left>0 and r.pass_request_slot==j: score += 18
		if j%11==0: score -= 6
		if score>best: best = score; chosen = j
	return chosen

static func shot_target(r: RefCounted,i: int) -> Vector3:
	var team: int=i/11
	var keeper: Vector3=r.positions[(1-team)*11]
	var chosen=Vector3(r.attack(team)*r.half_length,0,0); var best=-INF
	for z in [-2.85,0.0,2.85]:
		var target=Vector3(chosen.x,0,z)
		if not lane_clear(r,r.positions[i],target,team,.85,true): continue
		var score=absf(z-keeper.z)-absf(z-r.positions[i].z)*.08
		if score>best: best=score; chosen=target
	chosen.z+=sin(float(i*7+r.ai_cursor)*.61)*.16
	return chosen

static func think(r: RefCounted) -> void:
	var humans: Array = r.players.values()
	var ground_ball = Vector3(r.ball.x,0,r.ball.z)
	for team in 2:
		var chaser = -1; var best = INF
		for i in range(team*11+1,(team+1)*11):
			var distance = r.positions[i].distance_squared_to(ground_ball)
			if distance<best: best = distance; chaser = i
		var receiving: bool=r.pass_receiver>=0 and r.receive_left>0 and int(r.pass_receiver/11)==team and r.ball_owner<0
		if receiving: chaser=r.pass_receiver
		var own_ball: bool = (r.ball_owner>=0 and int(r.ball_owner/11)==team) or receiving
		for i in range(team*11,(team+1)*11):
			if i in humans: continue
			var home: Vector3 = r.formation(i)
			var role: String = r.role(i)
			if role=="keeper":
				r.targets[i] = home+Vector3(r.attack(team)*clampf((r.ball.x-home.x)*r.attack(team)*.08,0,3),0,clampf(r.ball.z*.38,-3.4,3.4))
				if r.ball_owner<0 and r.in_penalty_area(i) and ground_ball.distance_to(home)<13:
					r.targets[i] = ground_ball+r.ball_velocity*clampf(r.positions[i].distance_to(ground_ball)/12,0,.35)
			elif i==r.ball_owner:
				var direction = Vector3(r.attack(team),0,-r.positions[i].z*.025).normalized()
				if pressure(r,r.positions[i]+direction*3,team)<2.3:
					direction = direction.rotated(Vector3.UP,(-.65 if i%2==0 else .65))
				r.targets[i] = r.positions[i]+direction*7
			elif i==chaser and (not own_ball or receiving):
				var lead = clampf(r.positions[i].distance_to(ground_ball)/12,0,.65)
				r.targets[i] = ground_ball+r.ball_velocity*Vector3(1,0,1)*lead
			else:
				var support = .16 if role=="defender" else (.45 if role=="forward" else .32)
				r.targets[i] = home+Vector3(r.ball.x*support,0,r.ball.z*.25)
				if own_ball:
					if role=="forward": r.targets[i].x=r.ball.x+r.attack(team)*12
					elif role=="midfielder": r.targets[i].x=home.x*.20+r.ball.x*.80+r.attack(team)*5
					else: r.targets[i].x=home.x*.40+r.ball.x*.60
					# Spread passing options instead of following the owner in one pile.
					r.targets[i].z += (-3.0 if i%2==0 else 3.0)
				elif role=="defender":
					var opponent = -1; var merit = INF
					for j in range((1-team)*11+5,(2-team)*11):
						var distance = home.distance_squared_to(r.positions[j])
						if distance<merit: merit = distance; opponent = j
					if opponent>=0: r.targets[i] = home.lerp(r.positions[opponent]-Vector3(r.attack(team)*2,0,0),.65)
			# Small separation is enough for 22 actors; no physics navigation per frame.
			for j in range(team*11,(team+1)*11):
				if j==i: continue
				var away: Vector3 = r.positions[i]-r.positions[j]
				if away.length_squared()<9: r.targets[i] += away.normalized()*.85
			r.targets[i].x = clampf(r.targets[i].x,-r.half_length+1,r.half_length-1)
			r.targets[i].z = clampf(r.targets[i].z,-r.half_width+1,r.half_width-1)
			r.targets[i].y = 0
			if role=="defender" and i==chaser and r.ball_owner>=0 and not own_ball and best<1.65*1.65 and r.possession_time>1.35 and (r.ai_cursor+i)%6==0:
				r.start_slide(i,ground_ball-r.positions[i])
			if i!=r.ball_owner or r.cooldowns[i]>0: continue
			var goal = shot_target(r,i)
			var threatened = pressure(r,r.positions[i],team)<3.8
			var receiver = recipient(r,i)
			if r.request_left>0 and r.pass_request_slot>=0 and int(r.pass_request_slot/11)==team and r.pass_request_slot!=i:
				r.pass_to(i,r.pass_request_slot)
			elif role!="keeper" and r.possession_time>.65 and goal.distance_to(r.positions[i])<(32 if role=="forward" else 26) and lane_clear(r,r.positions[i],goal,team,.85,true):
				r.kick_slot(i,"shot",goal-r.positions[i])
			elif receiver>=0 and r.possession_time>(.75 if threatened else (1.2 if role in ["keeper","defender"] else 1.8)):
				r.pass_to(i,receiver)
			elif role=="keeper" and r.possession_time>4.5:
				r.kick_slot(i,"pass",goal-r.positions[i])
