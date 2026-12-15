extends Node3D
## A townsperson who walks between spots on an hourly schedule, or follows the player's trail.
const Model = preload("res://scripts/model.gd")
const Data = preload("res://scripts/data.gd")

var main
var def: Dictionary
var id := ""
var model: Node3D
var tag: Label3D
var path: Array = []
var cur := ""
var anim_t := 0.0
var speed := 3.6
var following := false
var face_yaw := 0.0

func setup(m, d: Dictionary) -> void:
    main = m
    def = d
    id = d.id
    var sc: float = d.get("scale", 1.0)
    model = Model.humanoid(d.color, d.skin, "", sc, false, Color(0.08, 0.08, 0.1))
    add_child(model)
    tag = Label3D.new()
    tag.text = d.name
    tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    tag.font_size = 44
    tag.outline_size = 10
    tag.modulate = Color(1, 0.97, 0.85)
    tag.position = Vector3(0, 2.3 * sc + 0.15, 0)
    tag.visibility_range_end = 32.0
    add_child(tag)

func spot_for(h: float) -> String:
    for s in def.sched:
        if h >= float(s[0]) and h < float(s[1]):
            return s[2]
    return def.sched[0][2]

func refresh(snap: bool) -> void:
    if following:
        return
    var sp := spot_for(main.clock)
    if sp == cur and not snap:
        return
    if snap or cur == "":
        position = Data.SPOTS[sp].p
        path = []
        face_yaw = _default_yaw(sp)
    else:
        path = main.route(position, cur, sp)
    cur = sp

func resume() -> void:
    following = false
    var sp := spot_for(main.clock)
    path = main.route(position, "", sp)
    cur = sp

func _default_yaw(sp: String) -> float:
    var p: Vector3 = Data.SPOTS[sp].p
    var d := Vector3(0, 0, 0) - p
    if sp == "pier":
        return PI
    return atan2(-d.x, -d.z)

func _process(delta: float) -> void:
    anim_t += delta
    var spd := 0.0
    if following:
        var pp: Vector3 = main.player.global_position
        var dist := position.distance_to(pp)
        if dist > 45.0:
            position = pp + Vector3(1.5, 0, 1.5)
            main.trail.clear()
        elif dist > 2.4:
            var tgt := pp
            while main.trail.size() > 0 and position.distance_to(main.trail[0]) < 0.6:
                main.trail.pop_front()
            if main.trail.size() > 0:
                tgt = main.trail[0]
            var d := tgt - position
            var fl := Vector3(d.x, 0, d.z)
            var sp := clampf(dist * 1.6, 3.0, 13.0) / maxf(Engine.time_scale, 0.05) * Engine.time_scale
            if fl.length() > 0.01:
                position += fl.normalized() * minf(sp * delta / maxf(Engine.time_scale, 0.05), fl.length())
                face_yaw = atan2(-fl.x, -fl.z)
                spd = sp
            position.y = move_toward(position.y, tgt.y, 4.0 * delta)
    elif not path.is_empty():
        var t: Vector3 = path[0]
        var d := t - position
        var fl := Vector3(d.x, 0, d.z)
        if fl.length() < 0.15:
            position = t
            path.pop_front()
            if path.is_empty():
                face_yaw = _default_yaw(cur)
        else:
            var dir := fl.normalized()
            position += dir * minf(speed * delta, fl.length())
            position.y = move_toward(position.y, t.y, 2.0 * delta)
            face_yaw = atan2(-dir.x, -dir.z)
            spd = speed
    elif main.player != null and main.phase == "play":
        var pp: Vector3 = main.player.global_position
        var d := pp - position
        if d.length() < 4.5:
            face_yaw = atan2(-d.x, -d.z)
    model.rotation.y = lerp_angle(model.rotation.y, face_yaw, minf(1.0, 8.0 * delta))
    Model.pose(model, "run" if spd > 0.1 else "idle", anim_t, 0.0, spd * 0.6)
