extends SkeletonModifier3D

const CUP_GRIP := Vector3(.023, .125, .048)

var target := Vector3.ZERO
var local_target := false
var lean := 0.0

var _spine := -1
var _pelvis := -1
var _upper := -1
var _lower := -1
var _wrist := -1


func _ready() -> void:
    var rig := get_skeleton()
    _spine = rig.find_bone("Spine")
    _pelvis = rig.find_bone("Pelvis")
    _upper = rig.find_bone("UpperArm_R")
    _lower = rig.find_bone("Forearm_R")
    _wrist = rig.find_bone("Hand_R")


func _process_modification_with_delta(_delta: float) -> void:
    if influence <= 0.0:
        return
    var rig := get_skeleton()
    var point := target if local_target else rig.to_local(target)
    if lean > 0.0:
        var spine := rig.get_bone_global_pose(_spine)
        var hips := rig.get_bone_global_pose(_pelvis).origin
        var bend := Basis(Vector3.RIGHT, lean)
        spine.origin = hips + bend * (spine.origin - hips)
        spine.basis = bend * spine.basis
        rig.set_bone_global_pose(_spine, spine)

    var shoulder := rig.get_bone_global_pose(_upper)
    var elbow := rig.get_bone_global_pose(_lower)
    var hand := rig.get_bone_global_pose(_wrist)
    var hand_basis := Basis(Quaternion(hand.basis.y.normalized(), Vector3(0, -.98, .20).normalized())) * hand.basis
    var toward := point - hand_basis * CUP_GRIP - shoulder.origin
    var direction := toward.normalized()
    if direction.is_zero_approx():
        return
    var upper_length := shoulder.origin.distance_to(elbow.origin)
    var lower_length := elbow.origin.distance_to(hand.origin)
    var reach := clampf(toward.length(), absf(upper_length - lower_length) + .015, upper_length + lower_length - .012)
    var pole := Vector3(-.85, -.36, -.23)
    var plane := (pole - direction * direction.dot(pole)).normalized()
    var along := (reach * reach + upper_length * upper_length - lower_length * lower_length) / (2.0 * reach)
    var joint := shoulder.origin + direction * along + plane * sqrt(maxf(0.0, upper_length * upper_length - along * along))
    var wrist := shoulder.origin + direction * reach
    shoulder.basis = _aim(shoulder.basis, elbow.origin - shoulder.origin, joint - shoulder.origin)
    rig.set_bone_global_pose(_upper, shoulder)
    var updated_elbow := rig.get_bone_global_pose(_lower)
    var updated_hand := rig.get_bone_global_pose(_wrist)
    updated_elbow.basis = _aim(updated_elbow.basis, updated_hand.origin - updated_elbow.origin, wrist - joint)
    rig.set_bone_global_pose(_lower, updated_elbow)
    updated_hand = rig.get_bone_global_pose(_wrist)
    updated_hand.basis = hand_basis
    rig.set_bone_global_pose(_wrist, updated_hand)


func _aim(basis: Basis, from: Vector3, toward: Vector3) -> Basis:
    return Basis(Quaternion(from.normalized(), toward.normalized())) * basis
