extends RefCounted
## Broadcast-only derived narrative telemetry, competitor identities, momentum,
## tension curves, live process status, and post-match summary.
##
## Strictly isolated to the Broadcast perspective: Agent A never instantiates
## or queries this class. Every query is a pure function of `index` and reads
## only recorded frames at or before `index` (zero future leakage, zero
## fabricated tactical events).

const TEAM_PALETTES: Array[Dictionary] = [
	{
		"primary": Color("#38c9ff"),
		"bright": Color("#8ce6ff"),
		"territory": Color("#1c6e9e"),
		"glow": Color("#1492d6"),
		"dark": Color("#0b2236"),
	},
	{
		"primary": Color("#ff9a36"),
		"bright": Color("#ffd08a"),
		"territory": Color("#a85518"),
		"glow": Color("#e87a1c"),
		"dark": Color("#361d0a"),
	},
	{
		"primary": Color("#c18bff"),
		"bright": Color("#e4ccff"),
		"territory": Color("#6d46a8"),
		"glow": Color("#9f68eb"),
		"dark": Color("#221238"),
	},
	{
		"primary": Color("#5be37d"),
		"bright": Color("#a8f5bb"),
		"territory": Color("#2a8042"),
		"glow": Color("#3ec462"),
		"dark": Color("#0e2b17"),
	},
]

const COLOR_GOLD := Color("#ffd166")
const COLOR_CRIMSON := Color("#ff4655")
const COLOR_RECOVERY := Color("#7bf2c3")
const COLOR_NEUTRAL := Color("#8ea2bd")

var _model  # BroadcastModel
var _effects  # BroadcastEffects
var profiles: Array = []
var spawn_distance := -1
var spawn_banner := ""
var close_spawn := false

# Per-tick-end series (indexed by tick 0..max_tick), queried strictly <= current tick.
var tick_owned: Array = []  # tick -> PackedInt32Array
var tick_core: Array = []  # tick -> PackedInt32Array
var tick_momentum := PackedFloat32Array()
var tick_tension := PackedFloat32Array()
var tick_peak_owned: Array = []  # tick -> PackedInt32Array (running max up to tick)

# All turning points enriched with chip labels, sorted by frame index.
var _story_points: Array = []
var _story_frames := PackedInt32Array()

# Precomputed cumulative milestone event frames per entrant for fast factual stats.
var _first_deploy_frame := -1
var _first_contact_frame := -1
var _first_core_find_frame := -1


func _init(model, effects) -> void:
	_model = model
	_effects = effects
	_build_profiles()
	_build_series()
	_build_story_points()


static func format_callsign(raw_name: String) -> String:
	var parts: PackedStringArray = []
	var version_rx := RegEx.create_from_string("^V\\d+$")
	for token in raw_name.replace("-", "_").replace(" ", "_").split("_", false):
		var up := token.to_upper()
		if parts.is_empty() and (up == "SPECTATOR" or version_rx.search(up) != null):
			continue
		parts.append(up)
	return " ".join(parts) if not parts.is_empty() else raw_name.to_upper()


static func process_role(process_name: String) -> String:
	var low := process_name.to_lower()
	if low.contains("seek") or low.contains("sonar") or low.contains("scout") or low.contains("hunt") or low.contains("probe") or low.contains("recon"):
		return "recon"
	if low.contains("strik") or low.contains("raid") or low.contains("attack") or low.contains("blade") or low.contains("lance"):
		return "striker"
	if low.contains("ward") or low.contains("keep") or low.contains("guard") or low.contains("defend") or low.contains("shield"):
		return "warden"
	return "unit"


static func circular_distance(a: float, b: float, arena: int) -> float:
	var d := fposmod(a - b, float(arena))
	return minf(d, float(arena) - d)


func _build_profiles() -> void:
	profiles.clear()
	var arena: int = _model.arena_size
	for e in _model.entrants.size():
		var entrant: Dictionary = _model.entrants[e]
		var palette: Dictionary = TEAM_PALETTES[e % TEAM_PALETTES.size()]
		var core: Array = entrant["core"]
		var base := int(core[0]) if not core.is_empty() else 0
		var center := fposmod(float(base) + float(core.size()) * 0.5, float(arena))
		var raw_name := String(entrant["name"])
		profiles.append({
			"index": e,
			"id": String(entrant["id"]),
			"raw_name": raw_name,
			"display_name": format_callsign(raw_name),
			"palette": palette,
			"core_base": base,
			"core_size": core.size(),
			"core_center": center,
			"core_cells": core,
		})
	if profiles.size() >= 2:
		spawn_distance = int(round(circular_distance(float(profiles[0]["core_center"]), float(profiles[1]["core_center"]), arena)))
		close_spawn = spawn_distance <= 120
		if close_spawn:
			spawn_banner = "CLOSE SPAWN  •  %d CELLS APART" % spawn_distance
		elif spawn_distance >= 210:
			spawn_banner = "OPPOSITE ARCS  •  %d CELLS APART" % spawn_distance
		else:
			spawn_banner = "SPAWN SEPARATION  •  %d CELLS" % spawn_distance
	else:
		spawn_distance = -1
		close_spawn = false
		spawn_banner = ""


func _build_series() -> void:
	var max_t: int = _model.max_tick
	var e_count: int = _model.entrants.size()
	tick_owned.resize(max_t + 1)
	tick_core.resize(max_t + 1)
	tick_peak_owned.resize(max_t + 1)
	tick_momentum.resize(max_t + 1)
	tick_tension.resize(max_t + 1)
	var running_peak := PackedInt32Array()
	running_peak.resize(e_count)
	running_peak.fill(0)
	var frames: Array = _model.frames
	var arena: int = _model.arena_size
	var owners := PackedInt32Array()
	owners.resize(arena)
	owners.fill(-1)
	var owned_counts := PackedInt32Array()
	owned_counts.resize(e_count)
	owned_counts.fill(0)
	var core_of := PackedInt32Array()
	core_of.resize(arena)
	core_of.fill(-1)
	var core_counts := PackedInt32Array()
	core_counts.resize(e_count)
	core_counts.fill(0)
	for e in e_count:
		for cell in _model.entrants[e]["core"]:
			core_of[int(cell)] = e
	var seen_contact := false
	var seen_core_find := false
	for i in frames.size():
		var frame: Dictionary = frames[i]
		if i == 0:
			var full: Array = frame["owners"]
			for cell in arena:
				var code: int = _model.owner_code(full[cell])
				owners[cell] = code
				if code >= 0 and code < e_count:
					owned_counts[code] += 1
					if core_of[cell] == code:
						core_counts[code] += 1
		else:
			for change in frame.get("owner_changes", []):
				var cell := int(change[0])
				var old_code := owners[cell]
				var new_code: int = _model.owner_code(change[1])
				if old_code == new_code:
					continue
				if old_code >= 0 and old_code < e_count:
					owned_counts[old_code] -= 1
					if core_of[cell] == old_code:
						core_counts[old_code] -= 1
				owners[cell] = new_code
				if new_code >= 0 and new_code < e_count:
					owned_counts[new_code] += 1
					if core_of[cell] == new_code:
						core_counts[new_code] += 1
		var phase := int(frame["p"])
		if phase == 0 and frame["sensed"] != null and not (frame["sensed"] as Array).is_empty():
			seen_contact = true
		elif phase == 2:
			var t := int(frame["t"])
			for e in e_count:
				running_peak[e] = maxi(running_peak[e], owned_counts[e])
			tick_owned[t] = owned_counts.duplicate()
			tick_core[t] = core_counts.duplicate()
			tick_peak_owned[t] = running_peak.duplicate()
			var dis_counts := PackedInt32Array()
			dis_counts.resize(e_count)
			dis_counts.fill(0)
			for pair in frame["disrupted"]:
				var de := int(_model.entrant_index.get(String(pair[0]), -1))
				if de >= 0:
					dis_counts[de] += 1
			tick_momentum[t] = _compute_momentum(core_counts, owned_counts, dis_counts)
			var t_val := _compute_tension(core_counts, dis_counts, seen_contact, seen_core_find, (frame["alive"] as Array).size() < e_count)
			tick_tension[t] = t_val


func _build_story_points() -> void:
	_story_points.clear()
	_story_frames.clear()
	var all_tps: Array = _effects.turning_points(_model.frame_count() - 1, 100000)
	all_tps.reverse()
	for tp in all_tps:
		var kind := String(tp["kind"])
		var e := int(tp["entrant"])
		var t := int(tp["t"])
		var fi := int(tp["i"])
		var accent := COLOR_NEUTRAL
		if e >= 0 and e < profiles.size():
			accent = profiles[e]["palette"]["primary"]
		if kind == "deployment" and _first_deploy_frame < 0:
			_first_deploy_frame = fi
		elif (kind == "first_contact" or kind == "reacquire") and _first_contact_frame < 0:
			_first_contact_frame = fi
		elif kind == "read_enemy_core" and _first_core_find_frame < 0:
			_first_core_find_frame = fi
		var short_tag := _short_chip_label(tp)
		var feed_txt := _compact_feed_text(tp, profiles)
		match kind:
			"read_enemy_core":
				accent = COLOR_GOLD
			"core_critical", "elimination", "read_own_core_damaged":
				accent = COLOR_CRIMSON
			"core_recovery":
				accent = COLOR_RECOVERY
		_story_points.append({
			"i": fi,
			"t": t,
			"entrant": e,
			"actor": String(tp["actor"]),
			"kind": kind,
			"prio": _callout_priority(kind),
			"label": short_tag,
			"feed": feed_txt,
			"text": String(tp["text"]),
			"accent": accent,
		})
		_story_frames.append(fi)


static func _compact_feed_text(tp: Dictionary, profs: Array) -> String:
	var txt := String(tp["text"])
	var kind := String(tp["kind"])
	if kind == "elimination":
		var e := int(tp["entrant"])
		var cname := String(profs[e]["display_name"]) if e >= 0 and e < profs.size() else String(tp["actor"])
		return "t%d %s %s eliminated (0/8)" % [int(tp["t"]), tp["actor"], cname]
	txt = txt.replace("SENSE delivered: ", "SENSE: ")
	txt = txt.replace("own core cell held by ", "own core held by ")
	txt = txt.replace("first contact at ", "contact @")
	txt = txt.replace("reacquired at ", "lock @")
	txt = txt.replace(": deploys from core", " deploys")
	txt = txt.replace("core damaged ", "core ")
	txt = txt.replace("core critical ", "CRITICAL ")
	txt = txt.replace("core recovered ", "recovered ")
	return txt


static func _short_chip_label(tp: Dictionary) -> String:
	var t := int(tp["t"])
	var actor := String(tp["actor"])
	match String(tp["kind"]):
		"deployment":
			return "t%d %s Deploy" % [t, actor]
		"first_contact":
			return "t%d %s Contact" % [t, actor]
		"reacquire":
			return "t%d %s Lock" % [t, actor]
		"read_enemy_core":
			return "t%d %s Core Found" % [t, actor]
		"read_enemy_cell":
			return "t%d %s Probe" % [t, actor]
		"read_own_core_damaged":
			return "t%d %s Breach Read" % [t, actor]
		"core_damage":
			return "t%d %s Breach" % [t, actor]
		"core_critical":
			return "t%d Critical" % t
		"core_recovery":
			return "t%d %s Recovery" % [t, actor]
		"disruption":
			return "t%d %s Disrupted" % [t, actor]
		"elimination":
			return "t%d %s KO" % [t, actor]
	return "t%d %s" % [t, actor]


func _compute_momentum(core_counts: PackedInt32Array, owned_counts: PackedInt32Array, dis_counts: PackedInt32Array) -> float:
	if core_counts.size() < 2:
		return 0.0
	var c_size_a := maxf(1.0, float(profiles[0]["core_size"]))
	var c_size_b := maxf(1.0, float(profiles[1]["core_size"]))
	var core_diff := (float(core_counts[0]) / c_size_a) - (float(core_counts[1]) / c_size_b)
	var total_own := float(owned_counts[0] + owned_counts[1])
	var own_diff := float(owned_counts[0] - owned_counts[1]) / maxf(16.0, total_own)
	var dis_diff := clampf(float(dis_counts[1] - dis_counts[0]) * 0.5, -1.0, 1.0)
	return clampf(core_diff * 0.68 + own_diff * 0.22 + dis_diff * 0.10, -1.0, 1.0)


func _compute_tension(core_counts: PackedInt32Array, dis_counts: PackedInt32Array, has_contact: bool, has_core_find: bool, has_elim: bool) -> float:
	if has_elim:
		return 1.0
	var min_core_ratio := 1.0
	var damaged_cores := 0
	for e in mini(core_counts.size(), profiles.size()):
		var c_size := maxf(1.0, float(profiles[e]["core_size"]))
		var ratio := float(core_counts[e]) / c_size
		min_core_ratio = minf(min_core_ratio, ratio)
		if core_counts[e] < int(profiles[e]["core_size"]):
			damaged_cores += 1
	if damaged_cores >= 2:
		return clampf(0.84 + (1.0 - min_core_ratio) * 0.16, 0.0, 1.0)
	if min_core_ratio <= 0.26:
		return 0.92
	if damaged_cores == 1:
		return clampf(0.55 + (1.0 - min_core_ratio) * 0.35, 0.0, 1.0)
	var dis_total := 0
	for d in dis_counts:
		dis_total += d
	if has_core_find:
		return 0.55
	if dis_total > 0:
		return 0.42
	if has_contact:
		return 0.28
	return 0.08


## Pure snapshot for frame `index`: reads zero future information.
func snapshot(index: int, state: Dictionary, shown: Dictionary, cores: Array) -> Dictionary:
	var tick := int(state["tick"])
	var max_t: int = _model.max_tick
	var at_end: bool = tick >= max_t and _model.is_tick_end(index)
	var e_count := profiles.size()
	var owners: PackedInt32Array = state["owners"]
	var owned := PackedInt32Array()
	owned.resize(e_count)
	owned.fill(0)
	for code in owners:
		if code >= 0 and code < e_count:
			owned[code] += 1
	var core_counts := PackedInt32Array()
	core_counts.resize(e_count)
	for e in e_count:
		core_counts[e] = int(cores[e]["held"]) if e < cores.size() else 0
	var dis_counts := PackedInt32Array()
	dis_counts.resize(e_count)
	dis_counts.fill(0)
	for pair in state["disrupted"]:
		var de := int(_model.entrant_index.get(String(pair[0]), -1))
		if de >= 0 and de < e_count:
			dis_counts[de] += 1

	var tp_end := _story_frames.bsearch(index + 1)
	var has_contact := _first_contact_frame >= 0 and _first_contact_frame <= index
	var has_deploy := _first_deploy_frame >= 0 and _first_deploy_frame <= index
	var has_core_find := _first_core_find_frame >= 0 and _first_core_find_frame <= index
	var has_disruption_recent := not (shown.get("disruptions", []) as Array).is_empty()
	var recent_core_found_owners := {}
	if has_core_find and e_count == 2:
		for k in range(tp_end - 1, -1, -1):
			var sp: Dictionary = _story_points[k]
			if tick - int(sp["t"]) > 2:
				break
			if sp["kind"] == "read_enemy_core":
				var finder := int(sp["entrant"])
				if finder >= 0:
					recent_core_found_owners[1 - finder] = true

	var mom := _compute_momentum(core_counts, owned, dis_counts)
	var prev_t := maxi(0, tick - 2)
	var prev_mom := tick_momentum[prev_t] if prev_t < tick_momentum.size() else 0.0
	var mom_swing := mom - prev_mom
	var tens := _compute_tension(core_counts, dis_counts, has_contact, has_core_find, (state["alive"] as Array).size() < e_count)

	var phase_info := _classify_phase(tick, at_end, cores, has_deploy, has_contact, has_core_find, has_disruption_recent)
	var processes := _build_process_roster(state, shown)
	var callout := _build_callout(index, tick, at_end, shown, tp_end)
	var contested := _contested_cores(cores, recent_core_found_owners)
	var focus := _compute_focus(shown, cores, at_end)
	return {
		"tick": tick,
		"max_tick": max_t,
		"at_end": at_end,
		"profiles": profiles,
		"spawn_distance": spawn_distance,
		"spawn_banner": spawn_banner,
		"close_spawn": close_spawn,
		"owned": owned,
		"cores": cores,
		"momentum": mom,
		"momentum_swing": mom_swing,
		"tension": tens,
		"phase": phase_info,
		"processes": processes,
		"callout": callout,
		"contested_cores": contested,
		"focus": focus,
		"story_chips": _story_points.slice(0, tp_end),
		"summary": _build_summary(index, owned, cores) if at_end else {},
	}


func _classify_phase(tick: int, at_end: bool, cores: Array, has_deploy: bool, has_contact: bool, has_core_find: bool, has_dis: bool) -> Dictionary:
	if at_end:
		var winner := String(_model.result["winner"])
		if _model.entrant_index.has(winner):
			var wi := int(_model.entrant_index[winner])
			return {"label": "DECISIVE FINISH", "sublabel": "%s VICTORY" % profiles[wi]["display_name"], "accent": profiles[wi]["palette"]["primary"], "urgent": false}
		return {"label": "MATCH COMPLETE", "sublabel": _draw_reason(String(_model.result["termination_reason"])), "accent": COLOR_NEUTRAL, "urgent": false}
	if tick == 0:
		return {"label": "PRE-MATCH", "sublabel": spawn_banner if spawn_banner != "" else "ARENA READY", "accent": COLOR_GOLD if close_spawn else COLOR_NEUTRAL, "urgent": close_spawn}
	var damaged := 0
	var critical := 0
	for c in cores:
		if String(c["level"]) == "critical":
			critical += 1
		if int(c["held"]) < int(c["size"]):
			damaged += 1
	if damaged >= 2:
		return {"label": "BASE RACE", "sublabel": "BOTH CORES UNDER FIRE", "accent": COLOR_CRIMSON, "urgent": true}
	if critical >= 1:
		return {"label": "CRITICAL SIEGE", "sublabel": "CORE ON THE BRINK", "accent": COLOR_CRIMSON, "urgent": true}
	if damaged >= 1:
		return {"label": "CORE SIEGE", "sublabel": "FORTRESS BREACHED", "accent": COLOR_GOLD, "urgent": true}
	if has_core_find:
		return {"label": "CORE LOCATED", "sublabel": "ASSAULT VECTOR OPEN", "accent": COLOR_GOLD, "urgent": true}
	if has_dis:
		return {"label": "SKIRMISH", "sublabel": "PROCESS DISRUPTION", "accent": Color("#ff7675"), "urgent": false}
	if has_contact:
		return {"label": "ACTIVE HUNT", "sublabel": "CONTACTS ACQUIRED", "accent": COLOR_GOLD, "urgent": false}
	if has_deploy:
		return {"label": "RECONNAISSANCE", "sublabel": "ACTIVE SENSING SWEEP", "accent": Color("#5aa9e6"), "urgent": false}
	return {"label": "OPENING", "sublabel": "SYSTEMS DEPLOYING", "accent": COLOR_NEUTRAL, "urgent": false}


static func _draw_reason(reason: String) -> String:
	match reason:
		"tick_limit":
			return "TICK LIMIT DRAW"
		"all_agents_dead":
			return "ALL AGENTS ELIMINATED"
		_:
			return "MATCH DRAW"


func _build_process_roster(state: Dictionary, shown: Dictionary) -> Array:
	var alive: Array = state["alive"]
	var disrupted: Array = state["disrupted"]
	var active_kind := {}  # "actor/proc" -> highest priority action kind at age 0
	for action in shown.get("actions", []):
		if int(action["age"]) != 0 or action["outcome"] == "refused":
			continue
		var key := "%s/%s" % [action["actor"], action["process"]]
		var kind := String(action["kind"])
		if kind == "write" or not active_kind.has(key):
			active_kind[key] = kind
	for sense in shown.get("senses", []):
		if int(sense["age"]) == 0:
			var key := "%s/%s" % [sense["actor"], sense["process"]]
			if not active_kind.has(key):
				active_kind[key] = "sense"
	var out: Array = []
	for anchor in state["anchors"]:
		var actor := String(anchor[0])
		var proc := String(anchor[1])
		var cell := int(anchor[2])
		var e := int(_model.entrant_index.get(actor, 0))
		var is_alive := alive.has(actor)
		var is_dis := disrupted.any(func(d: Array) -> bool: return d[0] == actor and d[1] == proc)
		var key := "%s/%s" % [actor, proc]
		var status := "ready"
		if not is_alive:
			status = "eliminated"
		elif is_dis:
			status = "disrupted"
		elif active_kind.has(key):
			match String(active_kind[key]):
				"write":
					status = "attacking"
				"sense":
					status = "scanning"
				"read":
					status = "probing"
				"move":
					status = "moving"
		out.append({
			"entrant": e,
			"actor": actor,
			"name": proc,
			"role": process_role(proc),
			"cell": cell,
			"status": status,
			"disrupted": is_dis,
			"eliminated": not is_alive,
		})
	return out


func _build_callout(index: int, tick: int, at_end: bool, shown: Dictionary, tp_end: int) -> Dictionary:
	if at_end:
		var decisives: Array = _effects.decisive_at(index)
		if not decisives.is_empty():
			var d: Dictionary = decisives[0]
			var e := int(d["entrant"])
			return {
				"badge": "DECISIVE CAPTURE",
				"headline": "%s/%s  WRITE %d" % [d["actor"], d["process"], int(d["address"])],
				"detail": "CORE FALLEN AT TICK %d" % tick,
				"accent": profiles[e]["palette"]["primary"] if e >= 0 and e < profiles.size() else COLOR_CRIMSON,
				"entrant": e,
				"tick": tick,
				"kind": "decisive",
			}
		return {}
	if tp_end <= 0:
		return {}
	# Pick the highest-priority turning point within the last 1 tick (age <= 1).
	var best: Dictionary = {}
	var best_prio := -1
	for k in range(tp_end - 1, -1, -1):
		var sp: Dictionary = _story_points[k]
		if tick - int(sp["t"]) > 1:
			break
		var prio := _callout_priority(String(sp["kind"]))
		if prio > best_prio:
			best_prio = prio
			best = sp
	if best.is_empty():
		return {}
	var kind := String(best["kind"])
	var badge := "TURNING POINT"
	match kind:
		"read_enemy_core":
			badge = "CORE DISCOVERED"
		"read_enemy_cell":
			badge = "TERRITORY PROBED"
		"read_own_core_damaged":
			badge = "BREACH DETECTED"
		"core_damage":
			badge = "CORE BREACHED"
		"core_critical":
			badge = "CORE CRITICAL"
		"core_recovery":
			badge = "CORE RECOVERY"
		"disruption":
			badge = "PROCESS DISRUPTED"
		"first_contact":
			badge = "FIRST CONTACT"
		"reacquire":
			badge = "TARGET REACQUIRED"
		"deployment":
			badge = "DEPLOYED"
		"elimination":
			badge = "ELIMINATED"
	var clean_text := String(best["text"])
	var colon := clean_text.find(": ")
	var headline := clean_text.substr(colon + 2).to_upper() if colon >= 0 else clean_text.to_upper()
	var detail := clean_text.substr(0, colon) if colon >= 0 else ""
	return {
		"badge": badge,
		"headline": headline,
		"detail": detail,
		"accent": best["accent"],
		"entrant": int(best["entrant"]),
		"tick": int(best["t"]),
		"kind": kind,
	}


static func _callout_priority(kind: String) -> int:
	match kind:
		"elimination": return 10
		"core_critical": return 9
		"core_recovery": return 8
		"read_enemy_core": return 7
		"core_damage": return 6
		"read_own_core_damaged": return 5
		"disruption": return 4
		"first_contact": return 3
		"reacquire": return 2
		"read_enemy_cell": return 2
		"deployment": return 1
	return 0


func _contested_cores(cores: Array, recent_core_found_owners: Dictionary) -> Array:
	var out: Array = []
	for e in cores.size():
		var c: Dictionary = cores[e]
		if int(c["held"]) < int(c["size"]) or recent_core_found_owners.has(e):
			out.append(e)
	return out


func _compute_focus(shown: Dictionary, cores: Array, at_end: bool) -> Dictionary:
	var arena: int = _model.arena_size
	var weighted: Array = []  # [cell, weight]
	for action in shown.get("actions", []):
		if action["outcome"] == "refused":
			continue
		var age := int(action["age"])
		var recency := 1.0 if age == 0 else (0.55 if age == 1 else 0.25)
		var kind := String(action["kind"])
		var addr := int(action["address"])
		if addr < 0:
			continue
		if bool(action.get("decisive", false)):
			weighted.append([float(addr), 12.0])
		elif kind == "write" and action["core_change"] != "":
			weighted.append([float(addr), 6.0 * recency])
		elif kind == "read" and bool(action.get("read_discovery", false)):
			weighted.append([float(addr), 5.0 * recency])
		elif kind == "write" and not (action["hits"] as Array).is_empty():
			weighted.append([float(addr), 4.0 * recency])
		elif kind == "write" and action["outcome"] == "took":
			weighted.append([float(addr), 1.5 * recency])
	for hit in shown.get("disruptions", []):
		var age := int(hit["age"])
		weighted.append([float(hit["anchor"]), (4.0 if age == 0 else 1.5)])
	for sense in shown.get("senses", []):
		if sense["state"] == "delivered":
			for a_cell in sense["sensed"]:
				weighted.append([float(a_cell), 2.5 if int(sense["age"]) == 0 else 1.0])
	if weighted.is_empty():
		return {"active": false, "center_cell": 0.0, "span_cells": 0.0, "dual_front": false}
	var sx := 0.0
	var sy := 0.0
	var w_sum := 0.0
	for item in weighted:
		var ang := TAU * float(item[0]) / float(arena)
		var w := float(item[1])
		sx += cos(ang) * w
		sy += sin(ang) * w
		w_sum += w
	var mean_len := sqrt(sx * sx + sy * sy) / maxf(0.001, w_sum)
	var center_ang := atan2(sy, sx)
	var center_cell := fposmod(center_ang / TAU * float(arena), float(arena))
	var max_dist := 0.0
	for item in weighted:
		if float(item[1]) >= 2.0:
			max_dist = maxf(max_dist, circular_distance(float(item[0]), center_cell, arena))
	# Detect dual-front fighting (e.g. simultaneous opposite-arc base race).
	var dual_front := mean_len < 0.55 or max_dist > 95.0
	var damaged_cores := 0
	for c in cores:
		if int(c["held"]) < int(c["size"]):
			damaged_cores += 1
	if damaged_cores >= 2 and not at_end and spawn_distance > 120:
		dual_front = true
	return {
		"active": true,
		"center_cell": center_cell,
		"span_cells": max_dist * 2.0,
		"dual_front": dual_front,
	}


func _build_summary(index: int, owned: PackedInt32Array, cores: Array) -> Dictionary:
	var e_count := profiles.size()
	var winner_id := String(_model.result["winner"])
	var reason := String(_model.result["termination_reason"])
	var ticks := int(_model.result["ticks"])
	var winner_idx := int(_model.entrant_index.get(winner_id, -1))
	var stats: Array = []
	for e in e_count:
		var peak := int(tick_peak_owned[_model.max_tick][e]) if _model.max_tick < tick_peak_owned.size() else int(owned[e])
		stats.append({
			"id": profiles[e]["id"],
			"name": profiles[e]["display_name"],
			"core_held": int(cores[e]["held"]) if e < cores.size() else 0,
			"core_size": int(cores[e]["size"]) if e < cores.size() else 8,
			"peak_territory": peak,
			"end_territory": int(owned[e]),
			"contacts": 0,
			"core_finds": 0,
			"recoveries": 0,
			"disruptions_suffered": 0,
		})
	for sp in _story_points:
		var e := int(sp["entrant"])
		if e < 0 or e >= e_count:
			continue
		match String(sp["kind"]):
			"first_contact", "reacquire":
				stats[e]["contacts"] += 1
			"read_enemy_core":
				stats[e]["core_finds"] += 1
			"core_recovery":
				stats[e]["recoveries"] += 1
			"disruption":
				stats[e]["disruptions_suffered"] += 1
	var both_damaged := true
	for e in e_count:
		if int(stats[e]["core_held"]) >= int(stats[e]["core_size"]) and int(stats[e]["recoveries"]) == 0:
			both_damaged = false
	var tagline := ""
	if winner_idx >= 0 and reason == "tick_limit":
		tagline = "TICK LIMIT VICTORY  •  %d TICKS" % ticks
	elif winner_idx >= 0:
		var w_held := int(stats[winner_idx]["core_held"])
		var w_size := int(stats[winner_idx]["core_size"])
		if w_held == 1:
			tagline = "PHOTO FINISH  •  SURVIVED AT 1/%d CORE" % w_size
		elif ticks <= 5:
			tagline = "BLITZ KNOCKOUT  •  %d TICKS" % ticks
		elif both_damaged and w_held <= 3:
			tagline = "BASE RACE VICTORY  •  %d/%d CORE LEFT" % [w_held, w_size]
		elif w_held == w_size and int(stats[winner_idx]["recoveries"]) == 0:
			tagline = "CLEAN SWEEP  •  CORE INTACT (%d/%d)" % [w_held, w_size]
		else:
			tagline = "CORE CAPTURED  •  TICK %d" % ticks
	else:
		tagline = "%s  •  %d TICKS" % [_draw_reason(reason), ticks]
	var decisive_text := ""
	var decisives: Array = _effects.decisive_at(index)
	if not decisives.is_empty():
		var d: Dictionary = decisives[0]
		decisive_text = "DECISIVE BLOW: %s/%s WRITE %d" % [d["actor"], d["process"], int(d["address"])]
	return {
		"winner_id": winner_id,
		"winner_index": winner_idx,
		"winner_name": profiles[winner_idx]["display_name"] if winner_idx >= 0 else "DRAW",
		"tagline": tagline,
		"decisive_text": decisive_text,
		"ticks": ticks,
		"reason": reason,
		"stats": stats,
	}
