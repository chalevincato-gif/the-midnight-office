extends SkeletonModifier3D

var focus := Vector3.ZERO
var accent := Vector3.ZERO
var _bones: PackedInt32Array
var _axes: Array[Basis]


func configure(actor: Node3D) -> void:
    var skeleton := get_skeleton()
    var actor_axes := (skeleton.global_basis.inverse() * actor.global_basis).orthonormalized()
    for bone_name: String in ["Chest", "Neck", "Head"]:
        var index := skeleton.find_bone(bone_name)
        _bones.append(index)
        _axes.append(skeleton.get_bone_global_rest(index).basis.orthonormalized().inverse() * actor_axes if index >= 0 else Basis.IDENTITY)


func _process_modification_with_delta(_delta: float) -> void:
    var skeleton := get_skeleton()
    for i in _bones.size():
        var index := _bones[i]
        if index < 0:
            continue
        var motion: Vector3 = focus * [.14, .30, .56][i] + accent * [.58, .16, .26][i]
        var axes := _axes[i]
        var offset := Quaternion(axes.y, motion.y) * Quaternion(axes.x, motion.x) * Quaternion(axes.z, motion.z)
        skeleton.set_bone_pose_rotation(index, skeleton.get_bone_pose_rotation(index) * offset)
