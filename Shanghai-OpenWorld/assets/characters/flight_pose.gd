extends SkeletonModifier3D

var weight := 0.0
var landing := false
var braking := false
var launch := false
var time := 0.0
var joints: Dictionary = {}

func _process_modification() -> void:
	if weight <= .001:
		return
	var rig := get_skeleton()
	if joints.is_empty():
		for name in ["LeftArm","RightArm","LeftForeArm","RightForeArm","LeftUpLeg","RightUpLeg","LeftLeg","RightLeg","Spine2","Head"]:
			joints[name] = rig.find_bone(name)
	var flap := sin(time * 15.0) * .024
	var intent := .44 if braking else (.21 if landing else .16)
	_rotate(rig,"LeftArm", Vector3(.22,0,intent+flap))
	_rotate(rig,"RightArm", Vector3(.22,0,-intent+flap))
	_rotate(rig,"LeftForeArm",Vector3(-.38 if launch else -.17,0,.04))
	_rotate(rig,"RightForeArm",Vector3(-.35 if launch else -.2,0,-.04))
	_rotate(rig,"LeftUpLeg",Vector3(.30 if landing else .10,0,.05))
	_rotate(rig,"RightUpLeg",Vector3(.18 if landing else .06,0,-.04))
	_rotate(rig,"LeftLeg",Vector3(-.47 if landing else -.18,0,0))
	_rotate(rig,"RightLeg",Vector3(-.32 if landing else -.26,0,0))
	_rotate(rig,"Spine2",Vector3(-.19,0,flap*.65))
	_rotate(rig,"Head",Vector3(.28 if not landing else -.11,0,0))

func _rotate(rig: Skeleton3D, name: String, angles: Vector3) -> void:
	var bone: int = joints[name]
	if bone >= 0:
		rig.set_bone_pose_rotation(bone, rig.get_bone_pose_rotation(bone) * Quaternion.from_euler(angles * weight))
