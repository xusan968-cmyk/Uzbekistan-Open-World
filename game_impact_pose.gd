extends RefCounted
const DURATION := 2.1

static func advance(avatar: Node3D,left: float,delta: float) -> float:
	left = maxf(0,left-delta)
	var weight := smoothstep(0,.55,left)*smoothstep(0,.22,DURATION-left) if left>0 else 0.0
	avatar.rotation.x = -PI*.47*weight
	avatar.position.y = .27*weight
	return left
