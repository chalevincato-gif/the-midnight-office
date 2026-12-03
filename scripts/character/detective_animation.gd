extends RefCounted

const AUTHORED_WALK_SPEED := 1.22
const WALK_SPEED := 1.50
const RUN_SPEED := 4.2
const WALK_STEPS := 1.72 * WALK_SPEED / AUTHORED_WALK_SPEED
const CLIPS := ["Idle", "Walk", "Run"]
const LOOK_BONES := ["Spine", "Chest", "Neck", "Head"]


static func build(tree: AnimationTree, player: AnimationPlayer, office_gestures: bool = false) -> void:
    var graph := AnimationNodeBlendTree.new()
    var movement := AnimationNodeBlendSpace1D.new()
    movement.min_space = 0.0
    movement.max_space = RUN_SPEED
    movement.sync_mode = AnimationNodeBlendSpace1D.SYNC_MODE_CYCLIC_MUTABLE
    for index in CLIPS.size():
        var clip: String = CLIPS[index]
        var node := AnimationNodeAnimation.new()
        node.animation = clip
        player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
        if clip == "Walk":
            node.use_custom_timeline = true
            node.timeline_length = player.get_animation(clip).length * AUTHORED_WALK_SPEED / WALK_SPEED
            node.stretch_time_scale = true
            node.loop_mode = Animation.LOOP_LINEAR
        movement.add_blend_point(node, [0.0, WALK_SPEED, RUN_SPEED][index], -1, clip)
    graph.add_node("Locomotion", movement)
    _add_gesture(graph, player, "Inspect", "Inspect", "Locomotion", office_gestures)
    _add_gesture(graph, player, "Pickup", "Pickup", "InspectShot", office_gestures)
    var output := "PickupShot"
    if office_gestures:
        _add_gesture(graph, player, "PutDown", "Pickup", output, true)
        output = "PutDownShot"
    graph.connect_node("output", 0, output)
    tree.anim_player = tree.get_path_to(player)
    tree.tree_root = graph
    tree.active = true


static func _add_gesture(graph: AnimationNodeBlendTree, player: AnimationPlayer, id: String,
        clip: String, underneath: String, filter_body: bool) -> void:
    var node := AnimationNodeAnimation.new()
    node.animation = clip
    if id == "PutDown":
        node.play_mode = AnimationNodeAnimation.PLAY_MODE_BACKWARD
    graph.add_node(id, node)
    var shot := AnimationNodeOneShot.new()
    shot.fadein_time = .16
    shot.fadeout_time = .24
    if filter_body:
        var animation := player.get_animation(clip)
        for i in animation.get_track_count():
            var path := animation.track_get_path(i)
            var bone := String(path.get_concatenated_subnames())
            var upper_body := bone in LOOK_BONES or bone.begins_with("Collar_") or bone.begins_with("UpperArm_") \
                or bone.begins_with("Forearm_") or bone.begins_with("Hand_")
            if (bone in LOOK_BONES if id == "Inspect" else upper_body):
                shot.set_filter_path(path, true)
        shot.filter_enabled = true
    graph.add_node(id + "Shot", shot)
    graph.connect_node(id + "Shot", 0, underneath)
    graph.connect_node(id + "Shot", 1, id)


static func hand_socket(model: Node3D) -> BoneAttachment3D:
    var skeleton := model.find_children("*", "Skeleton3D", true, false).front() as Skeleton3D
    var grip := BoneAttachment3D.new()
    grip.name = "RightHandGrip"
    skeleton.add_child(grip)
    grip.bone_name = "Hand_R"
    return grip
