extends CharacterBody3D
## Third-person player: walk, sprint, jump, bike. Velocity is kept in real-time units so the
## player moves at normal speed while the rest of the world is slowed down.
const Model = preload("res://scripts/model.gd")

var main
var model: Node3D
var bike: Node3D
var yaw := 0.0
var v := Vector3.ZERO
var anim_t := 0.0
var riding := false
var has_bike := false
var spd_now := 0.0

func setup(m) -> void:
    main = m
    var cs := CollisionShape3D.new()
    var cap := CapsuleShape3D.new()
    cap.radius = 0.35
    cap.height = 1.8
    cs.shape = cap
    cs.position = Vector3(0, 0.9, 0)
    add_child(cs)
    model = Model.humanoid(Color(0.95, 0.58, 0.18), Color(0.92, 0.76, 0.62), "", 1.0, false, Color(0.25, 0.75, 1.0))
    add_child(model)
    bike = _make_bike()
    add_child(bike)
    bike.visible = false
    floor_snap_length = 0.35
    floor_max_angle = deg_to_rad(50)

func _make_bike() -> Node3D:
    var n := Node3D.new()
    var wheel := Model.cyl(0.38, 0.38, 0.08, 12)
    var dark := Model.mat(Color(0.1, 0.1, 0.1))
    var frame := Model.mat(Color(0.15, 0.55, 0.85), 0.0, 0.4, 0.5)
    Model.add_merged(n, [
        [wheel, dark, Model.tf(Vector3(0, 0.38, -0.6), Vector3(0, 0, PI / 2))],
        [wheel, dark, Model.tf(Vector3(0, 0.38, 0.6), Vector3(0, 0, PI / 2))],
        [Model.box(Vector3(0.07, 0.07, 1.2)), frame, Model.tf(Vector3(0, 0.72, 0))],
        [Model.box(Vector3(0.07, 0.6, 0.07)), frame, Model.tf(Vector3(0, 0.6, -0.55))],
        [Model.box(Vector3(0.65, 0.05, 0.05)), frame, Model.tf(Vector3(0, 0.95, -0.55))],
        [Model.box(Vector3(0.2, 0.07, 0.32)), dark, Model.tf(Vector3(0, 0.9, 0.3))],
    ])
    return n

func set_bike(on: bool) -> void:
    riding = on and has_bike
    bike.visible = riding

func reset_to(p: Vector3, y: float) -> void:
    global_position = p
    yaw = y
    v = Vector3.ZERO
    velocity = Vector3.ZERO

func _physics_process(delta: float) -> void:
    if main == null:
        return
    if main.phase != "play" or main.rewinding or main.sitting:
        _animate(delta)
        return
    var k: float = 1.0 / maxf(Engine.time_scale, 0.05)
    var rd := delta * k
    var inp: Vector2 = main.get_move_input()
    var fwd := Vector3(-sin(main.cam_yaw), 0, -cos(main.cam_yaw))
    var right := Vector3(cos(main.cam_yaw), 0, -sin(main.cam_yaw))
    var dir := fwd * inp.y + right * inp.x
    var speed := 5.2
    if riding:
        speed = 14.0
    elif main.sprinting():
        speed = 8.5 + 1.5 * main.lvl("sprint")
    var target := dir * speed
    var accel := 10.0 if is_on_floor() else 3.5
    v.x = lerpf(v.x, target.x, minf(1.0, accel * rd))
    v.z = lerpf(v.z, target.z, minf(1.0, accel * rd))
    if is_on_floor():
        if v.y < 0.0:
            v.y = -0.5
        if main.just("jump"):
            v.y = (6.5 if riding else 8.0) + 1.6 * main.lvl("jump")
            main.sfx.play("jump")
    else:
        v.y -= 22.0 * rd
    velocity = v * k
    move_and_slide()
    v = velocity / k
    if dir.length() > 0.1:
        yaw = lerp_angle(yaw, atan2(-dir.x, -dir.z), minf(1.0, 12.0 * rd))
    spd_now = Vector2(v.x, v.z).length()
    if global_position.y < -8.0:
        reset_to(main.info.spawn, 0.0)
    _animate(rd)

func _animate(rd: float) -> void:
    anim_t += rd
    model.rotation.y = yaw
    bike.rotation.y = yaw
    model.position.y = 0.0
    if main != null and main.sitting:
        Model.pose(model, "rest", anim_t, 0.0, 0.0)
    elif riding:
        model.position.y = 0.38
        Model.pose(model, "rest", anim_t, 0.0, 0.0)
        var rig: Node3D = model.get_node("Rig")
        rig.get_node("LegL").rotation.x = 1.2 + sin(anim_t * spd_now * 1.2) * 0.4
        rig.get_node("LegR").rotation.x = 1.2 - sin(anim_t * spd_now * 1.2) * 0.4
        rig.get_node("ArmL").rotation.x = 1.0
        rig.get_node("ArmR").rotation.x = 1.0
    elif not is_on_floor():
        Model.pose(model, "run", anim_t, 0.0, 3.0)
    elif spd_now > 0.4:
        Model.pose(model, "run", anim_t, 0.0, spd_now)
    else:
        Model.pose(model, "idle", anim_t, 0.0, 0.0)
