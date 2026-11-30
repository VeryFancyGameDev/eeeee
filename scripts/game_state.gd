extends Node
## Global game state: stats, souls, quests, story flags, save/load.

signal souls_changed
signal stats_changed
signal quest_changed(id: String)
signal toast(text: String)
signal gate_unlocked
signal ending_chosen(which: String)

const Story = preload("res://scripts/story.gd")
const SAVE_PATH := "user://ashen_save.json"

const WEAPONS := [
	{"name": "Hollow Longsword", "node": "1H_Sword", "shield": true, "dmg": 24.0, "stam": 15.0, "reach": 2.3, "poise": 1.0,
	 "light": ["1H_Melee_Attack_Slice_Diagonal", "1H_Melee_Attack_Slice_Horizontal", "1H_Melee_Attack_Chop"],
	 "heavy": "1H_Melee_Attack_Stab", "heavy_mult": 1.9, "speed": 1.25},
	{"name": "Ashen Greatsword", "node": "2H_Sword", "shield": false, "dmg": 40.0, "stam": 24.0, "reach": 2.9, "poise": 2.0,
	 "light": ["2H_Melee_Attack_Slice", "2H_Melee_Attack_Chop"],
	 "heavy": "2H_Melee_Attack_Spin", "heavy_mult": 1.7, "speed": 1.05},
]

var souls: int = 0
var level: int = 1
var estus_max: int = 3
var estus: int = 3
var weapon_level: int = 0
var weapon_idx: int = 0
var bonfire: String = "village"
var flags: Dictionary = {}
var quests: Dictionary = {}
var cleanse_kills: int = 0
var stain: Dictionary = {}   # {"souls": int, "pos": [x, y, z]}
var in_dialogue: bool = false
var ending: String = ""

func new_game() -> void:
	souls = 0
	level = 1
	estus_max = 3
	estus = 3
	weapon_level = 0
	weapon_idx = 0
	bonfire = "village"
	flags = {}
	quests = {"flame": {"stage": 0, "done": false}}
	cleanse_kills = 0
	stain = {}
	ending = ""
	in_dialogue = false

# ---- derived stats ---------------------------------------------------------
func max_hp() -> float:
	return 100.0 + (level - 1) * 14.0

func max_stamina() -> float:
	return 100.0 + (level - 1) * 3.0

func damage_mult() -> float:
	return 1.0 + (level - 1) * 0.05 + weapon_level * 0.15

func level_cost() -> int:
	return int(70.0 * pow(float(level), 1.35))

func upgrade_cost() -> int:
	return 150 + weapon_level * 150

func weapon() -> Dictionary:
	return WEAPONS[weapon_idx]

func text_vars() -> Dictionary:
	return {
		"upgrade_cost": upgrade_cost(),
		"level_cost": level_cost(),
		"level": level,
		"kills": cleanse_kills,
		"weapon": weapon()["name"],
		"souls": souls,
	}

# ---- souls -----------------------------------------------------------------
func add_souls(n: int) -> void:
	souls = maxi(0, souls + n)
	souls_changed.emit()

func level_up() -> bool:
	var cost: int = level_cost()
	if souls < cost:
		return false
	souls -= cost
	level += 1
	souls_changed.emit()
	stats_changed.emit()
	return true

# ---- flags -----------------------------------------------------------------
func flag(name: String) -> bool:
	return flags.get(name, false)

func set_flag(name: String, value: bool = true) -> void:
	flags[name] = value

# ---- quests ----------------------------------------------------------------
func quest_started(id: String) -> bool:
	return quests.has(id)

func quest_stage(id: String) -> int:
	return quests[id]["stage"] if quests.has(id) else -1

func quest_done(id: String) -> bool:
	return quests.has(id) and quests[id]["done"]

func quest_start(id: String) -> void:
	if quests.has(id):
		return
	quests[id] = {"stage": 0, "done": false}
	toast.emit("Quest started: " + Story.QUESTS[id]["title"])
	quest_changed.emit(id)

func quest_set_stage(id: String, stage: int) -> void:
	if not quests.has(id):
		quests[id] = {"stage": 0, "done": false}
	if stage <= quests[id]["stage"]:
		return
	quests[id]["stage"] = stage
	toast.emit("Quest updated: " + Story.QUESTS[id]["title"])
	quest_changed.emit(id)

func quest_finish(id: String) -> void:
	if not quests.has(id):
		quests[id] = {"stage": 0, "done": false}
	quests[id]["done"] = true
	toast.emit("Quest complete: " + Story.QUESTS[id]["title"])
	quest_changed.emit(id)

func objective(id: String) -> String:
	if not quests.has(id):
		return ""
	var q: Dictionary = quests[id]
	if q["done"]:
		return "Completed."
	var stages: Array = Story.QUESTS[id]["stages"]
	var idx: int = clampi(q["stage"], 0, stages.size() - 1)
	return String(stages[idx]).format(text_vars())

func on_enemy_killed(is_boss: bool) -> void:
	if is_boss:
		set_flag("boss_dead")
		return
	if quest_started("cleanse") and quest_stage("cleanse") == 0:
		cleanse_kills += 1
		if cleanse_kills >= 6:
			quest_set_stage("cleanse", 1)
		else:
			quest_changed.emit("cleanse")

# ---- dialogue commands / conditions ---------------------------------------
func check(cond: String) -> bool:
	if cond == "":
		return true
	if cond.begins_with("!"):
		return not check(cond.substr(1))
	if cond.begins_with("flag:"):
		return flag(cond.substr(5))
	if cond.begins_with("done:"):
		return quest_done(cond.substr(5))
	if cond.begins_with("quest:"):
		var parts: PackedStringArray = cond.substr(6).split(">=")
		if parts.size() == 2:
			return quest_stage(parts[0]) >= int(parts[1])
		return quest_started(parts[0])
	if cond == "souls>=upgrade":
		return souls >= upgrade_cost()
	if cond == "souls>=level":
		return souls >= level_cost()
	if cond.begins_with("souls>="):
		return souls >= int(cond.substr(7))
	push_warning("Unknown condition: " + cond)
	return false

func run(cmd: String) -> void:
	var p: PackedStringArray = cmd.split(":")
	match p[0]:
		"flag":
			set_flag(p[1])
		"unflag":
			set_flag(p[1], false)
		"quest":
			match p[2]:
				"start": quest_start(p[1])
				"stage": quest_set_stage(p[1], int(p[3]))
				"done": quest_finish(p[1])
		"souls":
			add_souls(int(p[1]))
		"estus":
			estus_max += int(p[1])
			estus = estus_max
			stats_changed.emit()
		"weapon":
			var cost: int = upgrade_cost()
			add_souls(-cost)
			weapon_level += 1
			stats_changed.emit()
			toast.emit("%s +%d" % [weapon()["name"], weapon_level])
		"unlock_gate":
			set_flag("gate_open")
			gate_unlocked.emit()
		"ending":
			ending = p[1]
			set_flag("ending_" + p[1])
			ending_chosen.emit(p[1])
		"toast":
			toast.emit(p[1])
		_:
			push_warning("Unknown command: " + cmd)

# ---- save / load -----------------------------------------------------------
func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

func save_game() -> void:
	var data := {
		"souls": souls, "level": level, "estus_max": estus_max, "estus": estus,
		"weapon_level": weapon_level, "weapon_idx": weapon_idx, "bonfire": bonfire,
		"flags": flags, "quests": quests, "cleanse_kills": cleanse_kills, "stain": stain, "ending": ending,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))

func load_game() -> bool:
	if not has_save():
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return false
	new_game()
	souls = int(data.get("souls", 0))
	level = int(data.get("level", 1))
	estus_max = int(data.get("estus_max", 3))
	estus = estus_max
	weapon_level = int(data.get("weapon_level", 0))
	weapon_idx = int(data.get("weapon_idx", 0))
	bonfire = str(data.get("bonfire", "village"))
	flags = data.get("flags", {})
	var q: Dictionary = data.get("quests", {})
	quests = {}
	for k in q:
		quests[k] = {"stage": int(q[k]["stage"]), "done": bool(q[k]["done"])}
	cleanse_kills = int(data.get("cleanse_kills", 0))
	stain = data.get("stain", {})
	ending = str(data.get("ending", ""))
	return true
