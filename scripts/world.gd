extends RefCounted
## Builds the town of Halden Falls from primitives. Static geometry is merged into a few chunk meshes
## (one surface per material) to keep the WebGL draw call and node count low.
const Model = preload("res://scripts/model.gd")

const CH := 48.0
## Roads: [x, z0, z1] for north-south roads, [z, x0, x1] for east-west roads.
const XL := [[-60.0, -60.0, 60.0], [-20.0, -60.0, 60.0], [20.0, -100.0, 60.0], [60.0, -60.0, 60.0], [0.0, 60.0, 74.0]]
const ZL := [[-60.0, -60.0, 60.0], [-20.0, -60.0, 60.0], [20.0, -90.0, 80.0], [60.0, -60.0, 60.0]]
const SILO := Vector3(32, 0, -92)

const WALL_SHADER := """
shader_type spatial;
uniform vec4 base_color : source_color = vec4(0.8, 0.8, 0.8, 1.0);
uniform float seed = 0.0;
varying vec3 wpos;
varying vec3 wnorm;
void vertex() {
    wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233)) + seed) * 43758.5453); }
void fragment() {
    ALBEDO = base_color.rgb;
    ROUGHNESS = 0.9;
    if (abs(wnorm.y) < 0.5) {
        vec2 uv = abs(wnorm.x) > 0.5 ? wpos.zy : wpos.xy;
        vec2 g = uv / vec2(2.6, 2.4);
        vec2 cell = floor(g);
        vec2 f = fract(g);
        float win = step(0.25, f.x) * step(f.x, 0.75) * step(0.3, f.y) * step(f.y, 0.8);
        win *= step(1.2, wpos.y);
        float r = h(cell);
        ALBEDO = mix(base_color.rgb * (0.92 + 0.08 * step(0.5, fract(wpos.y * 0.42))), mix(vec3(0.12, 0.16, 0.22), vec3(0.3, 0.38, 0.45), r), win);
        EMISSION = vec3(1.0, 0.75, 0.4) * win * step(0.82, r) * 0.6;
        ROUGHNESS = mix(0.9, 0.15, win);
    }
}
"""

static var batch := {}
static var body: StaticBody3D
static var opts := {}
static var _shader: Shader
static var _wmats := {}

static func bmesh(m: Mesh, material: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> void:
    var key := Vector2i(int(floor(pos.x / CH)), int(floor(pos.z / CH)))
    if not batch.has(key):
        batch[key] = []
    batch[key].append([m, material, Model.tf(pos, rot)])

static func flush(root: Node3D) -> void:
    for key in batch.keys():
        var mi := Model.add_merged(root, batch[key])
        mi.name = "Chunk_%d_%d" % [key.x, key.y]
    batch.clear()

static func wmat(c: Color, seed: float) -> Material:
    if opts.has("plain"):
        return Model.mat(c)
    var k := c.to_html() + str(seed)
    if _wmats.has(k):
        return _wmats[k]
    if _shader == null:
        _shader = Shader.new()
        _shader.code = WALL_SHADER
    var m := ShaderMaterial.new()
    m.shader = _shader
    m.set_shader_parameter("base_color", c)
    m.set_shader_parameter("seed", seed)
    _wmats[k] = m
    return m

static func col(size: Vector3, pos: Vector3, rot_y: float = 0.0) -> CollisionShape3D:
    var cs := CollisionShape3D.new()
    var bs := BoxShape3D.new()
    bs.size = size
    cs.shape = bs
    cs.position = pos
    cs.rotation.y = rot_y
    body.add_child(cs)
    return cs

static func block(size: Vector3, pos: Vector3, material: Material, collide: bool = true) -> void:
    bmesh(Model.box(size), material, pos)
    if collide:
        col(size, pos)

static func building(c: Vector3, size: Vector3, color: Color, roof: Color, seed: float) -> void:
    block(size, c + Vector3(0, size.y / 2.0, 0), wmat(color, seed))
    block(Vector3(size.x + 0.6, 0.4, size.z + 0.6), c + Vector3(0, size.y + 0.2, 0), Model.mat(roof))

static func house(c: Vector3, size: Vector3, color: Color, roof: Color, seed: float, rot_y: float = 0.0) -> void:
    block(size, c + Vector3(0, size.y / 2.0, 0), wmat(color, seed))
    var pm := PrismMesh.new()
    pm.size = Vector3(size.x + 0.8, 2.2, size.z + 0.6)
    bmesh(pm, Model.mat(roof), c + Vector3(0, size.y + 1.1, 0), Vector3(0, rot_y, 0))

## Hollow building with a door gap. side: "s", "n", "e", "w".
static func hollow(c: Vector3, size: Vector3, color: Color, roof: Color, side: String, gap: float = 3.0) -> void:
    var t := 0.4
    var wm := Model.mat(color)
    var hx := size.x / 2.0
    var hz := size.z / 2.0
    var y := size.y / 2.0
    var walls := {"s": [Vector3(0, y, hz), size.x, true], "n": [Vector3(0, y, -hz), size.x, true], "e": [Vector3(hx, y, 0), size.z, false], "w": [Vector3(-hx, y, 0), size.z, false]}
    for k in walls.keys():
        var w: Array = walls[k]
        var p: Vector3 = c + w[0]
        var length: float = w[1]
        var along_x: bool = w[2]
        if k == side:
            var seg := (length - gap) / 2.0
            var off := gap / 2.0 + seg / 2.0
            for s in [-1.0, 1.0]:
                var d := Vector3(off * s, 0, 0) if along_x else Vector3(0, 0, off * s)
                var sz := Vector3(seg, size.y, t) if along_x else Vector3(t, size.y, seg)
                block(sz, p + d, wm)
            var lint := Vector3(gap, size.y - 2.7, t) if along_x else Vector3(t, size.y - 2.7, gap)
            block(lint, Vector3(p.x, 2.7 + (size.y - 2.7) / 2.0, p.z), wm)
        else:
            block(Vector3(length, size.y, t) if along_x else Vector3(t, size.y, length), p, wm)
    block(Vector3(size.x + 0.6, 0.4, size.z + 0.6), c + Vector3(0, size.y + 0.2, 0), Model.mat(roof))
    block(Vector3(size.x - 0.4, 0.06, size.z - 0.4), c + Vector3(0, 0.03, 0), Model.mat(color.darkened(0.45)), false)

static func steps(list: Array) -> void:
    var wood := Model.mat(Color(0.55, 0.38, 0.2))
    for s in list:
        var p: Vector3 = s[0]
        var h: float = s[1]
        block(Vector3(1.6, h, 1.6), Vector3(p.x, h / 2.0, p.z), wood)

static func label(root: Node3D, text: String, pos: Vector3, rot_y: float, size: int = 96, color: Color = Color(1, 0.95, 0.82)) -> Label3D:
    var l := Label3D.new()
    l.text = text
    l.font_size = size
    l.outline_size = 14
    l.modulate = color
    l.outline_modulate = Color(0.05, 0.04, 0.06)
    l.position = pos
    l.rotation.y = rot_y
    root.add_child(l)
    return l

## A door that can open (hide + disable collision).
static func door(root: Node3D, pos: Vector3, size: Vector3, color: Color) -> Dictionary:
    var n := Node3D.new()
    n.position = pos
    root.add_child(n)
    Model.add_mesh(n, Model.box(size), Model.mat(color, 0.0, 0.5, 0.4))
    var sb := StaticBody3D.new()
    n.add_child(sb)
    var cs := CollisionShape3D.new()
    var bs := BoxShape3D.new()
    bs.size = size
    cs.shape = bs
    sb.add_child(cs)
    return {"node": n, "shape": cs}

static func build(root: Node3D) -> Dictionary:
    var info := {}
    body = StaticBody3D.new()
    body.name = "Static"
    root.add_child(body)
    var rng := RandomNumberGenerator.new()
    rng.seed = 7

    # ---- ground, beach, lake
    var gm := PlaneMesh.new()
    gm.size = Vector2(340, 236)
    Model.add_mesh(root, gm, Model.mat(Color(0.36, 0.55, 0.27)), Vector3(0, 0, -42), Vector3.ZERO, "Ground")
    col(Vector3(340, 2, 236), Vector3(0, -1, -42))
    col(Vector3(340, 2, 100), Vector3(0, -2.0, 126))
    var sand := Model.mat(Color(0.86, 0.78, 0.55))
    bmesh(Model.box(Vector3(240, 0.08, 8)), sand, Vector3(0, 0.0, 72))
    var lake_bed := PlaneMesh.new()
    lake_bed.size = Vector2(340, 100)
    Model.add_mesh(root, lake_bed, Model.mat(Color(0.55, 0.5, 0.36)), Vector3(0, -1.0, 126))
    var water := PlaneMesh.new()
    water.size = Vector2(340, 100)
    var wmatl := StandardMaterial3D.new()
    wmatl.albedo_color = Color(0.2, 0.45, 0.65, 0.78)
    wmatl.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    wmatl.roughness = 0.08
    wmatl.metallic = 0.2
    Model.add_mesh(root, water, wmatl, Vector3(0, -0.25, 126), Vector3.ZERO, "Lake")
    for p in [Vector3(170, 4, -40), Vector3(-170, 4, -40), Vector3(0, 4, -128)]:
        pass
    col(Vector3(2, 20, 260), Vector3(113, 10, -10))
    col(Vector3(2, 20, 260), Vector3(-113, 10, -10))
    col(Vector3(260, 20, 2), Vector3(0, 10, -115))
    col(Vector3(260, 20, 2), Vector3(0, 10, 112))

    # ---- roads + lamps
    var asphalt := Model.mat(Color(0.2, 0.2, 0.22), 0.0, 0.95)
    var paint := Model.mat(Color(0.95, 0.85, 0.35))
    for r in XL:
        var length: float = r[2] - r[1]
        bmesh(Model.box(Vector3(8, 0.06, length + 8)), asphalt, Vector3(r[0], 0.03, (r[1] + r[2]) / 2.0))
        var z: float = r[1] + 6.0
        while z < r[2] - 4.0:
            bmesh(Model.box(Vector3(0.25, 0.02, 2.2)), paint, Vector3(r[0], 0.07, z))
            z += 6.0
    for r in ZL:
        var length: float = r[2] - r[1]
        bmesh(Model.box(Vector3(length + 8, 0.06, 8)), asphalt, Vector3((r[1] + r[2]) / 2.0, 0.035, r[0]))
        var x: float = r[1] + 6.0
        while x < r[2] - 4.0:
            bmesh(Model.box(Vector3(2.2, 0.02, 0.25)), paint, Vector3(x, 0.075, r[0]))
            x += 6.0
    var pole := Model.mat(Color(0.25, 0.25, 0.28), 0.0, 0.5, 0.6)
    var lampm := Model.mat(Color(1.0, 0.85, 0.55), 1.5)
    for x in [-60.0, -20.0, 20.0, 60.0]:
        for z in [-60.0, -20.0, 20.0, 60.0]:
            var lp := Vector3(x + 4.6, 0, z + 4.6)
            bmesh(Model.cyl(0.09, 0.12, 5.0, 6), pole, lp + Vector3(0, 2.5, 0))
            bmesh(Model.box(Vector3(0.5, 0.25, 0.5)), lampm, lp + Vector3(0, 5.05, 0))

    # ---- block pads (sidewalks)
    var walk := Model.mat(Color(0.5, 0.49, 0.47))
    for bx in [-40.0, 0.0, 40.0]:
        for bz in [-40.0, 0.0, 40.0]:
            if bx == 40.0 and bz == 40.0:
                bmesh(Model.box(Vector3(32, 0.12, 32)), Model.mat(Color(0.3, 0.6, 0.28)), Vector3(bx, 0.06, bz))
            elif bx == 0.0 and bz == 0.0:
                bmesh(Model.box(Vector3(32, 0.14, 32)), Model.mat(Color(0.6, 0.52, 0.44)), Vector3(bx, 0.07, bz))
            else:
                bmesh(Model.box(Vector3(32, 0.12, 32)), walk, Vector3(bx, 0.06, bz))

    # ---- town square
    var stone := Model.mat(Color(0.72, 0.7, 0.66))
    bmesh(Model.cyl(3.2, 3.4, 0.8, 16), stone, Vector3(0, 0.4, 0))
    col(Vector3(4.8, 0.8, 4.8), Vector3(0, 0.4, 0))
    bmesh(Model.cyl(2.8, 2.8, 0.05, 16), Model.mat(Color(0.35, 0.65, 0.9), 0.4, 0.1), Vector3(0, 0.82, 0))
    bmesh(Model.cyl(0.6, 0.7, 1.3, 8), stone, Vector3(0, 1.45, 0))
    col(Vector3(1.0, 1.3, 1.0), Vector3(0, 1.45, 0))
    building(Vector3(11, 0, -11), Vector3(4, 16, 4), Color(0.62, 0.42, 0.32), Color(0.3, 0.2, 0.18), 3.0)
    bmesh(Model.cyl(0.0, 3.2, 3.5, 4), Model.mat(Color(0.3, 0.2, 0.18)), Vector3(11, 18.1, -11), Vector3(0, PI / 4, 0))
    var face := Model.mat(Color(0.97, 0.94, 0.85))
    bmesh(Model.box(Vector3(2.6, 2.6, 0.1)), face, Vector3(11, 13, -8.95))
    bmesh(Model.box(Vector3(0.1, 2.6, 2.6)), face, Vector3(8.95, 13, -11))
    info.clock_labels = [label(root, "7:00", Vector3(11, 13, -8.88), 0.0, 120, Color(0.1, 0.08, 0.08)), label(root, "7:00", Vector3(8.88, 13, -11), -PI / 2, 120, Color(0.1, 0.08, 0.08))]
    for l in info.clock_labels:
        l.outline_size = 0
    # market stall + benches + transformer
    var wood := Model.mat(Color(0.55, 0.38, 0.2))
    block(Vector3(3, 1, 1.2), Vector3(-8, 0.5, 9.2), wood)
    bmesh(Model.box(Vector3(3.6, 0.1, 2.6)), Model.mat(Color(0.85, 0.25, 0.25)), Vector3(-8, 2.6, 8.8))
    for px in [-9.6, -6.4]:
        bmesh(Model.cyl(0.06, 0.06, 2.6, 6), wood, Vector3(px, 1.3, 7.7))
    for b in [Vector3(-6, 0, -6), Vector3(6, 0, 6), Vector3(-10, 0, -2)]:
        block(Vector3(2.4, 0.5, 0.7), b + Vector3(0, 0.25, 0), wood)
    block(Vector3(1.6, 2.0, 1.2), Vector3(11, 1.0, 11.8), Model.mat(Color(0.45, 0.48, 0.45), 0.0, 0.4, 0.6))
    bmesh(Model.box(Vector3(1.0, 0.3, 0.05)), Model.mat(Color(1, 0.8, 0.1), 1.0), Vector3(11, 1.5, 11.18))

    # ---- diner (W)
    building(Vector3(-44, 0, 0), Vector3(14, 5, 18), Color(0.85, 0.55, 0.55), Color(0.35, 0.2, 0.2), 1.0)
    bmesh(Model.box(Vector3(2.4, 0.2, 18)), Model.mat(Color(0.9, 0.9, 0.9)), Vector3(-36.0, 3.2, 0))
    label(root, "DINER", Vector3(-36.6, 4.1, 0), PI / 2, 140, Color(1, 0.4, 0.45))
    block(Vector3(1.0, 1.0, 1.0), Vector3(-34.6, 0.5, 5.2), Model.mat(Color(0.18, 0.18, 0.2), 0.0, 0.4, 0.7))
    steps([[Vector3(-35.9, 0, -8.6), 1.2], [Vector3(-35.9, 0, -7.0), 2.4], [Vector3(-35.9, 0, -5.4), 3.6], [Vector3(-35.9, 0, -3.8), 4.8]])

    # ---- town hall (NW), hollow
    hollow(Vector3(-40, 0, -42), Vector3(16, 6, 12), Color(0.86, 0.84, 0.78), Color(0.3, 0.32, 0.38), "s")
    for cx in [-45.0, -35.0]:
        bmesh(Model.cyl(0.35, 0.35, 5.6, 8), stone, Vector3(cx, 2.8, -35.2))
    label(root, "TOWN HALL", Vector3(-40, 4.6, -35.7), 0.0, 120)
    block(Vector3(3, 1, 1.2), Vector3(-40, 0.5, -45.5), wood)
    bmesh(Model.box(Vector3(0.8, 0.5, 0.05)), Model.mat(Color(0.2, 0.25, 0.3), 0.6), Vector3(-40, 1.3, -45.9))
    bmesh(Model.cyl(0.35, 0.25, 0.6, 8), Model.mat(Color(0.7, 0.35, 0.2)), Vector3(-42.6, 0.3, -35.0))
    bmesh(Model.sph(0.45), Model.mat(Color(0.3, 0.65, 0.3)), Vector3(-42.6, 0.85, -35.0))
    var hall_light := OmniLight3D.new()
    hall_light.position = Vector3(-40, 4.5, -42)
    hall_light.omni_range = 11.0
    hall_light.light_energy = 1.2
    hall_light.light_color = Color(1, 0.9, 0.75)
    root.add_child(hall_light)

    # ---- police (N)
    building(Vector3(0, 0, -44), Vector3(16, 5, 12), Color(0.55, 0.62, 0.75), Color(0.2, 0.22, 0.3), 2.0)
    label(root, "POLICE", Vector3(0, 4.1, -37.85), 0.0, 120, Color(0.75, 0.88, 1.0))
    bmesh(Model.box(Vector3(1.2, 0.3, 0.3)), Model.mat(Color(0.2, 0.4, 1.0), 2.0), Vector3(-2, 5.55, -38.5))
    bmesh(Model.box(Vector3(1.2, 0.3, 0.3)), Model.mat(Color(1.0, 0.2, 0.2), 2.0), Vector3(2, 5.55, -38.5))

    # ---- radio station (NE)
    building(Vector3(40, 0, -42), Vector3(12, 5, 10), Color(0.92, 0.86, 0.7), Color(0.4, 0.3, 0.2), 4.0)
    label(root, "KHFR RADIO", Vector3(40, 4.1, -36.85), 0.0, 110, Color(1, 0.8, 0.4))
    bmesh(Model.cyl(0.15, 0.6, 24, 6), Model.mat(Color(0.75, 0.3, 0.25), 0.0, 0.5, 0.5), Vector3(46, 12, -50))
    col(Vector3(1.0, 24, 1.0), Vector3(46, 12, -50))
    bmesh(Model.sph(0.4), Model.mat(Color(1, 0.1, 0.1), 3.0), Vector3(46, 24.2, -50))
    block(Vector3(0.1, 2.4, 1.4), Vector3(46.05, 1.2, -42), Model.mat(Color(0.4, 0.3, 0.25)), false)
    block(Vector3(0.4, 1.1, 0.4), Vector3(35.5, 0.55, -35.5), Model.mat(Color(0.25, 0.35, 0.7)))

    # ---- clinic (E)
    building(Vector3(44, 0, 0), Vector3(14, 5, 16), Color(0.93, 0.94, 0.96), Color(0.5, 0.55, 0.6), 5.0)
    label(root, "CLINIC", Vector3(36.85, 4.1, 0), -PI / 2, 120, Color(1, 0.3, 0.3))
    bmesh(Model.box(Vector3(0.1, 1.2, 0.4)), Model.mat(Color(1, 0.15, 0.15), 1.0), Vector3(36.9, 3.1, 3.5))
    bmesh(Model.box(Vector3(0.1, 0.4, 1.2)), Model.mat(Color(1, 0.15, 0.15), 1.0), Vector3(36.9, 3.1, 3.5))

    # ---- home block (SW)
    building(Vector3(-44, 0, 44), Vector3(10, 4.5, 10), Color(0.95, 0.85, 0.55), Color(0.55, 0.3, 0.2), 6.0)
    label(root, "HOME", Vector3(-38.85, 3.4, 44), PI / 2, 100)
    house(Vector3(-30, 0, 51), Vector3(7, 4, 7), Color(0.6, 0.75, 0.85), Color(0.3, 0.3, 0.4), 7.0)
    house(Vector3(-30, 0, 31), Vector3(7, 4, 7), Color(0.85, 0.7, 0.8), Color(0.4, 0.25, 0.3), 8.0)
    info.spawn = Vector3(-37.0, 0.1, 44.0)

    # ---- store (S)
    building(Vector3(0, 0, 44), Vector3(16, 4.5, 10), Color(0.55, 0.75, 0.5), Color(0.25, 0.35, 0.2), 9.0)
    label(root, "HANK'S GENERAL", Vector3(0, 3.6, 38.85), PI, 100, Color(1, 0.95, 0.7))
    bmesh(Model.box(Vector3(16, 0.15, 2.2)), Model.mat(Color(0.9, 0.5, 0.2)), Vector3(0, 3.0, 38.0))
    steps([[Vector3(9.0, 0, 48.0), 1.1], [Vector3(9.0, 0, 46.4), 2.2], [Vector3(9.0, 0, 44.8), 3.3], [Vector3(9.0, 0, 43.2), 4.4]])

    # ---- park (SE)
    bmesh(Model.cyl(5.0, 5.0, 0.04, 16), Model.mat(Color(0.25, 0.5, 0.75), 0.3, 0.1), Vector3(46, 0.14, 46))
    block(Vector3(2.4, 0.5, 0.7), Vector3(32, 0.25, 32.0), wood)
    var trunk := Model.mat(Color(0.4, 0.27, 0.16))
    var leaf := Model.mat(Color(0.22, 0.5, 0.22))
    var leaf2 := Model.mat(Color(0.32, 0.58, 0.2))
    var tree_spots: Array = [Vector3(28, 0, 46), Vector3(30, 0, 52), Vector3(37, 0, 53), Vector3(52, 0, 33), Vector3(53, 0, 28), Vector3(36, 0, 27), Vector3(49, 0, 54)]
    var tries := 0
    while tree_spots.size() < 60 and tries < 2000:
        tries += 1
        var p := Vector3(rng.randf_range(-104, 104), 0, rng.randf_range(-108, 66))
        var bad := false
        for r in XL:
            if absf(p.x - r[0]) < 7.0 and p.z > r[1] - 7.0 and p.z < r[2] + 7.0:
                bad = true
        for r in ZL:
            if absf(p.z - r[0]) < 7.0 and p.x > r[1] - 7.0 and p.x < r[2] + 7.0:
                bad = true
        if absf(p.x) < 66 and absf(p.z) < 66:
            bad = true
        if p.x > -6 and p.x < 50 and p.z < -66:
            bad = true
        if p.x > 72 and absf(p.z - 20) < 14:
            bad = true
        if p.x < -64 and p.x > -92 and p.z > -6 and p.z < 18:
            bad = true
        for hp in [Vector3(-76, 0, -40), Vector3(-76, 0, -8), Vector3(-76, 0, 44), Vector3(76, 0, -40), Vector3(76, 0, -6), Vector3(78, 0, 50), Vector3(40, 0, 70), Vector3(-40, 0, 70), Vector3(-24, 0, -78), Vector3(-48, 0, -80), Vector3(70, 0, -82)]:
            if p.distance_to(hp) < 9.0:
                bad = true
        if not bad:
            tree_spots.append(p)
    for i in tree_spots.size():
        var p: Vector3 = tree_spots[i]
        var s := 0.8 + 0.5 * fmod(float(i) * 0.37, 1.0)
        bmesh(Model.cyl(0.18 * s, 0.25 * s, 2.4 * s, 6), trunk, p + Vector3(0, 1.2 * s, 0))
        if i % 3 == 0:
            bmesh(Model.cyl(0.0, 1.8 * s, 4.0 * s, 7), leaf, p + Vector3(0, 4.0 * s, 0))
        else:
            bmesh(Model.sph(1.6 * s), leaf2 if i % 2 == 0 else leaf, p + Vector3(0, 3.3 * s, 0))
        col(Vector3(0.5, 3.0, 0.5), p + Vector3(0, 1.5, 0))

    # ---- outskirts houses
    var hcols := [Color(0.85, 0.8, 0.7), Color(0.7, 0.8, 0.9), Color(0.9, 0.75, 0.6), Color(0.75, 0.85, 0.7), Color(0.88, 0.7, 0.72)]
    var hi := 0
    for hp in [Vector3(-76, 0, -40), Vector3(-76, 0, -8), Vector3(-76, 0, 44), Vector3(76, 0, -40), Vector3(76, 0, -6), Vector3(78, 0, 50), Vector3(40, 0, 70), Vector3(-40, 0, 66), Vector3(-24, 0, -78), Vector3(-48, 0, -80), Vector3(70, 0, -82)]:
        house(hp, Vector3(8, 4, 7), hcols[hi % hcols.size()], Color(0.35, 0.25, 0.25) if hi % 2 == 0 else Color(0.25, 0.3, 0.4), 10.0 + hi)
        hi += 1

    # ---- gas station (far W)
    var gas_red := Model.mat(Color(0.85, 0.2, 0.15))
    block(Vector3(10, 0.4, 8), Vector3(-75, 4.3, 8), Model.mat(Color(0.95, 0.95, 0.95)))
    bmesh(Model.box(Vector3(10.1, 0.5, 8.1)), gas_red, Vector3(-75, 3.9, 8))
    for gx in [-79.5, -70.5]:
        for gz in [4.5, 11.5]:
            block(Vector3(0.4, 4.1, 0.4), Vector3(gx, 2.05, gz), Model.mat(Color(0.9, 0.9, 0.9)))
    for gx in [-77.0, -73.0]:
        block(Vector3(0.8, 1.6, 0.6), Vector3(gx, 0.8, 8), gas_red)
    building(Vector3(-86, 0, 8), Vector3(6, 3.5, 6), Color(0.9, 0.9, 0.85), Color(0.8, 0.2, 0.15), 20.0)
    label(root, "GAS", Vector3(-75, 3.9, 12.1), 0.0, 120, Color(1, 1, 1))
    bmesh(Model.cyl(0.12, 0.12, 1.4, 6), Model.mat(Color(0.95, 0.8, 0.1)), Vector3(-69.5, 0.7, 6.0))
    steps([[Vector3(-72.6, 0, 2.9), 1.2], [Vector3(-74.2, 0, 2.9), 2.6]])

    # ---- pier
    block(Vector3(3, 0.3, 22), Vector3(0, 0.15, 85), wood)
    for pz in [78.0, 84.0, 90.0, 95.5]:
        for px in [-1.4, 1.4]:
            bmesh(Model.cyl(0.15, 0.15, 1.6, 6), trunk, Vector3(px, -0.5, pz))
    label(root, "PIER", Vector3(2.6, 1.8, 73.5), 0.0, 90)
    bmesh(Model.cyl(0.08, 0.08, 1.8, 6), wood, Vector3(2.6, 0.9, 73.4))

    # ---- silo compound (far N)
    var fence := Model.mat(Color(0.55, 0.57, 0.6), 0.0, 0.4, 0.7)
    block(Vector3(44, 3.2, 0.2), Vector3(22, 1.6, -106), fence)
    block(Vector3(0.2, 3.2, 34), Vector3(0, 1.6, -89), fence)
    block(Vector3(0.2, 3.2, 34), Vector3(44, 1.6, -89), fence)
    block(Vector3(18, 3.2, 0.2), Vector3(9, 1.6, -72), fence)
    block(Vector3(22, 3.2, 0.2), Vector3(33, 1.6, -72), fence)
    bmesh(Model.box(Vector3(44, 0.25, 0.25)), Model.mat(Color(0.9, 0.75, 0.1)), Vector3(22, 3.3, -72))
    block(Vector3(2, 2.6, 2), Vector3(25.5, 1.3, -68.5), Model.mat(Color(0.5, 0.55, 0.45)))
    label(root, "SILO 7 - AUTHORIZED ONLY", Vector3(20, 4.0, -71.8), 0.0, 80, Color(1, 0.85, 0.2))
    bmesh(Model.cyl(7.0, 7.4, 0.6, 20), Model.mat(Color(0.6, 0.6, 0.58)), SILO + Vector3(0, 0.3, 0))
    col(Vector3(10, 0.6, 10), SILO + Vector3(0, 0.3, 0))
    bmesh(Model.box(Vector3(5.6, 0.12, 2.6)), Model.mat(Color(0.3, 0.32, 0.3), 0.0, 0.4, 0.8), SILO + Vector3(0, 0.66, -1.35))
    bmesh(Model.box(Vector3(5.6, 0.12, 2.6)), Model.mat(Color(0.3, 0.32, 0.3), 0.0, 0.4, 0.8), SILO + Vector3(0, 0.66, 1.35))
    bmesh(Model.box(Vector3(6.0, 0.13, 0.3)), Model.mat(Color(0.95, 0.8, 0.1)), SILO + Vector3(0, 0.67, 0))
    hollow(Vector3(10, 0, -90), Vector3(10, 4, 8), Color(0.55, 0.6, 0.55), Color(0.3, 0.33, 0.3), "e")
    label(root, "CONTROL", Vector3(15.25, 3.4, -90), PI / 2, 90, Color(1, 0.85, 0.2))
    block(Vector3(1.2, 1.2, 4), Vector3(6.4, 0.6, -90), Model.mat(Color(0.35, 0.38, 0.4), 0.0, 0.4, 0.6))
    bmesh(Model.box(Vector3(0.1, 0.5, 0.8)), Model.mat(Color(0.2, 1.0, 0.4), 2.0), Vector3(7.05, 1.3, -91.2))
    bmesh(Model.box(Vector3(0.1, 0.5, 0.8)), Model.mat(Color(1.0, 0.15, 0.1), 2.0), Vector3(7.05, 1.3, -88.8))
    block(Vector3(0.2, 0.4, 0.4), Vector3(15.3, 1.4, -87.6), Model.mat(Color(0.1, 0.1, 0.1), 0.0), false)
    var ctl_light := OmniLight3D.new()
    ctl_light.position = Vector3(10, 3.4, -90)
    ctl_light.omni_range = 8.0
    ctl_light.light_color = Color(1, 0.4, 0.3)
    root.add_child(ctl_light)

    # ---- bunker (far E)
    hollow(Vector3(86, 0, 20), Vector3(10, 3.4, 10), Color(0.5, 0.5, 0.48), Color(0.35, 0.45, 0.3), "w")
    var pm := PrismMesh.new()
    pm.size = Vector3(10, 4, 12)
    bmesh(pm, Model.mat(Color(0.33, 0.5, 0.26)), Vector3(97, 2.0, 20), Vector3(0, PI / 2, 0))
    label(root, "SHELTER", Vector3(80.75, 2.9, 20), -PI / 2, 90, Color(1, 0.85, 0.2))
    block(Vector3(0.2, 0.4, 0.4), Vector3(80.75, 1.4, 22.3), Model.mat(Color(0.1, 0.1, 0.1)), false)
    block(Vector3(0.4, 1.2, 0.4), Vector3(90.2, 0.6, 20), Model.mat(Color(0.8, 0.15, 0.1), 0.6))
    steps([[Vector3(88.6, 0, 13.6), 1.2], [Vector3(87.0, 0, 13.6), 2.4], [Vector3(85.4, 0, 13.6), 3.4]])
    var bunker_light := OmniLight3D.new()
    bunker_light.position = Vector3(86, 3.0, 20)
    bunker_light.omni_range = 7.0
    bunker_light.light_color = Color(1, 0.85, 0.6)
    root.add_child(bunker_light)

    # ---- distant hills for the horizon
    var hill := Model.mat(Color(0.32, 0.42, 0.3))
    for i in 14:
        var a := TAU * float(i) / 14.0
        var d := 190.0 + 15.0 * sin(float(i) * 2.3)
        var r := 40.0 + 15.0 * cos(float(i) * 1.7)
        bmesh(Model.cyl(0.0, r, 30.0 + 18.0 * sin(float(i) * 3.1), 7), hill, Vector3(cos(a) * d, 10.0, sin(a) * d - 20.0))

    # ---- movable doors
    info.doors = {
        "townhall": door(root, Vector3(-40, 1.35, -36), Vector3(3, 2.7, 0.3), Color(0.45, 0.28, 0.15)),
        "gate": door(root, Vector3(20, 1.6, -72), Vector3(4, 3.2, 0.25), Color(0.75, 0.7, 0.2)),
        "control": door(root, Vector3(15, 1.35, -90), Vector3(0.3, 2.7, 3), Color(0.4, 0.42, 0.45)),
        "bunker": door(root, Vector3(81, 1.35, 20), Vector3(0.3, 2.7, 3), Color(0.35, 0.37, 0.35)),
    }
    flush(root)
    return info
