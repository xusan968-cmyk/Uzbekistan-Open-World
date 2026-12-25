extends RefCounted
## Model-specific grip profiles. First-person axes follow the camera (-Z forward).
## The same fore-end contacts drive third-person hands and exported character rigs.
const PROFILES={
	0:{"grip":Vector3(.186,-.185,-.425),"aim":Vector3(.18,-.23,-.43),"support":Vector3.ZERO,"third":Vector3(-.16,-.13,.30),"left":false,"roll":0.0,"reach":.7},
	1:{"grip":Vector3(.151,-.163,-.398),"aim":Vector3(0,-.112,-.435),"support":Vector3(-.020,-.022,-.020),"third":Vector3(-.08,0,.38),"left":true,"roll":0.0,"reach":.55},
	2:{"grip":Vector3(.19,-.22,-.41),"aim":Vector3(0,-.134,-.46),"support":Vector3(-.024,-.025,-.012),"third":Vector3(-.09,0,.40),"left":true,"roll":-.07,"reach":.7},
	3:{"grip":Vector3(.21,-.23,-.43),"aim":Vector3(0,-.158,-.47),"support":Vector3(-.006,.043,-.248),"third":Vector3(-.23,0,.39),"left":true,"roll":-.10,"reach":1.0},
	4:{"grip":Vector3(.23,-.25,-.48),"aim":Vector3(0,-.159,-.52),"support":Vector3(-.003,.028,-.35),"third":Vector3(-.25,.015,.44),"left":true,"roll":.08,"reach":1.3},
	5:{"grip":Vector3(.22,-.24,-.45),"aim":Vector3(0,-.195,-.50),"support":Vector3(.001,.082,-.347),"third":Vector3(-.24,.02,.41),"left":true,"roll":-.04,"reach":1.2},
	6:{"grip":Vector3(.22,-.25,-.53),"aim":Vector3(.05,-.20,-.57),"support":Vector3(-.015,.025,-.40),"third":Vector3(-.26,.035,.46),"left":true,"roll":.05,"reach":1.4},
	7:{"grip":Vector3(.27,-.22,-.68),"aim":Vector3(.16,-.17,-.71),"support":Vector3(-.025,-.015,-.22),"third":Vector3(-.34,.10,.34),"left":true,"roll":-.22,"reach":1.3},
	8:{"grip":Vector3(.176,-.157,-.409),"aim":Vector3(.142,-.139,-.456),"support":Vector3.ZERO,"third":Vector3(-.20,-.08,.32),"left":false,"roll":0.0,"reach":.5}}

static func profile(slot: int) -> Dictionary:return PROFILES.get(slot,PROFILES[1])

# Third-person hands use the imported rig's +Y finger axis, not the viewmodel mesh.
const TRIGGER_WRIST = Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP)
const PISTOL_SUPPORT_WRIST = Basis(Vector3.UP, Vector3(.6, 0, -.8), Vector3(-.8, 0, -.6))
const FOREND_WRIST = Basis(Vector3.UP, Vector3.RIGHT, Vector3.FORWARD)
const TRIGGER_CONTACT = Vector3(-.023, .082, .004)
const PISTOL_SUPPORT_CONTACT = Vector3(.020, .076, .008)
const FOREND_CONTACT = Vector3(.025, .079, .004)
const THIRD_SUPPORT = {
	1: Vector3(-.017, -.055, .015),
	2: Vector3(-.022, -.055, .005),
	3: Vector3(-.008, .030, -.145),
	4: Vector3(-.012, .015, -.235),
	5: Vector3(-.014, .025, -.195),
	6: Vector3(-.015, .020, -.21),
	7: Vector3(-.025, -.015, -.14)
}
const THIRD_ANCHOR = {
	3: Vector3(-.235, -.015, .245),
	4: Vector3(-.23, .02, .155),
	5: Vector3(-.22, .01, .185),
	6: Vector3(-.24, .04, .165),
	7: Vector3(-.31, .12, .18)
}

const RELOAD_SUPPORT={0:Vector3.ZERO,1:Vector3(-.04,-.15,.025),2:Vector3(-.08,-.07,.04),3:Vector3(.005,-.14,.12),4:Vector3(-.02,-.06,.24),5:Vector3(.01,-.16,.14),6:Vector3(.01,-.08,.24),7:Vector3(-.10,-.05,-.16),8:Vector3.ZERO}
static func reload_support(slot: int) -> Vector3:return RELOAD_SUPPORT.get(slot,Vector3.ZERO)
