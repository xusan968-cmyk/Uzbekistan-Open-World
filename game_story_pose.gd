extends RefCounted

static func apply(avatar: Node3D,mode: String,time: float,weight: float=1.0) -> void:
	var pulse = sin(time*2.1)
	var reach = smoothstep(0.0,.8,time)*weight
	match mode:
		"watch","look","epilogue":
			var away=mode=="look"
			avatar.chest.rotation.x=(.09 if away else .015)+.012*pulse
			avatar.chest.rotation.y=sin(time*.95)*(.18 if away else .036)
			avatar.limbs[0].rotation.x=-.13*reach
			avatar.elbows[0].rotation.x=-.16*reach
			avatar.elbows[1].rotation.x=-.11*reach
			if avatar.get("face_rig")!=null:
				avatar.face_rig.rotation.x=(.17 if away else .035*sin(time*2.9))*reach
				avatar.face_rig.rotation.y=(-.38 if away else .035)*reach
		"read":
			avatar.chest.rotation.x=.17*reach
			for side in 2:
				avatar.limbs[side*2].rotation=Vector3(-.46*reach,(.24 if side==0 else -.24)*reach,0)
				avatar.elbows[side].rotation.x=-(1.23+.07*pulse)*reach
			if avatar.get("face_rig")!=null:avatar.face_rig.rotation.x=.27*reach
		"talk":
			avatar.limbs[0].rotation.x = (-.46-.24*pulse)*reach
			avatar.elbows[0].rotation.x = (-.76+.19*pulse)*reach
			avatar.limbs[2].rotation.z = -.12*reach
			avatar.chest.rotation.y=.08*reach*sin(time*1.6)
		"give","receive":
			var extend=reach*(1.0-smoothstep(1.52,2.8,time)*.82)
			avatar.limbs[0].rotation.x = -1.18*extend
			avatar.elbows[0].rotation.x = -.39*extend
			avatar.chest.rotation.x = .075*reach
		"injured":
			avatar.frame.position.y = -.49*weight
			avatar.chest.rotation.x = .30*weight
			for side in 2:
				avatar.limbs[side*2+1].rotation.x = -.88*weight
				avatar.knees[side].rotation.x = 1.50*weight
			avatar.elbows[0].rotation.x = -1.2*weight
		"help":
			var bend = sin(clampf(time/3.5,0,1)*PI)*weight
			avatar.frame.position.y = -.30*bend
			avatar.chest.rotation.x = .40*bend
			for side in 2:
				avatar.limbs[side*2].rotation.x = -.80*weight
				avatar.elbows[side].rotation.x = -.50*weight
				avatar.knees[side].rotation.x = .65*bend
		"call","photo":
			avatar.hold_phone(reach)
			if mode=="photo":
				avatar.limbs[0].rotation.x = -1.20*reach
				avatar.elbows[0].rotation.x = -.68*reach
				avatar.limbs[2].rotation.x = -.91*reach
				avatar.elbows[1].rotation.x = -.80*reach
		"celebrate":
			avatar.limbs[0].rotation.x = -.9*reach
			avatar.elbows[0].rotation.x = -1.4*reach
	if avatar.has_method("dialogue_pose"): avatar.dialogue_pose(mode,time,weight)
	avatar.update_clothing_pose()
