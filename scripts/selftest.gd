extends Node
## Headless self-test: plays through every ending's clue chain by calling game functions directly.
## Run: godot --headless --path . -- selftest=1 fresh=1 nosave=1 debug=1

var m
var fails := 0

func check(cond: bool, what: String) -> void:
    print(("  ok   " if cond else "  FAIL ") + what)
    if not cond:
        fails += 1

func frames(n: int = 3) -> void:
    for i in n:
        await get_tree().process_frame

func run(main) -> void:
    m = main
    await frames(5)
    var meshes: int = m.find_children("*", "MeshInstance3D", true, false).size()
    var labels: int = m.find_children("*", "Label3D", true, false).size()
    print("[selftest] mesh instances=", meshes, " label3d=", labels, " lights=", m.find_children("*", "OmniLight3D", true, false).size())
    m.start_game(true)
    await frames()
    print("[selftest] Stop the Launch chain")
    m.talk("rosa")
    check(m.errands.eggs == "active", "Rosa gives the eggs errand")
    m.pick("eggs")
    check(m.carrying.has("eggs"), "picked up eggs")
    m.pick("bait")
    check(not m.carrying.has("bait"), "pockets full blocks a 2nd item")
    m.talk("rosa")
    check(m.errands.eggs == "done" and m.knows("drawer_key"), "eggs delivered, drawer_key clue learned")
    m.talk("moss")
    check(m.knows("keycard_loc"), "Moss tells where the keycard is")
    m._do_interact("drawer")
    check(m.keycard and m.knows("ev_letter"), "drawer gives keycard + letter evidence")
    m.clock = 14.5
    m.last_hour = 14
    for n in m.npcs.values():
        n.refresh(true)
    m.player.reset_to(m.npcs.dell.position + Vector3(2, 0, 0), 0.0)
    await frames(4)
    check(m.knows("silo_code") and m.knows("ev_call"), "overheard Dell at the radio station")
    m._do_interact("gate")
    check(m.door_open.gate, "keycard opens the silo gate")
    m._do_interact("keypad")
    check(m.door_open.control, "code opens the control room")
    m._do_interact("abort")
    check(m.phase == "ending" and m.save.endings.has("stop"), "Stop the Launch ending")
    m.go_shop()
    check(m.buy("map"), "buy Town Map")
    m.wake()
    await frames()
    check(not m.keycard and not m.door_open.gate and m.errands.eggs == "", "loop reset items/doors/errands")
    check(m.knows("silo_code"), "clues persist")

    print("[selftest] Bunker Escape chain")
    m.talk("hank")
    m.pick("cat")
    m.talk("hank")
    check(m.knows("bunker_code"), "cat returned, bunker code learned")
    m.talk("ivy")
    check(m.ivy_follow, "Ivy follows")
    m._do_interact("bunker_pad")
    check(m.door_open.bunker, "shelter hatch opens")
    m.player.reset_to(Vector3(86, 0.2, 20), 0.0)
    m.npcs.ivy.position = Vector3(85, 0, 20)
    await frames()
    m._do_interact("lever")
    check(m.save.endings.has("bunker"), "Bunker Escape ending")
    m.go_shop()
    m.wake()
    await frames()

    print("[selftest] Expose chain")
    m.talk("pip")
    m.pick("ball")
    m.talk("pip")
    check(m.knows("radio_backdoor"), "Pip's tip")
    m.clock = 9.0
    for n in m.npcs.values():
        n.refresh(true)
    m.player.reset_to(Vector3(47, 0.2, -42), 0.0)
    m._do_interact("radio_back")
    check(m.knows("ev_ledger"), "ledger evidence")
    m.talk("kay")
    check(m.phase == "play", "Sheriff doesn't trust you yet")
    m.pick("badge")
    m.talk("kay")
    check(m.badge_trust, "badge returned -> trust")
    m.talk("kay")
    check(m.save.endings.has("expose"), "Expose the Conspirator ending")
    m.go_shop()
    m.wake()
    await frames()

    print("[selftest] Gone Fishing")
    m.clock = 17.6
    m.last_hour = 17
    m.talk("walt")
    check(m.sitting, "sitting with Walt")
    var t := 0
    while m.phase != "ending" and t < 3000:
        await frames(1)
        t += 1
    check(m.save.endings.has("fishing"), "Gone Fishing ending at the blast")
    m.go_shop()
    m.wake()
    await frames()

    print("[selftest] Dark ending")
    m._do_interact("launch")
    check(m.phase == "play" and m.launch_confirm > 0.0, "launch asks for confirmation")
    m._do_interact("launch")
    check(m.phase == "nuke", "turning the key triggers the blast")
    t = 0
    while m.phase != "ending" and t < 3000:
        await frames(1)
        t += 1
    check(m.save.endings.has("dark"), "Be the Light ending")
    m.go_shop()
    m.wake()
    await frames()

    print("[selftest] Powers + day end")
    m.meter = 100.0
    var c0: float = m.clock
    m.try_skip()
    check(m.clock == floor(c0) + 1.0 and m.meter < 100.0, "skip hour")
    m.set_slowmo(true)
    check(Engine.time_scale < 0.5, "slow-mo on")
    m.set_slowmo(false)
    m.meter = 100.0
    await get_tree().create_timer(1.2).timeout
    m.try_rewind()
    check(m.rewinding, "rewind starts")
    while m.rewinding:
        await frames(1)
    m.clock = 17.999
    t = 0
    while m.phase != "summary" and t < 3000:
        await frames(1)
        t += 1
    check(m.phase == "summary", "day end -> nuke -> loop summary")
    check(m.save.endings.size() == 5, "all 5 endings recorded")
    print("[selftest] done, fails=", fails, " echoes=", m.save.echoes, " loop=", m.save.loop)
    get_tree().quit(1 if fails > 0 else 0)
