extends RefCounted

const AREA = Vector2i(630,634)
const WIDTH = 15.4
const BOULEVARD_WIDTH = 23.0
const BOULEVARD_Z = -24.0
const MEDIAN_HALF_WIDTH = 1.15
const SIDEWALK_WIDTH = 3.0
const BASE_OFFSET = WIDTH*.25
const BOULEVARD_OFFSET = (BOULEVARD_WIDTH*.5+MEDIAN_HALF_WIDTH)*.5

static func road_width(z: float) -> float:
	return BOULEVARD_WIDTH if is_equal_approx(z,BOULEVARD_Z) else WIDTH

static func sidewalk(z: float) -> float:
	return (road_width(z)+SIDEWALK_WIDTH)*.5

static func is_boulevard(center: Vector3,heading: Vector3) -> bool:
	return absf(heading.x)>.5 and absf(center.z-BOULEVARD_Z)<11.0

static func pole_offset(index: int,z: float) -> Vector3:
	var shoulder = road_width(z)*.5
	match index:
		0: return Vector3(-10.3,.3,shoulder+4.5)
		1: return Vector3(10.3,.3,-shoulder-4.5)
		2: return Vector3(-12.2,.3,-shoulder-2.6)
		_: return Vector3(12.2,.3,shoulder+2.6)
