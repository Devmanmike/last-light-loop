extends CanvasLayer
## HUD, menus, the shop, the journal, ending screens and touch controls. All built in code.
const Data = preload("res://scripts/data.gd")
const World = preload("res://scripts/world.gd")

const AMBER := Color(1.0, 0.72, 0.28)
const CYAN := Color(0.45, 0.85, 1.0)

class MiniMap extends Control:
    var main
    func w2m(p: Vector3) -> Vector2:
        var sc := size.x / 230.0
        return Vector2((p.x + 115.0) * sc, (p.z + 115.0) * sc)
    func _draw() -> void:
        if main == null:
            return
        draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.07, 0.06, 0.75))
        draw_rect(Rect2(w2m(Vector3(-115, 0, 76)), w2m(Vector3(115, 0, 115)) - w2m(Vector3(-115, 0, 76))), Color(0.2, 0.4, 0.65, 0.8))
        for r in World.XL:
            draw_line(w2m(Vector3(r[0], 0, r[1])), w2m(Vector3(r[0], 0, r[2])), Color(0.55, 0.55, 0.55), 3.0)
        for r in World.ZL:
            draw_line(w2m(Vector3(r[1], 0, r[0])), w2m(Vector3(r[2], 0, r[0])), Color(0.55, 0.55, 0.55), 3.0)
        draw_rect(Rect2(w2m(Vector3(0, 0, -106)), w2m(Vector3(44, 0, -72)) - w2m(Vector3(0, 0, -106))), Color(1, 0.3, 0.2, 0.9), false, 2.0)
        draw_circle(w2m(Vector3(86, 0, 20)), 4.0, Color(0.6, 0.9, 0.4))
        if main.lvl("map") >= 2:
            for i in main.shard_nodes.size():
                if main.shard_nodes[i].visible:
                    draw_circle(w2m(main.shard_nodes[i].position), 2.5, Color(0.4, 0.9, 1.0))
        for n in main.npcs.values():
            draw_circle(w2m(n.position), 3.5, Color(1, 0.9, 0.4))
        var ob: Dictionary = main.objective()
        if ob.target != null:
            draw_circle(w2m(ob.target), 5.0, Color(1, 0.45, 0.2))
            draw_circle(w2m(ob.target), 2.5, Color(1, 1, 1))
        var pp: Vector2 = w2m(main.player.global_position)
        var y: float = main.cam_yaw
        var f := Vector2(-sin(y), -cos(y))
        var r := Vector2(f.y, -f.x)
        draw_colored_polygon(PackedVector2Array([pp + f * 8.0, pp - f * 5.0 + r * 5.0, pp - f * 5.0 - r * 5.0]), Color(0.3, 0.9, 1.0))
        draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.5), false, 1.5)

class Arrow extends Control:
    var ang := 0.0
    func _draw() -> void:
        var c := size / 2.0
        var pts := PackedVector2Array([Vector2(0, -22), Vector2(14, 14), Vector2(0, 6), Vector2(-14, 14)])
        var out := PackedVector2Array()
        for p in pts:
            out.append(c + p.rotated(ang))
        draw_colored_polygon(out, Color(1, 0.55, 0.2, 0.95))
        out.append(out[0])
        draw_polyline(out, Color(0.1, 0.05, 0.0), 2.0)

class TouchPad extends Control:
    var main
    var stick_id := -1
    var look_id := -1
    var origin := Vector2.ZERO
    var cur := Vector2.ZERO
    var buttons: Array = []
    func _over_button(p: Vector2) -> bool:
        for b in buttons:
            if b.visible and b.get_global_rect().has_point(p):
                return true
        return false
    func _input(event: InputEvent) -> void:
        if not visible:
            return
        if event is InputEventScreenTouch:
            if event.pressed:
                if _over_button(event.position):
                    return
                if event.position.x < size.x * 0.45 and stick_id == -1:
                    stick_id = event.index
                    origin = event.position
                    cur = origin
                elif look_id == -1:
                    look_id = event.index
            else:
                if event.index == stick_id:
                    stick_id = -1
                    main.touch_move = Vector2.ZERO
                if event.index == look_id:
                    look_id = -1
            queue_redraw()
        elif event is InputEventScreenDrag:
            if event.index == stick_id:
                cur = event.position
                var d: Vector2 = (cur - origin) / 70.0
                main.touch_move = Vector2(d.x, -d.y).limit_length(1.0)
                queue_redraw()
            elif event.index == look_id:
                main.touch_look += event.relative
    func _draw() -> void:
        if stick_id != -1:
            draw_circle(origin, 70.0, Color(1, 1, 1, 0.12))
            draw_circle(origin + (cur - origin).limit_length(70.0), 28.0, Color(1, 1, 1, 0.35))

var main
var root: Control
var play_ui: Control
var screen: Control = null
var screen_name := ""
var clock_lbl: Label
var loop_lbl: Label
var echo_lbl: Label
var gain_lbl: Label
var meter_bar: ProgressBar
var power_lbl: Label
var prompt_lbl: Label
var obj_lbl: Label
var carry_lbl: Label
var toast_box: VBoxContainer
var dialog: PanelContainer
var dialog_name: Label
var dialog_text: Label
var dialog_t := 0.0
var tint: ColorRect
var flash: ColorRect
var flash_alpha := 0.0
var skip_t := 0.0
var card: VBoxContainer
var card_title: Label
var card_sub: Label
var card_t := 0.0
var minimap: MiniMap
var arrow: Arrow
var touch: TouchPad
var echo_pulse := 0.0
var new_confirm := false
var new_btn: Button
var shop_scroll := 0

func setup(m) -> void:
    main = m
    process_mode = Node.PROCESS_MODE_ALWAYS
    layer = 10
    root = Control.new()
    root.set_anchors_preset(Control.PRESET_FULL_RECT)
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(root)
    tint = ColorRect.new()
    tint.set_anchors_preset(Control.PRESET_FULL_RECT)
    tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
    tint.color = Color(0, 0, 0, 0)
    root.add_child(tint)
    _build_play()
    flash = ColorRect.new()
    flash.set_anchors_preset(Control.PRESET_FULL_RECT)
    flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
    flash.color = Color(1, 1, 1, 0)
    root.add_child(flash)

func _lbl(text: String, sz: int, color: Color = Color.WHITE, outline: int = 6) -> Label:
    var l := Label.new()
    l.text = text
    l.add_theme_font_size_override("font_size", sz)
    l.add_theme_color_override("font_color", color)
    if outline > 0:
        l.add_theme_constant_override("outline_size", outline)
        l.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.05, 0.9))
    l.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return l

func _style(bg: Color, border: Color, radius: int = 10, pad: int = 16) -> StyleBoxFlat:
    var s := StyleBoxFlat.new()
    s.bg_color = bg
    s.border_color = border
    s.set_border_width_all(2)
    s.set_corner_radius_all(radius)
    s.content_margin_left = pad
    s.content_margin_right = pad
    s.content_margin_top = pad * 0.7
    s.content_margin_bottom = pad * 0.7
    return s

func _btn(text: String, cb: Callable, sz: int = 24) -> Button:
    var b := Button.new()
    b.text = text
    b.add_theme_font_size_override("font_size", sz)
    b.add_theme_stylebox_override("normal", _style(Color(0.14, 0.1, 0.18, 0.95), Color(0.5, 0.36, 0.2), 8, 14))
    b.add_theme_stylebox_override("hover", _style(Color(0.28, 0.18, 0.12, 0.98), AMBER, 8, 14))
    b.add_theme_stylebox_override("focus", _style(Color(0.28, 0.18, 0.12, 0.98), AMBER, 8, 14))
    b.add_theme_stylebox_override("pressed", _style(Color(0.4, 0.25, 0.1, 1.0), AMBER, 8, 14))
    b.add_theme_stylebox_override("disabled", _style(Color(0.1, 0.1, 0.12, 0.8), Color(0.25, 0.25, 0.28), 8, 14))
    b.add_theme_color_override("font_disabled_color", Color(0.5, 0.5, 0.55))
    b.custom_minimum_size = Vector2(0, sz * 2.0)
    b.pressed.connect(cb)
    return b

func _build_play() -> void:
    play_ui = Control.new()
    play_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
    play_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
    root.add_child(play_ui)
    # clock (top center)
    var top := VBoxContainer.new()
    top.set_anchors_preset(Control.PRESET_CENTER_TOP)
    top.position = Vector2(-160, 10)
    top.custom_minimum_size = Vector2(320, 0)
    top.mouse_filter = Control.MOUSE_FILTER_IGNORE
    play_ui.add_child(top)
    clock_lbl = _lbl("7:00 AM", 44, Color(1, 0.96, 0.85), 10)
    clock_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    top.add_child(clock_lbl)
    loop_lbl = _lbl("LOOP 1", 18, AMBER)
    loop_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    top.add_child(loop_lbl)
    arrow = Arrow.new()
    arrow.custom_minimum_size = Vector2(60, 60)
    arrow.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
    top.add_child(arrow)
    # meter (top left)
    var tl := VBoxContainer.new()
    tl.position = Vector2(18, 16)
    tl.custom_minimum_size = Vector2(300, 0)
    tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
    play_ui.add_child(tl)
    tl.add_child(_lbl("TIME METER", 16, CYAN))
    meter_bar = ProgressBar.new()
    meter_bar.custom_minimum_size = Vector2(280, 20)
    meter_bar.show_percentage = false
    var fill := StyleBoxFlat.new()
    fill.bg_color = Color(0.3, 0.75, 1.0)
    fill.set_corner_radius_all(6)
    var bg := StyleBoxFlat.new()
    bg.bg_color = Color(0.05, 0.08, 0.12, 0.8)
    bg.set_corner_radius_all(6)
    bg.border_color = Color(0.4, 0.7, 0.9, 0.7)
    bg.set_border_width_all(2)
    meter_bar.add_theme_stylebox_override("fill", fill)
    meter_bar.add_theme_stylebox_override("background", bg)
    meter_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
    tl.add_child(meter_bar)
    power_lbl = _lbl("", 15, Color(0.85, 0.92, 1.0), 5)
    tl.add_child(power_lbl)
    carry_lbl = _lbl("", 16, Color(1, 0.9, 0.6), 5)
    tl.add_child(carry_lbl)
    # echoes (top right)
    var tr := VBoxContainer.new()
    tr.set_anchors_preset(Control.PRESET_TOP_RIGHT)
    tr.position = Vector2(-250, 14)
    tr.custom_minimum_size = Vector2(232, 0)
    tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
    play_ui.add_child(tr)
    echo_lbl = _lbl("ECHOES 0", 30, CYAN, 8)
    echo_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    tr.add_child(echo_lbl)
    gain_lbl = _lbl("+0 today", 16, Color(0.8, 0.9, 1.0))
    gain_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    tr.add_child(gain_lbl)
    minimap = MiniMap.new()
    minimap.main = main
    minimap.custom_minimum_size = Vector2(190, 190)
    minimap.size_flags_horizontal = Control.SIZE_SHRINK_END
    minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
    tr.add_child(minimap)
    # toasts (upper middle)
    toast_box = VBoxContainer.new()
    toast_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
    toast_box.position = Vector2(-380, 150)
    toast_box.custom_minimum_size = Vector2(760, 0)
    toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
    toast_box.add_theme_constant_override("separation", 4)
    play_ui.add_child(toast_box)
    # objective (bottom left)
    obj_lbl = _lbl("", 19, Color(1, 0.88, 0.6), 6)
    obj_lbl.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
    obj_lbl.position = Vector2(20, -60)
    obj_lbl.custom_minimum_size = Vector2(560, 0)
    obj_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    play_ui.add_child(obj_lbl)
    # prompt (bottom center)
    prompt_lbl = _lbl("", 24, Color.WHITE, 8)
    prompt_lbl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
    prompt_lbl.position = Vector2(-300, -120)
    prompt_lbl.custom_minimum_size = Vector2(600, 0)
    prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    play_ui.add_child(prompt_lbl)
    # dialog
    dialog = PanelContainer.new()
    dialog.add_theme_stylebox_override("panel", _style(Color(0.05, 0.04, 0.08, 0.88), AMBER, 10, 18))
    dialog.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
    dialog.position = Vector2(-380, -300)
    dialog.custom_minimum_size = Vector2(760, 0)
    dialog.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var dv := VBoxContainer.new()
    dialog.add_child(dv)
    dialog_name = _lbl("", 20, AMBER, 0)
    dv.add_child(dialog_name)
    dialog_text = _lbl("", 21, Color(0.96, 0.94, 0.9), 0)
    dialog_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    dialog_text.custom_minimum_size = Vector2(720, 0)
    dv.add_child(dialog_text)
    dialog.visible = false
    play_ui.add_child(dialog)
    # loop title card
    card = VBoxContainer.new()
    card.set_anchors_preset(Control.PRESET_CENTER)
    card.position = Vector2(-400, -120)
    card.custom_minimum_size = Vector2(800, 0)
    card.mouse_filter = Control.MOUSE_FILTER_IGNORE
    card_title = _lbl("LOOP 1", 86, Color(1, 0.95, 0.85), 14)
    card_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    card.add_child(card_title)
    card_sub = _lbl("", 24, AMBER, 8)
    card_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    card_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    card.add_child(card_sub)
    card.visible = false
    play_ui.add_child(card)
    # touch controls
    touch = TouchPad.new()
    touch.main = main
    touch.set_anchors_preset(Control.PRESET_FULL_RECT)
    touch.mouse_filter = Control.MOUSE_FILTER_IGNORE
    play_ui.add_child(touch)
    if main.touch_mode:
        var specs := [["E", "interact", Vector2(-120, -230), 96], ["JUMP", "jump", Vector2(-230, -130), 86], ["RUN", "sprint", Vector2(-120, -120), 86],
            ["<<", "rewind", Vector2(-330, -70), 64], ["SLOW", "slowmo", Vector2(-330, -150), 64], ["SKIP", "skip", Vector2(-330, -230), 64],
            ["BIKE", "bike", Vector2(-230, -230), 64], ["J", "journal", Vector2(-90, 170), 56], ["II", "pause", Vector2(-160, 170), 56]]
        for s in specs:
            var a: String = s[1]
            var b := _btn(s[0], func(): _touch_btn(a), 20)
            b.custom_minimum_size = Vector2(s[3], s[3])
            b.focus_mode = Control.FOCUS_NONE
            b.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT if s[2].y < 0 else Control.PRESET_TOP_RIGHT)
            b.position = s[2]
            if s[2].y > 0:
                b.position = Vector2(s[2].x, s[2].y - 60)
            b.modulate = Color(1, 1, 1, 0.75)
            play_ui.add_child(b)
            touch.buttons.append(b)
    play_ui.visible = false

func _touch_btn(a: String) -> void:
    if a == "sprint":
        main.touch_sprint = not main.touch_sprint
        toast("Run: " + ("on" if main.touch_sprint else "off"))
    else:
        main.touch_action(a)

# ---------------------------------------------------------------- per-frame
func _process(delta: float) -> void:
    var rd := delta / maxf(Engine.time_scale, 0.05)
    for c in toast_box.get_children():
        var t: float = c.get_meta("t") - rd
        c.set_meta("t", t)
        c.modulate.a = clampf(t, 0.0, 1.0)
        if t <= 0.0:
            c.queue_free()
    if dialog.visible:
        dialog_t -= rd
        if dialog_t <= 0.0:
            dialog.visible = false
    if card_t > 0.0:
        card_t -= rd
        card.visible = true
        card.modulate.a = clampf(card_t, 0.0, 1.0) * clampf((4.2 - card_t) * 3.0, 0.0, 1.0)
    else:
        card.visible = false
    if main.phase != "nuke":
        flash_alpha = move_toward(flash_alpha, 0.0, rd * 0.7)
    flash.color = Color(1, 0.98, 0.92, flash_alpha)
    skip_t = maxf(0.0, skip_t - rd)
    var tc := Color(0, 0, 0, 0)
    if main.rewinding:
        tc = Color(0.2, 0.45, 1.0, 0.22)
    elif main.slowmo:
        tc = Color(0.55, 0.3, 0.9, 0.16)
    if skip_t > 0.0:
        tc = Color(1, 1, 1, skip_t * 0.6)
    if main.sitting:
        tc = Color(1.0, 0.5, 0.2, 0.1)
    tint.color = tc
    echo_pulse = maxf(0.0, echo_pulse - rd * 2.0)
    echo_lbl.scale = Vector2.ONE * (1.0 + echo_pulse * 0.25)
    if minimap.visible:
        minimap.queue_redraw()

func update_play() -> void:
    clock_lbl.text = fmt_clock(main.clock)
    var late: bool = main.clock >= 17.0
    clock_lbl.add_theme_color_override("font_color", Color(1, 0.4, 0.3) if late else Color(1, 0.96, 0.85))
    var left: float = maxf(0.0, Data.DAY_END - main.clock)
    loop_lbl.text = "LOOP %d   -   %s" % [int(main.save.loop), ("%d min to 6 PM" % int(ceil(left * 60.0))) if left < 1.0 else "ends 6:00 PM"]
    echo_lbl.text = "ECHOES %d" % int(main.save.echoes)
    echo_lbl.pivot_offset = echo_lbl.size * Vector2(1.0, 0.5)
    gain_lbl.text = "+%d this loop" % main.loop_earned
    meter_bar.max_value = main.meter_max()
    meter_bar.value = main.meter
    if main.touch_mode:
        power_lbl.text = "<< rewind %ds (30)   SLOW slow-mo   SKIP +1h (%d)" % [int(main.rewind_secs()), int(main.skip_cost())]
    else:
        power_lbl.text = "R rewind %ds (30)   Q slow-mo%s   T skip hour (%d)" % [int(main.rewind_secs()), " ON" if main.slowmo else "", int(main.skip_cost())]
    var parts: Array = []
    for it in main.carrying:
        parts.append(Data.ERRANDS[it].item)
    var ct := ""
    if parts.size() > 0:
        ct = "Carrying: %s  (%d/%d)" % [", ".join(parts), parts.size(), main.pockets()]
    if main.keycard:
        ct += ("\n" if ct != "" else "") + "LAUNCH KEYCARD"
    if main.ivy_follow:
        ct += ("\n" if ct != "" else "") + "Ivy is following you"
    carry_lbl.text = ct
    var ob: Dictionary = main.objective()
    obj_lbl.text = "> " + ob.text
    minimap.visible = main.lvl("map") > 0
    arrow.visible = main.lvl("compass") > 0 and ob.target != null
    if arrow.visible:
        var d: Vector3 = ob.target - main.player.global_position
        var a := atan2(-d.x, -d.z) - float(main.cam_yaw)
        arrow.ang = -a
        arrow.queue_redraw()

func fmt_clock(h: float, ampm: bool = true) -> String:
    var hh := int(floor(h))
    var mm := int(floor((h - float(hh)) * 60.0))
    if mm >= 60:
        mm = 59
    var h12 := hh % 12
    if h12 == 0:
        h12 = 12
    if not ampm:
        return "%d:%02d" % [h12, mm]
    return "%d:%02d %s" % [h12, mm, "AM" if hh < 12 else "PM"]

func toast(text: String, color: Color = Color.WHITE, dur: float = 4.5) -> void:
    var l := _lbl(text, 21, color, 7)
    l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    l.custom_minimum_size = Vector2(760, 0)
    l.set_meta("t", dur)
    toast_box.add_child(l)
    while toast_box.get_child_count() > 4:
        var c := toast_box.get_child(0)
        toast_box.remove_child(c)
        c.queue_free()

func say(who: String, text: String) -> void:
    dialog_name.text = who
    dialog_name.visible = who != ""
    dialog_text.text = text
    dialog.visible = true
    dialog_t = clampf(text.length() / 15.0, 4.0, 11.0)

func set_prompt(text: String) -> void:
    if text == "":
        prompt_lbl.text = ""
    elif text.begins_with("Sitting"):
        prompt_lbl.text = text
    else:
        prompt_lbl.text = ("[E]  " if not main.touch_mode else "Tap E:  ") + text

func pulse_echoes() -> void:
    echo_pulse = 1.0

func skip_flash() -> void:
    skip_t = 0.5

func title_card(t: String, sub: String) -> void:
    card_title.text = t
    card_sub.text = sub
    card_t = 4.2

# ---------------------------------------------------------------- screens
func close_screen() -> void:
    if screen != null:
        screen.queue_free()
    screen = null
    screen_name = ""

func screen_open() -> bool:
    return screen != null

func _open(nm: String, dim: float = 0.6) -> VBoxContainer:
    close_screen()
    screen_name = nm
    var holder := Control.new()
    holder.set_anchors_preset(Control.PRESET_FULL_RECT)
    var bg := ColorRect.new()
    bg.set_anchors_preset(Control.PRESET_FULL_RECT)
    bg.color = Color(0.02, 0.01, 0.04, dim)
    holder.add_child(bg)
    var cc := CenterContainer.new()
    cc.set_anchors_preset(Control.PRESET_FULL_RECT)
    holder.add_child(cc)
    var panel := PanelContainer.new()
    panel.add_theme_stylebox_override("panel", _style(Color(0.06, 0.05, 0.09, 0.93), Color(0.55, 0.38, 0.18), 14, 26))
    cc.add_child(panel)
    var v := VBoxContainer.new()
    v.add_theme_constant_override("separation", 10)
    panel.add_child(v)
    root.add_child(holder)
    root.move_child(holder, root.get_child_count() - 2)
    screen = holder
    return v

func _focus_first(v: Control) -> void:
    await get_tree().process_frame
    if not is_instance_valid(v):
        return
    for c in v.find_children("*", "Button", true, false):
        var b: Button = c
        if b.visible and not b.disabled:
            b.grab_focus()
            return

func show_play() -> void:
    close_screen()
    play_ui.visible = true

func show_menu() -> void:
    play_ui.visible = false
    new_confirm = false
    var v := _open("menu", 0.25)
    var t := _lbl("LAST LIGHT LOOP", 74, AMBER, 14)
    t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    v.add_child(t)
    var s := _lbl("The missile launches at 6:00 PM. Every day. Only you remember.", 22, Color(0.95, 0.9, 0.85), 4)
    s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    v.add_child(s)
    v.add_child(HSeparator.new())
    if main.has_save():
        v.add_child(_btn("Continue  -  Loop %d  (%d Echoes)" % [int(main.save.loop), int(main.save.echoes)], func(): main.start_game(false), 26))
    new_btn = _btn("New Game", func(): _new_game(), 24)
    v.add_child(new_btn)
    v.add_child(_btn("Endings  (%d/%d found)" % [main.save.endings.size(), Data.ENDINGS.size()], func(): show_endings_only(), 22))
    v.add_child(_btn("How to Play", func(): show_help(), 22))
    var f := _lbl("Made with Godot 4.3  -  v0.1", 14, Color(0.6, 0.6, 0.65), 0)
    f.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    v.add_child(f)
    _focus_first(v)

func _new_game() -> void:
    if main.has_save() and not new_confirm:
        new_confirm = true
        new_btn.text = "Erase your save and start over?  Click again"
        return
    main.start_game(true)

func show_help() -> void:
    var v := _open("help", 0.4)
    v.add_child(_lbl("HOW TO PLAY", 40, AMBER, 8))
    var r := RichTextLabel.new()
    r.bbcode_enabled = true
    r.fit_content = true
    r.custom_minimum_size = Vector2(760, 0)
    r.add_theme_font_size_override("normal_font_size", 19)
    r.add_theme_font_size_override("bold_font_size", 19)
    r.text = "Halden Falls lives the same day over and over. At [b]6:00 PM[/b] a missile leaves the silo north of town and everything ends in a white flash. Then you wake up at home again.\n\n[b]Keep:[/b] Echoes, upgrades, clues and endings.   [b]Reset:[/b] the town, people, items and doors.\n\nEarn [color=#73d9ff]Echoes[/color] by running errands, stopping accidents, finding glowing shards and surviving. Spend them on upgrades between loops. Learn clues to unlock the [b]5 endings[/b].\n\n[b]Keyboard + mouse[/b]\nWASD move  -  Mouse look  -  Shift sprint  -  Space jump  -  E talk / use\nR rewind  -  Q slow-mo  -  T skip to next hour  -  F bike  -  J journal  -  Esc pause\n\n[b]Gamepad[/b]\nLeft stick move  -  Right stick look  -  A jump  -  B sprint  -  X talk / use\nLB rewind  -  RB slow-mo  -  Y skip hour  -  D-pad down bike  -  Back journal  -  Start pause"
    v.add_child(r)
    v.add_child(_btn("Back", func(): show_menu(), 22))
    _focus_first(v)

func _endings_text() -> String:
    var s := ""
    for e in Data.ENDINGS:
        if main.save.endings.has(e.id):
            s += "[color=#ffc04d][b]FOUND  -  %s[/b][/color]\n%s\n\n" % [e.title, e.text]
        else:
            s += "[color=#888899][b]LOCKED  -  %s[/b][/color]\n[i]Hint: %s[/i]\n\n" % [e.title, e.hint]
    return s

func show_endings_only() -> void:
    var v := _open("endings", 0.4)
    v.add_child(_lbl("ENDINGS  %d/%d" % [main.save.endings.size(), Data.ENDINGS.size()], 40, AMBER, 8))
    v.add_child(_rich(_endings_text(), Vector2(760, 440)))
    v.add_child(_btn("Back", func(): show_menu(), 22))
    _focus_first(v)

func _rich(text: String, sz: Vector2) -> RichTextLabel:
    var r := RichTextLabel.new()
    r.bbcode_enabled = true
    r.custom_minimum_size = sz
    r.add_theme_font_size_override("normal_font_size", 18)
    r.add_theme_font_size_override("bold_font_size", 19)
    r.add_theme_font_size_override("italics_font_size", 17)
    r.text = text
    return r

func show_pause() -> void:
    var v := _open("pause", 0.55)
    var t := _lbl("PAUSED", 52, AMBER, 10)
    t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    v.add_child(t)
    v.add_child(_btn("Resume", func(): main.resume(), 26))
    v.add_child(_btn("Journal", func(): show_journal(), 24))
    v.add_child(_btn("Save & Quit to Menu", func(): main.quit_to_menu(), 22))
    var h := _lbl("Your Echoes, upgrades and clues save automatically.", 16, Color(0.75, 0.75, 0.8), 0)
    h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    v.add_child(h)
    _focus_first(v)

func show_journal(back: Callable = Callable()) -> void:
    var v := _open("journal", 0.6)
    v.add_child(_lbl("JOURNAL", 40, AMBER, 8))
    var tabs := TabContainer.new()
    tabs.custom_minimum_size = Vector2(820, 470)
    tabs.add_theme_font_size_override("font_size", 19)
    v.add_child(tabs)
    var cs := ""
    var cat := ""
    var known := 0
    for id in Data.CLUE_ORDER:
        var c: Dictionary = Data.CLUES[id]
        if c.cat != cat:
            cat = c.cat
            cs += "[color=#ffb84d][b]%s[/b][/color]\n" % cat.to_upper()
        if main.knows(id):
            known += 1
            cs += "[b]%s[/b]  -  %s\n" % [c.title, c.text]
        else:
            cs += "[color=#666677]???[/color]\n"
    var r1 := _rich("Clues you learn stay with you in every loop.  (%d/%d)\n\n" % [known, Data.CLUE_ORDER.size()] + cs, Vector2(800, 420))
    r1.name = "Clues"
    tabs.add_child(r1)
    var r2 := _rich(_endings_text(), Vector2(800, 420))
    r2.name = "Endings %d of %d" % [main.save.endings.size(), Data.ENDINGS.size()]
    tabs.add_child(r2)
    var us := ""
    for u in Data.UPGRADES:
        var l: int = main.lvl(u.id)
        us += ("[b]%s[/b]  Lv %d/%d  -  %s\n" % [u.name, l, u.costs.size(), u.desc]) if l > 0 else ("[color=#777788]%s  Lv 0/%d  -  %s[/color]\n" % [u.name, u.costs.size(), u.desc])
    var r3 := _rich(us, Vector2(800, 420))
    r3.name = "Upgrades"
    tabs.add_child(r3)
    var ss := "Current loop: %d\nEchoes: %d   (earned in total: %d)\nEcho Shards ever found: %d/%d\nClues: %d/%d\nEndings: %d/%d\n\n[i]Day schedule tips are filed under Town as you witness them.[/i]" % [int(main.save.loop), int(main.save.echoes), int(main.save.total), main.save.shards.size(), Data.SHARDS.size(), known, Data.CLUE_ORDER.size(), main.save.endings.size(), Data.ENDINGS.size()]
    var r4 := _rich(ss, Vector2(800, 420))
    r4.name = "Stats"
    tabs.add_child(r4)
    var cb := back
    if not cb.is_valid():
        cb = func(): main.resume()
    v.add_child(_btn("Close", cb, 22))
    _focus_first(v)

func show_summary(d: Dictionary) -> void:
    play_ui.visible = false
    var v := _open("summary", 0.88)
    var t := _lbl("LOOP %d ENDED" % int(d.loop), 64, Color(1, 0.55, 0.4), 12)
    t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    v.add_child(t)
    var msg := "A white flash. Then... your bed, and morning light. The day is starting over, and you're the only one who remembers." if d.first else "6:00 PM. The light comes, like always."
    var m := _lbl(msg, 21, Color(0.95, 0.92, 0.88), 0)
    m.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    m.custom_minimum_size = Vector2(700, 0)
    m.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    v.add_child(m)
    v.add_child(HSeparator.new())
    for line in ["Echoes earned this loop: %d" % int(d.earned), "Survival bonus: +%d  (%d errands done)" % [int(d.bonus), int(d.errands)], "Total Echoes: %d" % int(main.save.echoes), "Clues known: %d/%d    Endings: %d/%d" % [int(d.clues), int(d.clue_total), int(d.endings), Data.ENDINGS.size()]]:
        var l := _lbl(line, 22, CYAN, 0)
        l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        v.add_child(l)
    v.add_child(_btn("Continue to upgrades", func(): main.go_shop(), 26))
    _focus_first(v)

func show_ending(e: Dictionary, first: bool, amt: int) -> void:
    play_ui.visible = false
    var v := _open("ending", 0.9)
    var k := _lbl("ENDING %d/%d FOUND" % [main.save.endings.size(), Data.ENDINGS.size()] if first else "ENDING", 22, AMBER, 0)
    k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    v.add_child(k)
    var t := _lbl(str(e.get("title", "")).to_upper(), 60, Color(1, 0.95, 0.85), 12)
    t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    v.add_child(t)
    var m := _lbl(e.get("text", ""), 22, Color(0.92, 0.9, 0.88), 0)
    m.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    m.custom_minimum_size = Vector2(720, 0)
    m.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    v.add_child(m)
    v.add_child(HSeparator.new())
    var r := _lbl("+%d Echoes%s" % [amt, "  (first time!)" if first else ""], 26, CYAN, 0)
    r.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    v.add_child(r)
    var n := _lbl("But the loop isn't done with you yet.", 18, Color(0.7, 0.7, 0.75), 0)
    n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    v.add_child(n)
    v.add_child(_btn("Keep looping", func(): main.go_shop(), 26))
    _focus_first(v)

func show_shop() -> void:
    play_ui.visible = false
    var v := _open("shop", 0.45)
    var hb := HBoxContainer.new()
    v.add_child(hb)
    var t := _lbl("BETWEEN LOOPS", 40, AMBER, 8)
    t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    hb.add_child(t)
    hb.add_child(_lbl("ECHOES %d" % int(main.save.echoes), 32, CYAN, 6))
    v.add_child(_lbl("Spend Echoes on upgrades. They last forever. Loop %d starts when you wake up." % int(main.save.loop), 18, Color(0.85, 0.85, 0.9), 0))
    var sc := ScrollContainer.new()
    sc.custom_minimum_size = Vector2(900, 430)
    sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    v.add_child(sc)
    var grid := GridContainer.new()
    grid.columns = 2
    grid.add_theme_constant_override("h_separation", 10)
    grid.add_theme_constant_override("v_separation", 8)
    grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    sc.add_child(grid)
    for u in Data.UPGRADES:
        var l: int = main.lvl(u.id)
        var maxed: bool = l >= u.costs.size()
        var card_p := PanelContainer.new()
        card_p.add_theme_stylebox_override("panel", _style(Color(0.1, 0.08, 0.14, 0.95), Color(0.35, 0.28, 0.2) if not maxed else Color(0.3, 0.6, 0.4), 8, 12))
        card_p.custom_minimum_size = Vector2(440, 0)
        grid.add_child(card_p)
        var h := HBoxContainer.new()
        card_p.add_child(h)
        var info := VBoxContainer.new()
        info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        h.add_child(info)
        var pips := ""
        for i in u.costs.size():
            pips += "#" if i < l else "-"
        info.add_child(_lbl("%s   [%s]" % [u.name, pips], 19, Color(1, 0.92, 0.75), 0))
        var dl := _lbl(u.desc, 15, Color(0.78, 0.78, 0.82), 0)
        dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        dl.custom_minimum_size = Vector2(270, 0)
        info.add_child(dl)
        var id: String = u.id
        var b := _btn("MAX" if maxed else "Buy %d" % int(u.costs[l]), func(): _buy(id, sc), 18)
        b.custom_minimum_size = Vector2(120, 44)
        b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
        b.disabled = maxed or int(main.save.echoes) < int(u.costs[mini(l, u.costs.size() - 1)])
        h.add_child(b)
    var bh := HBoxContainer.new()
    bh.add_theme_constant_override("separation", 12)
    v.add_child(bh)
    var jb := _btn("Journal", func(): show_journal(func(): show_shop()), 22)
    bh.add_child(jb)
    var wb := _btn("Wake up  -  Loop %d" % int(main.save.loop), func(): main.wake(), 26)
    wb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    bh.add_child(wb)
    sc.set_deferred("scroll_vertical", shop_scroll)
    await get_tree().process_frame
    if is_instance_valid(wb):
        wb.grab_focus()

func _buy(id: String, sc: ScrollContainer) -> void:
    shop_scroll = sc.scroll_vertical
    if main.buy(id):
        show_shop()
