extends RefCounted

const HIP_HEIGHT = .896
const THIGH = .425
const SHIN = .407
const CHEST_HEIGHT = .99
const CHEST_BONE = 7

static func run_amount(speed: float) -> float:
	return smoothstep(3.35,7.4,speed)

static func stance_fraction(speed: float) -> float:
	return lerpf(.63,.43,run_amount(speed))

static func stride_span(speed: float) -> float:
	return lerpf(.56,.96,smoothstep(1.1,7.1,speed))

static func cadence(speed: float) -> float:
	return clampf(speed*stance_fraction(speed)/stride_span(speed),.22,lerpf(2.25,2.8,run_amount(speed)))

static func pelvis_height(cycle: float, effort: float, run: float) -> float:
	return lerpf(-.018,-.062,run)*effort - cos(TAU*cycle*2)*lerpf(.009,.017,run)*effort

static func chest_angles(cycle: float, effort: float, run: float, air: float, time: float) -> Vector3:
	var swing = sin(TAU*cycle)
	var idle = sin(time*2.35)*(1-effort)*.009
	return Vector3(lerpf(.010,.125,run)*effort+idle+.10*air,
		cos(TAU*cycle)*lerpf(.021,.060,run)*effort,
		swing*lerpf(.007,.022,run)*effort)

# Stance moves the sole back at ground speed. Swing lifts it over the supporting foot.
# Solve the thigh and shin rotations for that ankle position, then orient the shoe.
static func leg_angles(phase: float, speed: float, effort: float, hip_drop: float) -> Vector3:
	var run = run_amount(speed)
	var stance = stance_fraction(speed)
	var span = stride_span(speed)*effort
	var front = lerpf(.51,.445,run)*span
	var back = -lerpf(.49,.555,run)*span
	var ankle_z: float
	var lift = 0.0
	var pitch: float
	if phase<stance:
		var t = phase/stance
		ankle_z = lerpf(front,back,t)
		var heel_strike = 1-smoothstep(0.0,.22,t)
		var toe_off = smoothstep(.75,1.0,t)
		pitch = (-.16*heel_strike + lerpf(.25,.48,run)*toe_off)*effort
	else:
		var t = (phase-stance)/(1-stance)
		var push_off = sin(PI*clampf(t/.46,0.0,1.0))*run*effort
		ankle_z = lerpf(back,front,smoothstep(0,1,t))-.039*push_off
		lift = pow(sin(PI*t),1.35)*lerpf(.065,.235,run)*effort
		lift += .025*push_off
		pitch = lerpf(lerpf(.25,.48,run),-.16,smoothstep(.06,.85,t))*effort

	var shoe_edge = .170 if pitch>0 else -.055
	var sole_clearance = .062*cos(pitch)+shoe_edge*sin(pitch)
	var ankle_y = sole_clearance+lift-HIP_HEIGHT-hip_drop
	var distance = clampf(Vector2(ankle_y,ankle_z).length(),.24,THIGH+SHIN-.0005)
	var bend = PI-acos(clampf((THIGH*THIGH+SHIN*SHIN-distance*distance)/(2*THIGH*SHIN),-1,1))
	var hip = atan2(-ankle_z,-ankle_y)-atan2(SHIN*sin(bend),THIGH+SHIN*cos(bend))
	return Vector3(hip,bend,pitch-hip-bend)

static func arm_angles(phase: float, effort: float, run: float, air: float) -> Vector2:
	var backswing = cos(TAU*phase)
	var shoulder = lerpf(.19,.39,run)*backswing*effort
	var elbow = -.085-effort*lerpf(.10,.73,run)-effort*maxf(0,-backswing)*.14
	return Vector2(lerpf(shoulder,-.41,air),lerpf(elbow,-.68,air))
