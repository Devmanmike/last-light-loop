extends Node3D
## Last Light Loop: game flow, the clock, time powers, the loop, errands, clues, endings and saving.
const World = preload("res://scripts/world.gd")
const Model = preload("res://scripts/model.gd")
const Data = preload("res://scripts/data.gd")
const PlayerScript = preload("res://scripts/player.gd")
const NpcScript = preload("res://scripts/npc.gd")
const HudScript = preload("res://scripts/hud.gd")
const SfxScript = preload("res://scripts/sfx.gd")
const SAVE_PATH := "user://save.json"
const DAY_END := 18.0

var info: Dictionary
var player
var hud
var sfx
var npcs := {}
var cam_rig: Node3D
var spring: SpringArm3D
var camera: Camera3D
var menu_cam: Camera3D
var cam_yaw := -PI / 2
var cam_pitch := -0.22
var sun: DirectionalLight3D
var env: Environment
var sky_mat: ProceduralSkyMaterial
var params := {}
var debug := false
var touch_mode := false
var touch_move := Vector2.ZERO
var touch_look := Vector2.ZERO
var touch_sprint := false
var touch_just := {}

# persistent
var save := {}
# flow
var phase := "menu"
var paused := false
var clock := 7.0
var last_hour := 7
var hour_len := 60.0
# powers
var meter := 100.0
var meter_cd := 0.0
var slowmo := false
var rewinding := false
var rewind_buf: Array = []
# per-loop state
var carrying: Array = []
var keycard := false
var drawer_open := false
var mailbox_done := false
var ledger_done := false
var overheard := false
var siren_done := false
var badge_trust := false
var sitting := false
var sit_grace := 0.0
var launch_confirm := 0.0
var errands := {}
var dis := {}
var door_open := {}
var ivy_follow := false
var trail: Array = []
var talked_any := false
var loop_earned := 0
var shards_got := {}
var tut_t := 0.0
var tut_step := 0
# world refs
var doors := {}
var items := {}
var dis_nodes := {}
var shard_nodes: Array = []
var interacts: Array = []
var focus_id := ""
var astar := AStar3D.new()
var gpts: Array = []
# fx
var fx_ball: MeshInstance3D
var fx_core: MeshInstance3D
var fx_stem: MeshInstance3D
var fx_ring: MeshInstance3D
var nuke_t := 0.0
var nuke_kind := ""
var shake := 0.0
var menu_t := 0.0
var captured_once := false
var web_t := 0.0
var anim_t := 0.0
var flow_t := 0.0

func _ready() -> void:
    params = _read_params()
    debug = params.has("debug")
    hour_len = float(params.get("hour", "8" if debug else "60"))
    touch_mode = _detect_touch()
    _setup_input()
    World.opts = params
    _setup_env()
    info = World.build(self)
    doors = info.doors
    sfx = SfxScript.new()
    add_child(sfx)
    sfx.setup(self)
    player = PlayerScript.new()
    add_child(player)
    player.setup(self)
    _setup_camera()
    for d in Data.NPCS:
        var n = NpcScript.new()
        add_child(n)
        n.setup(self, d)
        npcs[d.id] = n
    _build_graph()
    _build_items()
    _build_fx()
    hud = HudScript.new()
    add_child(hud)
    hud.setup(self)
    _load()
    _reset_loop()
    _go_menu()
    if params.has("selftest"):
        var tester = load("res://scripts/selftest.gd").new()
        add_child(tester)
        tester.run(self)
    if params.has("autostart"):
        start_game(str(params.autostart) == "new")

# ---------------------------------------------------------------- setup
func _read_params() -> Dictionary:
    var out := {}
    var q := ""
    if OS.has_feature("web"):
        q = str(JavaScriptBridge.eval("location.search", true))
    else:
        q = "&".join(OS.get_cmdline_user_args()).replace("--", "")
    q = q.trim_prefix("?")
    for part in q.split("&", false):
        var kv := part.split("=")
        out[kv[0].uri_decode()] = kv[1].uri_decode() if kv.size() > 1 else "1"
    return out

func _detect_touch() -> bool:
    if params.has("touch"):
        return str(params.touch) == "1"
    if OS.has_feature("web"):
        var r = JavaScriptBridge.eval("((('ontouchstart' in window) || navigator.maxTouchPoints > 0) && window.matchMedia('(pointer: coarse)').matches) ? 1 : 0", true)
        return int(r) == 1
    return OS.has_feature("mobile")

func _act(a: String) -> void:
    if not InputMap.has_action(a):
        InputMap.add_action(a, 0.3)

func _key(a: String, k: Key) -> void:
    _act(a)
    var e := InputEventKey.new()
    e.physical_keycode = k
    InputMap.action_add_event(a, e)

func _jb(a: String, b: JoyButton) -> void:
    _act(a)
    var e := InputEventJoypadButton.new()
    e.button_index = b
    InputMap.action_add_event(a, e)

func _ja(a: String, ax: JoyAxis, v: float) -> void:
    _act(a)
    var e := InputEventJoypadMotion.new()
    e.axis = ax
    e.axis_value = v
    InputMap.action_add_event(a, e)

func _setup_input() -> void:
    _key("move_forward", KEY_W); _key("move_forward", KEY_UP); _ja("move_forward", JOY_AXIS_LEFT_Y, -1.0)
    _key("move_back", KEY_S); _key("move_back", KEY_DOWN); _ja("move_back", JOY_AXIS_LEFT_Y, 1.0)
    _key("move_left", KEY_A); _key("move_left", KEY_LEFT); _ja("move_left", JOY_AXIS_LEFT_X, -1.0)
    _key("move_right", KEY_D); _key("move_right", KEY_RIGHT); _ja("move_right", JOY_AXIS_LEFT_X, 1.0)
    _ja("look_left", JOY_AXIS_RIGHT_X, -1.0); _ja("look_right", JOY_AXIS_RIGHT_X, 1.0)
    _ja("look_up", JOY_AXIS_RIGHT_Y, -1.0); _ja("look_down", JOY_AXIS_RIGHT_Y, 1.0)
    _key("jump", KEY_SPACE); _jb("jump", JOY_BUTTON_A)
    _key("sprint", KEY_SHIFT); _jb("sprint", JOY_BUTTON_B); _jb("sprint", JOY_BUTTON_LEFT_STICK)
    _key("interact", KEY_E); _jb("interact", JOY_BUTTON_X)
    _key("rewind", KEY_R); _jb("rewind", JOY_BUTTON_LEFT_SHOULDER)
    _key("slowmo", KEY_Q); _jb("slowmo", JOY_BUTTON_RIGHT_SHOULDER)
    _key("skip", KEY_T); _jb("skip", JOY_BUTTON_Y)
    _key("bike", KEY_F); _jb("bike", JOY_BUTTON_DPAD_DOWN)
    _key("journal", KEY_J); _key("journal", KEY_TAB); _jb("journal", JOY_BUTTON_BACK)
    _key("pause", KEY_ESCAPE); _key("pause", KEY_P); _jb("pause", JOY_BUTTON_START)

func _setup_env() -> void:
    var we := WorldEnvironment.new()
    env = Environment.new()
    env.background_mode = Environment.BG_SKY
    var sky := Sky.new()
    sky_mat = ProceduralSkyMaterial.new()
    sky_mat.sun_angle_max = 6.0
    sky_mat.sun_curve = 0.3
    sky.sky_material = sky_mat
    env.sky = sky
    env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
    env.ambient_light_energy = 0.5
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    env.fog_enabled = not params.has("nofog")
    env.fog_density = 0.0016
    env.fog_sky_affect = 0.3
    we.environment = env
    add_child(we)
    sun = DirectionalLight3D.new()
    sun.shadow_enabled = not params.has("noshadow")
    sun.directional_shadow_max_distance = 55.0
    sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
    add_child(sun)

func _setup_camera() -> void:
    cam_rig = Node3D.new()
    add_child(cam_rig)
    spring = SpringArm3D.new()
    spring.spring_length = 4.8
    spring.margin = 0.25
    var sph := SphereShape3D.new()
    sph.radius = 0.25
    spring.shape = sph
    spring.add_excluded_object(player.get_rid())
    cam_rig.add_child(spring)
    camera = Camera3D.new()
    camera.fov = 70.0
    camera.far = 700.0
    spring.add_child(camera)
    menu_cam = Camera3D.new()
    menu_cam.fov = 55.0
    menu_cam.far = 700.0
    add_child(menu_cam)

func _build_items() -> void:
    var tan := Model.mat(Color(0.75, 0.6, 0.4))
    var white := Model.mat(Color(0.97, 0.95, 0.9))
    var defs := {
        "eggs": [Vector3(-3, 0, 37.6), [[Model.box(Vector3(0.8, 0.35, 0.55)), tan, Model.tf(Vector3(0, 0.18, 0))], [Model.box(Vector3(0.7, 0.08, 0.45)), white, Model.tf(Vector3(0, 0.38, 0))]]],
        "bait": [Vector3(3.8, 0, 37.6), [[Model.box(Vector3(0.45, 0.3, 0.35)), Model.mat(Color(0.25, 0.55, 0.3)), Model.tf(Vector3(0, 0.15, 0))], [Model.box(Vector3(0.3, 0.05, 0.2)), Model.mat(Color(0.9, 0.4, 0.5)), Model.tf(Vector3(0, 0.32, 0))]]],
        "ball": [Vector3(-8, 0, 74.5), [[Model.sph(0.3), Model.mat(Color(0.95, 0.25, 0.2), 0.3), Model.tf(Vector3(0, 0.3, 0))]]],
        "badge": [Vector3(-77, 0, 14.5), [[Model.cyl(0.18, 0.18, 0.05, 6), Model.mat(Color(1, 0.8, 0.2), 1.2, 0.3, 0.9), Model.tf(Vector3(0, 0.05, 0))]]],
        "cat": [Data.CAT_SPOTS[0], [[Model.box(Vector3(0.28, 0.25, 0.55)), Model.mat(Color(0.95, 0.55, 0.15)), Model.tf(Vector3(0, 0.25, 0))], [Model.sph(0.17), Model.mat(Color(0.95, 0.55, 0.15)), Model.tf(Vector3(0, 0.42, -0.32))], [Model.box(Vector3(0.06, 0.06, 0.4)), Model.mat(Color(0.85, 0.45, 0.1)), Model.tf(Vector3(0, 0.45, 0.4), Vector3(0.7, 0, 0))], [Model.box(Vector3(0.24, 0.1, 0.05)), Model.mat(Color(0.2, 0.9, 0.3), 1.5), Model.tf(Vector3(0, 0.46, -0.48))]]],
    }
    for id in defs.keys():
        var n := Node3D.new()
        n.position = defs[id][0]
        add_child(n)
        Model.add_merged(n, defs[id][1])
        items[id] = n
        interacts.append({"id": "item:" + id, "at": n, "r": 1.9})
    # time shards
    var sm := Model.sph(0.32)
    sm.radial_segments = 4
    sm.rings = 2
    var smat := Model.mat(Color(0.35, 0.85, 1.0), 3.0, 0.2)
    for i in Data.SHARDS.size():
        var mi := Model.add_mesh(self, sm, smat, Data.SHARDS[i])
        mi.scale = Vector3(1.0, 1.5, 1.0)
        shard_nodes.append(mi)
    # small disasters
    for id in Data.DISASTERS.keys():
        var n := Node3D.new()
        n.position = Data.DISASTERS[id].pos
        add_child(n)
        var light := OmniLight3D.new()
        light.omni_range = 7.0
        light.position = Vector3(0, 1.6, 0)
        match id:
            "fire":
                Model.add_mesh(n, Model.cyl(0.0, 0.55, 1.6, 7), Model.mat(Color(1.0, 0.45, 0.05), 4.0), Vector3(0, 1.8, 0), Vector3.ZERO, "F1")
                Model.add_mesh(n, Model.cyl(0.0, 0.35, 1.1, 6), Model.mat(Color(1.0, 0.85, 0.2), 4.0), Vector3(0.2, 1.6, 0.1), Vector3.ZERO, "F2")
                light.light_color = Color(1, 0.5, 0.15)
            "leak":
                var gm := Model.glow_mat(Color(0.75, 0.95, 0.3), 0.35)
                Model.add_mesh(n, Model.sph(1.3), gm, Vector3(0, 1.0, 0), Vector3.ZERO, "F1")
                Model.add_mesh(n, Model.sph(0.8), gm, Vector3(0.6, 1.8, 0.3), Vector3.ZERO, "F2")
                light.light_color = Color(0.7, 1.0, 0.3)
                light.light_energy = 0.6
            "spark":
                Model.add_mesh(n, Model.box(Vector3(0.6, 0.08, 0.08)), Model.mat(Color(1, 0.95, 0.4), 6.0), Vector3(0, 2.2, 0.8), Vector3.ZERO, "F1")
                Model.add_mesh(n, Model.box(Vector3(0.08, 0.5, 0.08)), Model.mat(Color(0.6, 0.85, 1.0), 6.0), Vector3(0.3, 2.3, 0.8), Vector3.ZERO, "F2")
                light.light_color = Color(0.7, 0.85, 1.0)
        n.add_child(light)
        n.visible = false
        dis_nodes[id] = n
        interacts.append({"id": "dis:" + id, "at": n, "r": 2.6})
    for id in npcs.keys():
        interacts.append({"id": "npc:" + id, "at": npcs[id], "r": 3.3})
    var fixed := {
        "flowerpot": [Vector3(-42.6, 0, -35.0), 1.7], "drawer": [Vector3(-40, 0, -44.6), 1.9], "hall_door": [Vector3(-40, 0, -35.4), 2.2],
        "mailbox": [Vector3(35.5, 0, -35.2), 1.7], "radio_back": [Vector3(46.6, 0, -42), 1.9], "gate": [Vector3(20, 0, -71.0), 2.8],
        "keypad": [Vector3(15.8, 0, -88.4), 2.2], "abort": [Vector3(7.7, 0, -91.2), 1.3], "launch": [Vector3(7.7, 0, -88.8), 1.3],
        "bunker_pad": [Vector3(80.2, 0, 21.8), 2.2], "lever": [Vector3(89.6, 0, 20), 1.7],
    }
    for id in fixed.keys():
        interacts.append({"id": id, "at": fixed[id][0], "r": fixed[id][1]})

func _build_fx() -> void:
    var hot := StandardMaterial3D.new()
    hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    hot.albedo_color = Color(1.0, 0.62, 0.3)
    var ball := SphereMesh.new()
    ball.radius = 1.0
    ball.height = 2.0
    fx_ball = Model.add_mesh(self, ball, hot, World.SILO)
    var core_m := StandardMaterial3D.new()
    core_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    core_m.albedo_color = Color(1.0, 0.97, 0.85)
    fx_core = Model.add_mesh(self, ball, core_m, World.SILO)
    var stem_m := StandardMaterial3D.new()
    stem_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    stem_m.albedo_color = Color(1.0, 0.6, 0.3)
    fx_stem = Model.add_mesh(self, Model.cyl(0.6, 1.0, 1.0, 12), stem_m, World.SILO)
    var ring := TorusMesh.new()
    ring.inner_radius = 0.94
    ring.outer_radius = 1.0
    ring.rings = 48
    ring.ring_segments = 6
    fx_ring = Model.add_mesh(self, ring, Model.glow_mat(Color(1, 0.95, 0.85), 0.55), World.SILO + Vector3(0, 1, 0))
    for n in [fx_ball, fx_core, fx_stem, fx_ring]:
        n.visible = false

# ---------------------------------------------------------------- road graph for walking people
func _addp(p: Vector3) -> void:
    for q in gpts:
        if q.distance_to(p) < 0.6:
            return
    gpts.append(p)

func _project(p: Vector3) -> Vector3:
    var best := Vector3.ZERO
    var bd := INF
    for r in World.XL:
        var c := Vector3(r[0], 0, clampf(p.z, r[1], r[2]))
        var d := Vector2(c.x - p.x, c.z - p.z).length()
        if d < bd:
            bd = d
            best = c
    for r in World.ZL:
        var c := Vector3(clampf(p.x, r[1], r[2]), 0, r[0])
        var d := Vector2(c.x - p.x, c.z - p.z).length()
        if d < bd:
            bd = d
            best = c
    return best

func spot_door(sp: String) -> Vector3:
    var s: Dictionary = Data.SPOTS[sp]
    if s.has("door"):
        return s.door
    return _project(s.p)

func _build_graph() -> void:
    for r in World.XL:
        _addp(Vector3(r[0], 0, r[1]))
        _addp(Vector3(r[0], 0, r[2]))
    for r in World.ZL:
        _addp(Vector3(r[1], 0, r[0]))
        _addp(Vector3(r[2], 0, r[0]))
    for a in World.XL:
        for b in World.ZL:
            if b[0] >= a[1] - 0.1 and b[0] <= a[2] + 0.1 and a[0] >= b[1] - 0.1 and a[0] <= b[2] + 0.1:
                _addp(Vector3(a[0], 0, b[0]))
    for sp in Data.SPOTS.keys():
        _addp(spot_door(sp))
    for i in gpts.size():
        astar.add_point(i, gpts[i])
    for r in World.XL:
        var on: Array = []
        for i in gpts.size():
            if absf(gpts[i].x - r[0]) < 0.3 and gpts[i].z >= r[1] - 0.3 and gpts[i].z <= r[2] + 0.3:
                on.append(i)
        on.sort_custom(func(a, b): return gpts[a].z < gpts[b].z)
        for k in on.size() - 1:
            astar.connect_points(on[k], on[k + 1])
    for r in World.ZL:
        var on: Array = []
        for i in gpts.size():
            if absf(gpts[i].z - r[0]) < 0.3 and gpts[i].x >= r[1] - 0.3 and gpts[i].x <= r[2] + 0.3:
                on.append(i)
        on.sort_custom(func(a, b): return gpts[a].x < gpts[b].x)
        for k in on.size() - 1:
            astar.connect_points(on[k], on[k + 1])

func route(from_pos: Vector3, from_spot: String, to_spot: String) -> Array:
    var out: Array = []
    var a: Vector3
    if from_spot != "" and Data.SPOTS.has(from_spot):
        var via: Array = Data.SPOTS[from_spot].get("via", [])
        for i in range(via.size() - 1, -1, -1):
            out.append(via[i])
        a = spot_door(from_spot)
    else:
        a = _project(from_pos)
    out.append(a)
    var b := spot_door(to_spot)
    for p in astar.get_point_path(astar.get_closest_point(a), astar.get_closest_point(b)):
        out.append(p)
    out.append(b)
    for v in Data.SPOTS[to_spot].get("via", []):
        out.append(v)
    out.append(Data.SPOTS[to_spot].p)
    return out

# ---------------------------------------------------------------- save
func _default_save() -> Dictionary:
    return {"v": 1, "echoes": 0, "loop": 1, "up": {}, "clues": {}, "endings": {}, "shards": {}, "total": 0}

func _load() -> void:
    save = _default_save()
    if params.has("fresh"):
        return
    if FileAccess.file_exists(SAVE_PATH):
        var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
        if f != null:
            var d = JSON.parse_string(f.get_as_text())
            f.close()
            if d is Dictionary:
                for k in d.keys():
                    save[k] = d[k]
    save.echoes = int(save.echoes)
    save.loop = int(save.loop)
    save.total = int(save.total)

func _save() -> void:
    if params.has("fresh") and params.has("nosave"):
        return
    var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
    if f != null:
        f.store_string(JSON.stringify(save))
        f.close()

func has_save() -> bool:
    return int(save.loop) > 1 or int(save.echoes) > 0 or save.clues.size() > 0

func lvl(id: String) -> int:
    return int(save.up.get(id, 0))

func knows(id: String) -> bool:
    return save.clues.has(id)

func meter_max() -> float:
    return 100.0 + 35.0 * lvl("meter")

func rewind_secs() -> float:
    return [5.0, 8.0, 11.0][lvl("rewind")]

func skip_cost() -> float:
    return [45.0, 32.0, 22.0][lvl("skip")]

func pockets() -> int:
    return 1 + lvl("pockets")

func wake_time() -> float:
    if params.has("wake"):
        return float(params.wake)
    return [7.0, 6.5, 6.0][lvl("early")]

func mult() -> float:
    return 1.0 + 0.25 * lvl("mult")

func upgrade_def(id: String) -> Dictionary:
    for u in Data.UPGRADES:
        if u.id == id:
            return u
    return {}

func buy(id: String) -> bool:
    var u := upgrade_def(id)
    var l := lvl(id)
    if u.is_empty() or l >= u.costs.size():
        return false
    var cost: int = u.costs[l]
    if int(save.echoes) < cost:
        sfx.play("deny")
        return false
    save.echoes = int(save.echoes) - cost
    save.up[id] = l + 1
    _save()
    sfx.play("buy")
    return true

func add_echoes(base: float, reason: String, silent: bool = false) -> int:
    var amt := int(round(base * mult()))
    save.echoes = int(save.echoes) + amt
    save.total = int(save.total) + amt
    loop_earned += amt
    if not silent:
        hud.toast("+%d Echoes  -  %s" % [amt, reason], Color(0.55, 0.9, 1.0))
        sfx.play("chime")
        hud.pulse_echoes()
    _save()
    return amt

func learn(id: String, quiet: bool = false) -> void:
    if knows(id):
        return
    save.clues[id] = true
    _save()
    if not quiet:
        hud.toast("New clue: %s  (J for journal)" % Data.CLUES[id].title, Color(1.0, 0.85, 0.4))
        sfx.play("clue")

# ---------------------------------------------------------------- flow
func _go_menu() -> void:
    phase = "menu"
    paused = false
    get_tree().paused = false
    Engine.time_scale = 1.0
    menu_cam.current = true
    _free_mouse()
    hud.show_menu()

func start_game(new_game: bool) -> void:
    if new_game:
        save = _default_save()
        _save()
    _reset_loop()
    wake()

func wake() -> void:
    phase = "play"
    _log("wake")
    camera.current = true
    hud.show_play()
    _capture()
    var sub := "Something feels off today." if int(save.loop) == 1 else "%s. You wake up. Again. You remember everything." % hud.fmt_clock(clock)
    hud.title_card("LOOP %d" % int(save.loop), sub)
    if int(save.loop) == 2:
        hud.toast("Your Echoes, upgrades and clues came with you. Check the journal (J).", Color(1.0, 0.85, 0.4))

func _reset_loop() -> void:
    Engine.time_scale = 1.0
    slowmo = false
    clock = wake_time()
    last_hour = int(floor(clock))
    meter = meter_max()
    meter_cd = 0.0
    rewinding = false
    rewind_buf.clear()
    carrying.clear()
    keycard = false
    drawer_open = false
    mailbox_done = false
    ledger_done = false
    overheard = false
    siren_done = false
    badge_trust = false
    sitting = false
    launch_confirm = 0.0
    loop_earned = 0
    tut_t = 0.0
    tut_step = 0
    talked_any = int(save.loop) > 1
    for e in Data.ERRANDS.keys():
        errands[e] = ""
    for d in Data.DISASTERS.keys():
        dis[d] = "idle"
        dis_nodes[d].visible = false
    for d in doors.keys():
        _set_door(d, false)
    if clock >= 7.0 and clock < 13.0:
        _set_door("townhall", true)
    for id in items.keys():
        items[id].visible = true
    items.cat.position = Data.CAT_SPOTS[randi() % Data.CAT_SPOTS.size()]
    shards_got.clear()
    for s in shard_nodes:
        s.visible = true
    ivy_follow = false
    trail.clear()
    for n in npcs.values():
        n.following = false
        n.cur = ""
        n.refresh(true)
    player.has_bike = lvl("bike") > 0
    player.set_bike(false)
    player.reset_to(info.spawn, -PI / 2)
    cam_yaw = -PI / 2
    if debug and params.has("at"):
        var xz: PackedStringArray = str(params.at).split(",")
        cam_yaw = float(params.get("yaw", "0"))
        player.reset_to(Vector3(float(xz[0]), 0.2, float(xz[1])), cam_yaw)
    cam_pitch = -0.22
    for n in [fx_ball, fx_core, fx_stem, fx_ring]:
        n.visible = false
    shake = 0.0
    if hud != null:
        hud.flash_alpha = 0.0

func _set_door(id: String, open: bool) -> void:
    door_open[id] = open
    doors[id].node.visible = not open
    doors[id].shape.set_deferred("disabled", open)

func open_pause() -> void:
    if phase != "play" or paused:
        return
    paused = true
    get_tree().paused = true
    _free_mouse()
    hud.show_pause()

func open_journal() -> void:
    if phase == "play" and not paused:
        paused = true
        get_tree().paused = true
        _free_mouse()
    hud.show_journal()

func resume() -> void:
    paused = false
    get_tree().paused = false
    hud.show_play()
    _capture()

func quit_to_menu() -> void:
    _save()
    _reset_loop()
    _go_menu()

func go_shop() -> void:
    phase = "shop"
    _reset_loop()
    menu_cam.current = true
    hud.flash_alpha = 0.0
    hud.show_shop()
    _log("shop")

func _capture() -> void:
    if not touch_mode:
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _free_mouse() -> void:
    captured_once = false
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

# ---------------------------------------------------------------- input helpers
func just(a: String) -> bool:
    if touch_just.get(a, false):
        touch_just.erase(a)
        return true
    return phase == "play" and not paused and Input.is_action_just_pressed(a)

func sprinting() -> bool:
    return Input.is_action_pressed("sprint") or touch_sprint

func get_move_input() -> Vector2:
    var v := Vector2(Input.get_axis("move_left", "move_right"), Input.get_axis("move_back", "move_forward"))
    v += touch_move
    return v.limit_length(1.0)

func touch_action(a: String) -> void:
    touch_just[a] = true

func _input(event: InputEvent) -> void:
    if phase == "play" and not paused and not touch_mode:
        if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
            cam_yaw -= event.relative.x * 0.0028
            cam_pitch = clampf(cam_pitch - event.relative.y * 0.0028, -1.15, 0.45)
        elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
            _capture()
    if debug and event is InputEventKey and event.pressed and not event.echo:
        match event.physical_keycode:
            KEY_8, KEY_F8:
                if phase == "play" and not paused:
                    clock = DAY_END - 0.002
            KEY_9, KEY_F9:
                save.echoes = int(save.echoes) + 500
                _save()
                hud.toast("[debug] +500 Echoes")
                if phase == "shop":
                    hud.show_shop()
            KEY_7, KEY_F7:
                if phase == "play" and not paused:
                    award_ending("stop")
            KEY_6, KEY_F6:
                for c in Data.CLUES.keys():
                    learn(c, true)
                hud.toast("[debug] all clues")
            KEY_5:
                if phase == "play":
                    clock = floor(clock) + 1.0

# ---------------------------------------------------------------- main loop
func _process(delta: float) -> void:
    var rd := delta / maxf(Engine.time_scale, 0.05)
    anim_t += rd
    match phase:
        "play":
            _play_process(delta, rd)
        "nuke":
            _nuke_process(rd)
        _:
            if params.has("autoflow") and phase != "menu":
                flow_t += rd
                if flow_t > 1.5:
                    flow_t = 0.0
                    if phase == "summary" or phase == "ending":
                        go_shop()
                    elif phase == "shop":
                        for u in Data.UPGRADES:
                            if buy(u.id):
                                _log("bought " + u.id)
                                break
                        wake()
            menu_t += rd
            var a := menu_t * 0.06
            menu_cam.position = Vector3(cos(a) * 80.0, 34.0, sin(a) * 80.0 - 5.0)
            menu_cam.look_at(Vector3(0, 2, -8))
    _animate_world(rd)
    _update_sky()
    _web_state(rd)

func _play_process(delta: float, rd: float) -> void:
    var rate := 1.0 / hour_len
    if sitting:
        rate *= 30.0
    if not rewinding:
        clock += delta * rate
    var h := int(floor(clock))
    if h != last_hour:
        last_hour = h
        _on_hour(h)
    _events()
    _powers(rd)
    _tutorial(rd)
    if ivy_follow:
        var pp: Vector3 = player.global_position
        if trail.is_empty() or trail.back().distance_to(pp) > 0.8:
            trail.append(pp)
            if trail.size() > 600:
                trail.pop_front()
    _check_shards()
    _overhear()
    _update_focus()
    sit_grace = maxf(0.0, sit_grace - rd)
    launch_confirm = maxf(0.0, launch_confirm - rd)
    if just("interact"):
        if sitting and sit_grace <= 0.0:
            sitting = false
            hud.toast("You stand up. Walt nods.")
        elif focus_id != "":
            _do_interact(focus_id)
    if just("bike"):
        if player.has_bike:
            player.set_bike(not player.riding)
            sfx.play("blip")
        else:
            hud.toast("No bike yet. Buy the Old Bicycle upgrade between loops.")
    _update_camera(rd)
    if not debug and not touch_mode and OS.has_feature("web"):
        if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
            captured_once = true
        elif captured_once:
            captured_once = false
            open_pause()
            return
    if just("journal"):
        open_journal()
        return
    if just("pause"):
        open_pause()
        return
    if clock >= DAY_END:
        _start_nuke("fishing" if sitting else "day")
    hud.update_play()

func _physics_process(_delta: float) -> void:
    if phase != "play":
        return
    if rewinding:
        for i in 4:
            if rewind_buf.is_empty():
                break
            var e: Array = rewind_buf.pop_back()
            player.global_position = e[0]
            player.yaw = e[1]
            clock = e[2]
        player.v = Vector3.ZERO
        if rewind_buf.is_empty():
            rewinding = false
    else:
        rewind_buf.append([player.global_position, player.yaw, clock])
        var cap := int(rewind_secs() * 60.0)
        while rewind_buf.size() > cap:
            rewind_buf.pop_front()

func _update_camera(rd: float) -> void:
    var lx := Input.get_axis("look_left", "look_right")
    var ly := Input.get_axis("look_up", "look_down")
    cam_yaw -= lx * 2.6 * rd + touch_look.x * 0.006
    cam_pitch = clampf(cam_pitch - ly * 1.8 * rd - touch_look.y * 0.005, -1.15, 0.45)
    touch_look = Vector2.ZERO
    var target: Vector3 = player.global_position + Vector3(0, 1.6, 0)
    cam_rig.global_position = cam_rig.global_position.lerp(target, minf(1.0, 14.0 * rd)) if cam_rig.global_position.distance_to(target) < 6.0 else target
    cam_rig.rotation = Vector3(cam_pitch, cam_yaw, 0)
    if shake > 0.0:
        camera.h_offset = randf_range(-1, 1) * shake * 0.5
        camera.v_offset = randf_range(-1, 1) * shake * 0.5
    else:
        camera.h_offset = 0.0
        camera.v_offset = 0.0

func _on_hour(h: int) -> void:
    for n in npcs.values():
        n.refresh(false)
    if h >= 7 and h < 13:
        if not door_open.get("townhall", false):
            _set_door("townhall", true)
    elif h >= 13 and door_open.get("townhall", false) and lvl("lockpick") == 0 and player.global_position.z > -35.0:
        _set_door("townhall", false)
    if h == 17 and not siren_done:
        siren_done = true
        sfx.play("siren")
        hud.toast("Air-raid sirens wail across town. Whatever it is, it hits at 6:00 PM.", Color(1.0, 0.45, 0.35))

func _events() -> void:
    for id in Data.DISASTERS.keys():
        var dd: Dictionary = Data.DISASTERS[id]
        if dis[id] == "idle" and clock >= dd.hour and clock < dd.hour + 1.0:
            dis[id] = "active"
            dis_nodes[id].visible = true
            hud.toast(dd.warn, Color(1.0, 0.5, 0.3))
            sfx.play("deny")
            learn(id, true)
        elif dis[id] == "active" and clock >= dd.hour + 1.0:
            dis[id] = "missed"
            dis_nodes[id].visible = false
            hud.toast("Too late. Nobody stopped it this time.", Color(0.8, 0.6, 0.6))

func _powers(rd: float) -> void:
    if slowmo:
        meter -= 14.0 * (1.0 - 0.3 * lvl("slowmo")) * rd
        meter_cd = 1.0
        if meter <= 0.0:
            meter = 0.0
            set_slowmo(false)
    elif rewinding:
        meter_cd = 1.0
    else:
        meter_cd -= rd
        if meter_cd <= 0.0:
            meter = minf(meter_max(), meter + 6.0 * (1.0 + 0.5 * lvl("regen")) * rd)
    if just("slowmo"):
        set_slowmo(not slowmo)
    if just("rewind"):
        try_rewind()
    if just("skip"):
        try_skip()

func set_slowmo(on: bool) -> void:
    if on and meter < 6.0:
        hud.toast("Not enough time meter.", Color(1, 0.6, 0.6))
        sfx.play("deny")
        return
    if on != slowmo:
        sfx.play("slow" if on else "skip")
    slowmo = on
    Engine.time_scale = 0.3 if on else 1.0

func try_rewind() -> void:
    if rewinding:
        return
    if meter < 30.0:
        hud.toast("Rewind needs 30 meter.", Color(1, 0.6, 0.6))
        sfx.play("deny")
        return
    if rewind_buf.size() < 30:
        return
    meter -= 30.0
    rewinding = true
    sfx.play("rewind")

func try_skip() -> void:
    var cost := skip_cost()
    if meter < cost:
        hud.toast("Skipping an hour needs %d meter." % int(cost), Color(1, 0.6, 0.6))
        sfx.play("deny")
        return
    meter -= cost
    meter_cd = 1.0
    clock = minf(floor(clock) + 1.0, DAY_END)
    for n in npcs.values():
        n.refresh(true)
    sfx.play("skip")
    hud.skip_flash()
    hud.toast("Skipped ahead to %s." % hud.fmt_clock(clock))

func _tutorial(rd: float) -> void:
    tut_t += rd
    if int(save.loop) != 1:
        return
    var steps := [
        [0.8, "Move with WASD, look with the mouse. Shift sprints, Space jumps." if not touch_mode else "Left side of the screen moves, right side looks around."],
        [8.0, "Townsfolk have errands. Walk up to anyone and press E to talk."],
        [24.0, "Echoes (top right) are kept when the day resets. Spend them on upgrades."],
        [42.0, "Time powers use the blue meter: R rewinds 5 seconds, Q toggles slow-mo, T skips to the next hour."],
        [70.0, "Glowing blue shards are worth Echoes. Some are on rooftops, so look for crates to climb."],
        [100.0, "Press J any time for your journal: clues, endings and upgrades."],
    ]
    if tut_step < steps.size() and tut_t >= steps[tut_step][0]:
        hud.toast(steps[tut_step][1], Color(0.85, 0.95, 1.0), 7.0)
        tut_step += 1

func _check_shards() -> void:
    var pp: Vector3 = player.global_position + Vector3(0, 1.0, 0)
    for i in shard_nodes.size():
        if shards_got.has(i):
            continue
        if pp.distance_to(shard_nodes[i].position) < 1.5:
            shards_got[i] = true
            shard_nodes[i].visible = false
            sfx.play("shard")
            var first: bool = not save.shards.has(str(i))
            save.shards[str(i)] = true
            add_echoes(25.0 if first else 10.0, "Echo Shard %d/%d%s" % [shards_got.size(), shard_nodes.size(), " (new!)" if first else ""])

func _overhear() -> void:
    if overheard:
        return
    var d = npcs.dell
    if clock >= 14.0 and clock < 16.0 and d.cur == "radio" and d.path.is_empty() and d.position.distance_to(player.global_position) < 7.5:
        overheard = true
        hud.say("Mayor Dell (on the phone)", "...Yes, General. The override is two-seven-one-eight. Six sharp. The town won't feel a thing. ...Hello? Who's there?")
        learn("silo_code")
        learn("ev_call", true)
        add_echoes(20, "eavesdropping")

func _animate_world(rd: float) -> void:
    for i in shard_nodes.size():
        var s: MeshInstance3D = shard_nodes[i]
        if s.visible:
            s.rotation.y = anim_t * 1.6 + i
            s.position.y = Data.SHARDS[i].y + sin(anim_t * 2.0 + i) * 0.15
    for id in dis_nodes.keys():
        var n: Node3D = dis_nodes[id]
        if n.visible:
            var f1: Node3D = n.get_node("F1")
            var f2: Node3D = n.get_node("F2")
            f1.scale = Vector3.ONE * (1.0 + 0.2 * sin(anim_t * 17.0))
            f2.scale = Vector3.ONE * (1.0 + 0.25 * sin(anim_t * 23.0 + 1.0))
            if id == "spark":
                f1.visible = sin(anim_t * 31.0) > 0.0
                f2.visible = sin(anim_t * 27.0 + 2.0) > 0.3
    if items.cat.visible:
        items.cat.rotation.y = sin(anim_t * 0.5) * 0.6
    if info.has("clock_labels"):
        for l in info.clock_labels:
            l.text = hud.fmt_clock(clock, false) if hud != null else ""

func _update_sky() -> void:
    var t := clampf((clock - 6.0) / 12.0, 0.0, 1.0)
    var day := sin(t * PI)
    var w := 1.0 - day
    var r := smoothstep(16.5, 18.0, clock)
    var elev := maxf(4.0, day * 62.0)
    sun.rotation = Vector3(-deg_to_rad(elev), lerpf(PI / 2, -PI / 2, t), 0)
    sun.light_color = Color(1, 0.96, 0.9).lerp(Color(1, 0.62, 0.38), w * 0.8).lerp(Color(1, 0.38, 0.25), r * 0.6)
    sun.light_energy = 0.45 + 0.5 * day
    var top := Color(0.28, 0.5, 0.86).lerp(Color(0.36, 0.32, 0.58), w * 0.6).lerp(Color(0.42, 0.14, 0.22), r * 0.75)
    var hor := Color(0.72, 0.82, 0.93).lerp(Color(1.0, 0.72, 0.48), w * 0.8).lerp(Color(1.0, 0.42, 0.26), r * 0.75)
    sky_mat.sky_top_color = top
    sky_mat.sky_horizon_color = hor
    sky_mat.ground_horizon_color = hor
    sky_mat.ground_bottom_color = Color(0.2, 0.22, 0.2)
    env.fog_light_color = hor.lerp(Color(0.6, 0.65, 0.7), 0.4)
    env.ambient_light_energy = 0.35 + 0.3 * day

# ---------------------------------------------------------------- interaction
func _update_focus() -> void:
    var pp: Vector3 = player.global_position
    var best := ""
    var best_text := ""
    var bd := INF
    if not sitting and not rewinding:
        for it in interacts:
            var at = it.at
            var p: Vector3
            if at is Node3D:
                if not at.visible:
                    continue
                p = at.global_position
            else:
                p = at
            if absf(p.y - pp.y) > 2.2:
                continue
            var d := Vector2(p.x - pp.x, p.z - pp.z).length()
            if d < it.r and d < bd:
                var t := _ia_text(it.id)
                if t != "":
                    bd = d
                    best = it.id
                    best_text = t
    focus_id = best
    if sitting:
        best_text = "Sitting with Walt...  [E] stand up"
    hud.set_prompt(best_text)

func _ia_text(id: String) -> String:
    if id.begins_with("npc:"):
        var n = npcs[id.substr(4)]
        return "Tell Ivy to wait here" if n.following else "Talk to " + n.def.name
    if id.begins_with("item:"):
        var it := id.substr(5)
        return "" if errands[it] == "done" else "Pick up " + Data.ERRANDS[it].item
    if id.begins_with("dis:"):
        var d := id.substr(4)
        return Data.DISASTERS[d].label if dis[d] == "active" else ""
    match id:
        "flowerpot":
            return "Look under the flowerpot"
        "drawer":
            return "" if drawer_open else "Open Dell's desk drawer"
        "hall_door":
            if door_open.townhall:
                return ""
            return "Pick the lock" if lvl("lockpick") > 0 else "Town Hall (locked, open 7 AM - 1 PM)"
        "mailbox":
            return "" if mailbox_done else "Check the mailbox"
        "radio_back":
            return "" if ledger_done else "Back room door"
        "gate":
            if door_open.gate:
                return ""
            return "Swipe the keycard" if keycard else "Silo gate (locked)"
        "keypad":
            return "" if door_open.control else "Door keypad"
        "abort":
            return "ABORT the launch"
        "launch":
            return "Really? Press E again to turn the key" if launch_confirm > 0.0 else "Turn the launch key"
        "bunker_pad":
            return "" if door_open.bunker else "Shelter keypad"
        "lever":
            return "Seal the hatch"
    return ""

func _deny(text: String) -> void:
    hud.toast(text, Color(1.0, 0.7, 0.6))
    sfx.play("deny")

func _do_interact(id: String) -> void:
    if id.begins_with("npc:"):
        talk(id.substr(4))
        return
    if id.begins_with("item:"):
        pick(id.substr(5))
        return
    if id.begins_with("dis:"):
        var d := id.substr(4)
        dis[d] = "fixed"
        dis_nodes[d].visible = false
        sfx.play("fix")
        add_echoes(30, "disaster stopped")
        return
    match id:
        "flowerpot":
            if knows("drawer_key"):
                hud.toast("The little brass key is still here, same as every day.")
            else:
                hud.say("", "Under the pot: a small brass key. It looks like it fits a desk drawer.")
                learn("drawer_key")
            sfx.play("blip")
        "drawer":
            if knows("drawer_key") or lvl("lockpick") > 0:
                drawer_open = true
                keycard = true
                sfx.play("clue")
                hud.say("Dell's desk", "Inside: the LAUNCH KEYCARD, and a letter. 'Dell - the test proceeds at six. The town won't feel a thing. - V.'")
                learn("keycard_loc", true)
                learn("ev_letter")
                add_echoes(15, "found the keycard")
            else:
                _deny("Locked. Dell must keep the key somewhere close by.")
        "hall_door":
            if lvl("lockpick") > 0:
                _set_door("townhall", true)
                sfx.play("door")
                hud.toast("Click. You pick the lock.")
            else:
                _deny("Locked. Town Hall is open from 7 AM to 1 PM.")
        "mailbox":
            mailbox_done = true
            sfx.play("blip")
            hud.say("", "Taped inside the mailbox: a key labeled BACK ROOM.")
            learn("radio_backdoor")
        "radio_back":
            var d = npcs.dell
            if d.cur == "radio" and d.position.distance_to(player.global_position) < 12.0:
                _deny("Dell is right there. Wait until he leaves.")
            elif knows("radio_backdoor") or lvl("lockpick") > 0:
                ledger_done = true
                sfx.play("door")
                hud.say("Radio back room", "A ledger: monthly payments to 'D.' from 'V-Corp', stamped SILO 7. You snap a photo.")
                learn("ev_ledger")
                add_echoes(15, "evidence")
            else:
                _deny("Locked. Maybe someone hid a spare key nearby.")
        "gate":
            if keycard:
                _set_door("gate", true)
                sfx.play("door")
                hud.toast("Beep. The silo gate rolls open.")
            else:
                _deny("Locked. The reader wants a launch keycard.")
        "keypad":
            if knows("silo_code"):
                _set_door("control", true)
                sfx.play("door")
                hud.toast("You punch in 2-7-1-8. The door slides open.")
            else:
                _deny("Four digits. You don't know the code... yet.")
        "abort":
            award_ending("stop")
        "launch":
            if launch_confirm > 0.0:
                _start_nuke("dark")
            else:
                launch_confirm = 3.0
                hud.toast("This would launch it NOW. Press E again to turn the key.", Color(1, 0.5, 0.4))
        "bunker_pad":
            if knows("bunker_code"):
                _set_door("bunker", true)
                sfx.play("door")
                hud.toast("4-0-5-1. The old hatch grinds open.")
            else:
                _deny("A rusty keypad. Someone in town must know the code.")
        "lever":
            var ivy = npcs.ivy
            if ivy_follow and ivy.position.distance_to(Vector3(86, 0, 20)) < 6.0:
                award_ending("bunker")
            elif ivy_follow:
                _deny("Wait for Ivy to get inside first.")
            else:
                _deny("You could hide in here alone... but Dr. Ivy Lane deserves a way out too.")

func pick(it: String) -> void:
    if errands[it] == "done":
        return
    if carrying.size() >= pockets():
        _deny("Your pockets are full. (Deep Pockets lets you carry more.)")
        return
    carrying.append(it)
    items[it].visible = false
    sfx.play("blip")
    var e: Dictionary = Data.ERRANDS[it]
    hud.toast("Got %s. Bring it to %s." % [e.item, npcs[e.npc].def.name])

func _deliver(it: String) -> bool:
    if not carrying.has(it):
        return false
    carrying.erase(it)
    errands[it] = "done"
    add_echoes(Data.ERRANDS[it].reward, "errand done")
    return true

func talk(id: String) -> void:
    talked_any = true
    sfx.play("talk")
    var n = npcs[id]
    var nm: String = n.def.name
    match id:
        "rosa":
            if _deliver("eggs"):
                hud.say(nm, "My eggs! You're a saint. Between you and me? Mayor Dell hides his desk key under the flowerpot by the Town Hall door. I've seen him do it.")
                learn("drawer_key")
            elif errands.eggs == "done":
                hud.say(nm, "Best pancakes in Halden Falls today, thanks to you.")
            else:
                errands.eggs = "active"
                hud.say(nm, "Hank was supposed to drop off eggs this morning and never did. Could you grab a crate from his store, just south of the square?")
        "hank":
            if _deliver("cat"):
                hud.say(nm, "Biscuit! You little rascal. Here, a secret for a secret: my granddad built a shelter east of town, end of the clinic road. Hatch code 4-0-5-1.")
                learn("bunker_code")
            elif errands.cat == "done":
                hud.say(nm, "Biscuit's napping on the counter. Need anything?")
            else:
                errands.cat = "active"
                var extra := " Eggs for Rosa? The crate's out front." if errands.eggs == "active" else ""
                hud.say(nm, "My cat Biscuit got out again. Orange tabby, likes quiet corners. Bring him home?" + extra)
        "dell":
            learn("dell_schedule")
            if knows("ev_letter") and knows("ev_call") and knows("ev_ledger"):
                hud.say(nm, "...Why are you looking at me like that? Run along.")
            elif clock >= 16.0:
                hud.say(nm, "Big inspection at the silo tonight. Nothing to worry about. Go home, enjoy the sunset.")
            else:
                hud.say(nm, "Lovely day! Busy one for me: office until noon, lunch at the diner, a radio address at two, then a little inspection out at the silo.")
        "kay":
            var all_ev := knows("ev_letter") and knows("ev_call") and knows("ev_ledger")
            if _deliver("badge"):
                badge_trust = true
                hud.say(nm, "My badge! Must've dropped it at the gas station this morning. I owe you one. If you ever need the law on your side, come find me.")
            elif all_ev and badge_trust:
                award_ending("expose")
            elif all_ev:
                hud.say(nm, "The Mayor? That's a wild story, stranger. Why should I trust you? (Maybe help her out first.)")
            elif knows("ev_letter") or knows("ev_call") or knows("ev_ledger"):
                hud.say(nm, "You think Dell's dirty? Then bring me everything: the letter, the call, the money trail.")
            elif errands.badge != "done":
                errands.badge = "active"
                hud.say(nm, "Seen a badge lying around? I lost mine somewhere this morning. The gas station out west, maybe.")
            else:
                hud.say(nm, "Quiet day. Too quiet, if you ask me.")
        "ivy":
            if ivy_follow:
                ivy_follow = false
                n.resume()
                hud.say(nm, "Alright, I'll wait. Don't be long.")
            elif knows("bunker_code"):
                ivy_follow = true
                n.following = true
                n.path = []
                trail.clear()
                learn("ivy_bunker", true)
                hud.say(nm, "A shelter? Something about today feels wrong to me too. Lead the way, I'm right behind you.")
            else:
                learn("ivy_bunker")
                hud.say(nm, "I'm Dr. Lane. The readings from the silo have been off all week. If something happened, there's nowhere to hide here. Unless you know of a shelter?")
        "pip":
            if _deliver("ball"):
                hud.say(nm, "MY BALL! OK, secret: I saw the Mayor tape a key inside the radio station mailbox. Don't tell!")
                learn("radio_backdoor")
            elif errands.ball == "done":
                hud.say(nm, "Wanna race? You'd lose.")
            else:
                errands.ball = "active"
                hud.say(nm, "I kicked my ball all the way down to the lake by the pier. Can you get it? Pleeease?")
        "moss":
            learn("keycard_loc")
            if n.cur == "diner_d":
                hud.say(nm, "Lunch break. Don't worry, the gate's locked. Only Dell's launch keycard opens it, and he keeps that in his desk.")
            else:
                hud.say(nm, "Silo's off limits. Only the launch keycard opens this gate, and the Mayor keeps it in his desk at Town Hall.")
        "walt":
            if _deliver("bait"):
                hud.say(nm, "Nightcrawlers! You're alright, kid. Come sit with me at the end of the day sometime.")
                learn("walt_tip")
            elif clock >= 17.0:
                learn("walt_tip", true)
                sitting = true
                sit_grace = 0.5
                player.set_bike(false)
                player.reset_to(Vector3(-0.6, 0.35, 92.0), PI)
                cam_yaw = PI
                cam_pitch = -0.15
                hud.say(nm, "Sit down, kid. Let's watch the water.")
            elif errands.bait == "done":
                hud.say(nm, "Fish are biting. Come back after five and keep an old man company.")
            else:
                errands.bait = "active"
                hud.say(nm, "Funny, I feel like we've done this before. Forgot my bait again. Hank sells it. Grab me a box?")

func objective() -> Dictionary:
    if sitting:
        return {"text": "Watch the water with Walt.", "target": null}
    if int(save.loop) == 1 and not talked_any:
        return {"text": "Talk to someone: walk up and press E. Rosa runs the diner, west of the square.", "target": npcs.rosa.position}
    for it in carrying:
        var e: Dictionary = Data.ERRANDS[it]
        return {"text": "Bring %s to %s." % [e.item, npcs[e.npc].def.name], "target": npcs[e.npc].position}
    for id in dis.keys():
        if dis[id] == "active":
            return {"text": Data.DISASTERS[id].label + "!", "target": dis_nodes[id].position}
    if ivy_follow:
        return {"text": "Lead Ivy to the shelter east of town, then seal the hatch.", "target": Vector3(89, 0, 20)}
    if int(save.loop) == 1:
        if clock >= 16.5:
            return {"text": "Something is wrong up north, past the silo gate.", "target": Vector3(20, 0, -72)}
        return {"text": "Earn Echoes: run errands, grab shards, stop accidents. The day ends at 6:00 PM.", "target": null}
    if not knows("keycard_loc"):
        return {"text": "Find a way into the silo. Ask the guard at the north gate.", "target": npcs.moss.position}
    if not keycard:
        if knows("drawer_key") or lvl("lockpick") > 0:
            if clock < 13.0 or lvl("lockpick") > 0:
                return {"text": "Take the keycard from Dell's desk in Town Hall (open 7 AM - 1 PM).", "target": Vector3(-40, 0, -44)}
            return {"text": "Town Hall closed at 1 PM. Get the keycard next loop. Earn Echoes meanwhile.", "target": null}
        return {"text": "Who knows where Dell keeps his desk key? Rosa at the diner hears all the gossip.", "target": npcs.rosa.position}
    if not knows("silo_code"):
        return {"text": "Learn the control room code. Mayor Dell is at the radio station 2-4 PM.", "target": Vector3(43, 0, -35)}
    if not door_open.gate:
        return {"text": "Swipe the keycard at the silo gate (north road).", "target": Vector3(20, 0, -72)}
    return {"text": "Get into the silo control room and stop the launch.", "target": Vector3(10, 0, -90)}

# ---------------------------------------------------------------- endings + the blast
func award_ending(id: String) -> void:
    if phase != "play" and phase != "nuke":
        return
    phase = "ending"
    if paused:
        paused = false
        get_tree().paused = false
    set_slowmo(false)
    var first: bool = not save.endings.has(id)
    save.endings[id] = true
    var amt := add_echoes(250.0 if first else 40.0, "", true)
    save.loop = int(save.loop) + 1
    _save()
    _free_mouse()
    sfx.play("ending")
    var e: Dictionary = {}
    for x in Data.ENDINGS:
        if x.id == id:
            e = x
    hud.show_ending(e, first, amt)
    _log("ending " + id)

func _log(msg: String) -> void:
    if debug:
        print("[LLL] ", msg, " clock=", snappedf(clock, 0.01), " loop=", save.loop, " echoes=", save.echoes)

func _start_nuke(kind: String) -> void:
    _log("nuke " + kind)
    phase = "nuke"
    nuke_kind = kind
    nuke_t = 0.0
    set_slowmo(false)
    rewinding = false
    sfx.play("boom", 4.0)
    hud.show_play()
    hud.set_prompt("")
    hud.dialog.visible = false
    for c in hud.toast_box.get_children():
        c.queue_free()
    for n in [fx_ball, fx_core, fx_stem, fx_ring]:
        n.visible = true
        n.scale = Vector3.ONE * 0.1

func _nuke_process(rd: float) -> void:
    nuke_t += rd
    var t := nuke_t
    var to: Vector3 = World.SILO - player.global_position
    var want := atan2(-to.x, -to.z)
    cam_yaw = lerp_angle(cam_yaw, want, minf(1.0, 4.0 * rd))
    cam_pitch = lerpf(cam_pitch, 0.12, minf(1.0, 3.0 * rd))
    var k := 1.0 - pow(1.0 - minf(t / 3.0, 1.0), 3.0)
    fx_ball.scale = Vector3(1.6, 0.75, 1.6) * (4.0 + 26.0 * k)
    fx_ball.position = World.SILO + Vector3(0, 6.0 + 52.0 * k, 0)
    fx_core.scale = Vector3(1.0, 0.6, 1.0) * (3.0 + 30.0 * k)
    fx_core.position = World.SILO
    fx_stem.scale = Vector3(6.0 + 6.0 * k, 4.0 + 50.0 * k, 6.0 + 6.0 * k)
    fx_stem.position = World.SILO + Vector3(0, (4.0 + 50.0 * k) / 2.0, 0)
    fx_ring.scale = Vector3(1, 0.02, 1) * (1.0 + 320.0 * minf(t / 2.6, 1.0))
    var fa := 0.0
    if t < 0.06:
        fa = t / 0.06
    elif t < 0.35:
        fa = 1.0
    elif t < 1.1:
        fa = lerpf(1.0, 0.12, (t - 0.35) / 0.75)
    elif t < 2.4:
        fa = 0.12
    else:
        fa = lerpf(0.25, 1.0, minf((t - 2.4) / 0.8, 1.0))
    hud.flash_alpha = fa
    shake = clampf(1.2 - t * 0.35, 0.0, 1.0)
    _update_camera(rd)
    if t >= 3.4:
        _finish_nuke()

func _finish_nuke() -> void:
    shake = 0.0
    for n in [fx_ball, fx_core, fx_stem, fx_ring]:
        n.visible = false
    if nuke_kind == "dark":
        award_ending("dark")
        return
    if nuke_kind == "fishing":
        award_ending("fishing")
        return
    var done := 0
    for e in errands.values():
        if e == "done":
            done += 1
    var first: bool = not knows("nuke")
    learn("nuke", true)
    var earned := loop_earned
    var bonus := add_echoes(40.0 + 10.0 * done, "", true)
    var finished_loop := int(save.loop)
    save.loop = finished_loop + 1
    _save()
    phase = "summary"
    _log("summary")
    _free_mouse()
    hud.show_summary({"loop": finished_loop, "earned": earned, "bonus": bonus, "errands": done, "first": first,
        "clues": save.clues.size(), "clue_total": Data.CLUES.size(), "endings": save.endings.size()})

func _web_state(rd: float) -> void:
    if not OS.has_feature("web"):
        return
    web_t -= rd
    if web_t > 0.0:
        return
    web_t = 0.25
    var st := {"phase": phase, "paused": paused, "clock": snappedf(clock, 0.01), "loop": int(save.loop), "echoes": int(save.echoes),
        "meter": int(meter), "screen": hud.screen_name, "endings": save.endings.keys(), "x": snappedf(player.global_position.x, 0.1),
        "z": snappedf(player.global_position.z, 0.1), "focus": focus_id}
    JavaScriptBridge.eval("window.lllState=" + JSON.stringify(st) + ";", true)
