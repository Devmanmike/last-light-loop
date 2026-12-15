extends RefCounted
## Static game data for Last Light Loop: upgrades, endings, clues, people, places and shards.

const DAY_END := 18.0

const UPGRADES := [
    {"id": "sprint", "name": "Fleet Feet", "desc": "Sprint faster.", "costs": [60, 140, 260]},
    {"id": "meter", "name": "Bigger Battery", "desc": "+35 max time meter per level.", "costs": [70, 160, 300]},
    {"id": "regen", "name": "Quick Charge", "desc": "The time meter refills faster.", "costs": [60, 150, 280]},
    {"id": "rewind", "name": "Long Rewind", "desc": "Rewind 5s, then 8s, then 11s.", "costs": [90, 200]},
    {"id": "slowmo", "name": "Thrifty Slow-mo", "desc": "Slow-mo drains 30% less per level.", "costs": [80, 180]},
    {"id": "skip", "name": "Second Wind", "desc": "Skipping an hour costs less meter.", "costs": [90, 190]},
    {"id": "pockets", "name": "Deep Pockets", "desc": "Carry one more errand item per level.", "costs": [50, 150]},
    {"id": "bike", "name": "Old Bicycle", "desc": "Start every loop with a bike. Press F to ride.", "costs": [150]},
    {"id": "map", "name": "Town Map", "desc": "A minimap with people on it. Level 2 also shows Echo Shards.", "costs": [60, 140]},
    {"id": "compass", "name": "Hunch Compass", "desc": "An arrow points at your current objective.", "costs": [100]},
    {"id": "lockpick", "name": "Lockpick Set", "desc": "Open locked doors and drawers without a key.", "costs": [220]},
    {"id": "early", "name": "Early Bird", "desc": "Wake up at 6:30, then 6:00 AM.", "costs": [80, 180]},
    {"id": "jump", "name": "Spring Shoes", "desc": "Jump higher. Some shards need these.", "costs": [70, 160]},
    {"id": "mult", "name": "Echo Amplifier", "desc": "+25% Echoes from everything, per level.", "costs": [120, 260, 450]},
]

const ENDINGS := [
    {"id": "stop", "title": "Stop the Launch", "hint": "Get the keycard, learn the code, reach the silo control room.",
        "text": "You punch in the abort sequence. Deep under the silo, something sighs and goes quiet. At 6:00 PM the sun simply sets, and nobody in Halden Falls ever learns how close it came."},
    {"id": "bunker", "title": "Bunker Escape", "hint": "Someone in town deserves to live. Find a shelter and bring her.",
        "text": "The hatch seals with a hiss. Dr. Ivy Lane counts down with you. The ground shakes, the lights flicker, then there is only the hum of the air filters. You made it out of the day together."},
    {"id": "expose", "title": "Expose the Conspirator", "hint": "Three pieces of evidence and someone with a badge who trusts you.",
        "text": "Sheriff Kay reads the letter twice, listens to the call, flips through the ledger and reaches for her radio. Mayor Dell is in cuffs by four. The silo crew stands down."},
    {"id": "dark", "title": "Be the Light", "hint": "Some keys should never be turned.",
        "text": "You turn the key, just to see. The flash comes early today, and for once you know exactly why."},
    {"id": "fishing", "title": "Gone Fishing", "hint": "Old Walt doesn't want to be alone at the end.",
        "text": "You sit at the end of the pier with Walt. He hands you a rod and doesn't ask questions. When the light comes, it's almost beautiful."},
]

const CLUE_ORDER := ["nuke", "keycard_loc", "drawer_key", "silo_code", "bunker_code", "ivy_bunker",
    "radio_backdoor", "ev_letter", "ev_call", "ev_ledger", "dell_schedule", "walt_tip", "fire", "leak", "spark"]

const CLUES := {
    "nuke": {"cat": "The Launch", "title": "6:00 PM", "text": "At 6:00 PM a missile leaves the silo north of town and something goes very wrong. Then the day starts over."},
    "keycard_loc": {"cat": "The Launch", "title": "The keycard", "text": "Guard Moss: only the launch keycard opens the silo gate, and Mayor Dell keeps it in his desk at Town Hall."},
    "drawer_key": {"cat": "The Launch", "title": "Dell's drawer key", "text": "Dell hides his desk key under the flowerpot by the Town Hall door. Town Hall is open 7 AM to 1 PM."},
    "silo_code": {"cat": "The Launch", "title": "Control room code: 2718", "text": "Overheard Dell on the phone at the radio station: the silo control room code is 2-7-1-8."},
    "dell_schedule": {"cat": "People", "title": "Mayor Dell's day", "text": "Office until noon, lunch at the diner, radio station 2-4 PM, then the silo gate."},
    "bunker_code": {"cat": "Escape", "title": "Shelter code: 4051", "text": "Hank's granddad built a fallout shelter east of town, at the end of the clinic road. Hatch code 4-0-5-1."},
    "ivy_bunker": {"cat": "Escape", "title": "Dr. Ivy Lane", "text": "Ivy senses something is wrong. She'd follow you if you knew a real shelter."},
    "walt_tip": {"cat": "People", "title": "Old Walt", "text": "Walt fishes off the pier all day. After 5 PM he'd like some company."},
    "radio_backdoor": {"cat": "Evidence", "title": "Radio back room", "text": "Pip saw Dell tape a key inside the radio station mailbox. It opens the back room on the east side."},
    "ev_letter": {"cat": "Evidence", "title": "Evidence: the letter", "text": "'Dell - the test proceeds at six. The town won't feel a thing. - V.' Found in Dell's desk."},
    "ev_call": {"cat": "Evidence", "title": "Evidence: the phone call", "text": "You recorded Dell on the phone confirming the launch and the override code."},
    "ev_ledger": {"cat": "Evidence", "title": "Evidence: the ledger", "text": "A payment ledger in the radio back room: Dell has been paid to keep the silo quiet."},
    "fire": {"cat": "Town", "title": "10 AM: diner fire", "text": "The diner's grill catches fire at 10 AM. You have one hour to put it out."},
    "leak": {"cat": "Town", "title": "1 PM: gas leak", "text": "A valve bursts at the gas station (far west) at 1 PM."},
    "spark": {"cat": "Town", "title": "4 PM: sparking transformer", "text": "The transformer in the town square shorts out at 4 PM."},
}

## Each spot: p = where the person stands, door = point on a road they walk to first (optional), via = extra waypoints.
const SPOTS := {
    "diner": {"p": Vector3(-34.5, 0, 1.5)},
    "diner_b": {"p": Vector3(-34.0, 0, -2.5)},
    "diner_c": {"p": Vector3(-33.5, 0, 4.5)},
    "diner_d": {"p": Vector3(-33.0, 0, 7.5)},
    "market": {"p": Vector3(-8.0, 0, 7.4)},
    "square_n": {"p": Vector3(4.0, 0, -8.0)},
    "square_s": {"p": Vector3(-3.0, 0, 10.0)},
    "fountain": {"p": Vector3(4.2, 0, 3.0)},
    "store": {"p": Vector3(1.5, 0, 37.0)},
    "townhall_front": {"p": Vector3(-36.5, 0, -34.2)},
    "townhall_in": {"p": Vector3(-38.0, 0, -43.0), "door": Vector3(-40, 0, -20), "via": [Vector3(-40, 0, -33.5)]},
    "police": {"p": Vector3(2.0, 0, -35.8)},
    "radio": {"p": Vector3(43.0, 0, -34.8)},
    "silo_gate": {"p": Vector3(22.5, 0, -67.0)},
    "silo_gate2": {"p": Vector3(17.0, 0, -69.5)},
    "clinic": {"p": Vector3(35.0, 0, -1.5)},
    "park_bench": {"p": Vector3(32.0, 0, 33.2)},
    "park_play": {"p": Vector3(40.0, 0, 34.0)},
    "pier": {"p": Vector3(1.0, 0.3, 91.0), "door": Vector3(0, 0, 60), "via": [Vector3(0, 0, 73.5), Vector3(0, 0.3, 75.0)]},
}

const NPCS := [
    {"id": "rosa", "name": "Rosa", "role": "diner cook", "color": Color(0.85, 0.3, 0.35), "skin": Color(0.78, 0.58, 0.45),
        "sched": [[0, 11, "diner"], [11, 13, "market"], [13, 24, "diner"]]},
    {"id": "hank", "name": "Hank", "role": "store owner", "color": Color(0.3, 0.55, 0.3), "skin": Color(0.9, 0.75, 0.62),
        "sched": [[0, 12, "store"], [12, 13, "diner_b"], [13, 24, "store"]]},
    {"id": "dell", "name": "Mayor Dell", "role": "mayor", "color": Color(0.2, 0.2, 0.28), "skin": Color(0.92, 0.78, 0.68),
        "sched": [[0, 8, "townhall_front"], [8, 12, "townhall_in"], [12, 13, "diner_c"], [13, 14, "square_n"], [14, 16, "radio"], [16, 24, "silo_gate"]]},
    {"id": "kay", "name": "Sheriff Kay", "role": "sheriff", "color": Color(0.55, 0.45, 0.25), "skin": Color(0.55, 0.38, 0.28),
        "sched": [[0, 10, "police"], [10, 14, "square_s"], [14, 24, "police"]]},
    {"id": "ivy", "name": "Dr. Ivy Lane", "role": "scientist", "color": Color(0.9, 0.9, 0.95), "skin": Color(0.95, 0.82, 0.7),
        "sched": [[0, 12, "clinic"], [12, 14, "park_bench"], [14, 24, "clinic"]]},
    {"id": "pip", "name": "Pip", "role": "kid", "color": Color(0.95, 0.65, 0.15), "skin": Color(0.85, 0.65, 0.5), "scale": 0.7,
        "sched": [[0, 9, "fountain"], [9, 11, "park_play"], [11, 14, "fountain"], [14, 16, "park_play"], [16, 24, "fountain"]]},
    {"id": "moss", "name": "Guard Moss", "role": "silo guard", "color": Color(0.32, 0.38, 0.25), "skin": Color(0.7, 0.52, 0.4),
        "sched": [[0, 12, "silo_gate2"], [12, 13, "diner_d"], [13, 24, "silo_gate2"]]},
    {"id": "walt", "name": "Old Walt", "role": "fisherman", "color": Color(0.35, 0.45, 0.6), "skin": Color(0.88, 0.72, 0.6),
        "sched": [[0, 24, "pier"]]},
]

const ERRANDS := {
    "eggs": {"npc": "rosa", "item": "egg crate", "reward": 25},
    "cat": {"npc": "hank", "item": "Biscuit the cat", "reward": 30},
    "ball": {"npc": "pip", "item": "Pip's ball", "reward": 20},
    "badge": {"npc": "kay", "item": "the Sheriff's badge", "reward": 25},
    "bait": {"npc": "walt", "item": "bait box", "reward": 15},
}

const DISASTERS := {
    "fire": {"hour": 10.0, "pos": Vector3(-34.6, 0, 5.2), "label": "Smother the grill fire", "warn": "Smoke! The diner grill is on fire (west of the square)!"},
    "leak": {"hour": 13.0, "pos": Vector3(-69.5, 0, 6.0), "label": "Close the gas valve", "warn": "You smell gas... a valve burst at the gas station (far west)!"},
    "spark": {"hour": 16.0, "pos": Vector3(11.0, 0, 11.0), "label": "Flip the breaker", "warn": "Sparks! The transformer in the square is shorting out!"},
}

const CAT_SPOTS := [Vector3(47, 0, 50), Vector3(-4, 0, -53), Vector3(-80, 0, 18), Vector3(-52, 0, 52)]

const SHARDS := [
    Vector3(0, 2.6, 0), Vector3(13.5, 1.2, -13.5), Vector3(-44, 6.6, 0), Vector3(2.0, 1.2, 88),
    Vector3(0, 1.2, -53), Vector3(46, 1.2, 46), Vector3(-75, 5.5, 8), Vector3(47, 1.2, -51.5),
    Vector3(47, 1.2, -69.5), Vector3(86, 4.6, 20), Vector3(-52, 1.2, 46), Vector3(0, 5.9, 45),
]
