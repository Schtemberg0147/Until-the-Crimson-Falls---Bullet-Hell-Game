class_name BlessingManager
extends Node

signal blessing_acquired(blessing_id: String, new_rank: int, data: Dictionary)

const SYNERGY_WEIGHT: float = 2.4
const PROGRESSION_WEIGHT: float = 1.35 # Slight boost for T2/T3 nodes in already-started trees
const BASE_WEIGHT: float = 1.0

var owned_blessings: Dictionary = {} # blessing_id -> int (rank)
var _character_override: String = ""


func reset(character_override: String = "") -> void:
	owned_blessings.clear()
	_character_override = character_override


func get_active_character() -> String:
	if not _character_override.is_empty():
		return GameState.get_canonical_character_id(_character_override)
	return GameState.get_canonical_character_id()


func has_blessing(blessing_id: String) -> bool:
	return int(owned_blessings.get(blessing_id, 0)) > 0


func get_rank(blessing_id: String) -> int:
	return int(owned_blessings.get(blessing_id, 0))


func grant_blessing(blessing_id: String) -> Dictionary:
	var data: Dictionary = BlessingCatalog.get_blessing(blessing_id)
	if data.is_empty():
		return {}

	var is_inf: bool = bool(data.get("is_infinite", false))
	var current: int = get_rank(blessing_id)
	if not is_inf and current >= 1:
		return {}

	var new_rank: int = current + 1
	owned_blessings[blessing_id] = new_rank
	blessing_acquired.emit(blessing_id, new_rank, data)
	return data


func is_character_allowed(entry: Dictionary) -> bool:
	var lock_id: String = String(entry.get("character_lock", ""))
	if lock_id.is_empty():
		return true
	return lock_id == get_active_character()


func is_eligible(blessing_id: String) -> bool:
	var entry: Dictionary = BlessingCatalog.get_blessing(blessing_id)
	if entry.is_empty():
		return false
	if not is_character_allowed(entry):
		return false

	var slot: String = String(entry["node_slot"])
	if slot == "MASTERY":
		return true

	if has_blessing(blessing_id):
		return false

	match slot:
		"T1":
			return true
		"T2A", "T2B":
			# Non-exclusive rule: BOTH T2A and T2B remain eligible as long as T1 is owned
			var tree: Dictionary = BlessingCatalog.get_tree(String(entry["tree_id"]))
			return not tree.is_empty() and has_blessing(String(tree["T1"]))
		"T3":
			# T3 unlocks as soon as T1 AND (T2A OR T2B) are owned
			var tree: Dictionary = BlessingCatalog.get_tree(String(entry["tree_id"]))
			if tree.is_empty():
				return false
			var has_t1: bool = has_blessing(String(tree["T1"]))
			var has_any_t2: bool = has_blessing(String(tree["T2A"])) or has_blessing(String(tree["T2B"]))
			return has_t1 and has_any_t2
		"SYNERGY":
			var reqs: Array = entry.get("requires_ids", [])
			if reqs.size() < 2:
				return false
			for req_id in reqs:
				if not has_blessing(String(req_id)):
					return false
			return true
		_:
			return false


func get_eligible_ids(include_mastery: bool = false) -> Array[String]:
	var result: Array[String] = []
	var all_entries: Dictionary = BlessingCatalog.get_all_blessings()
	for bid in all_entries.keys():
		var entry: Dictionary = all_entries[bid]
		if not include_mastery and String(entry["node_slot"]) == "MASTERY":
			continue
		if is_eligible(String(bid)):
			result.append(String(bid))
	return result


func roll_level_up_choices(count: int = 4) -> Array[Dictionary]:
	var target_count: int = maxi(1, count)
	var chosen_ids: Array[String] = []

	# 1. Weighted draw from eligible finite tree nodes + Synergies (strictly character-filtered)
	var pool_ids: Array[String] = get_eligible_ids(false)
	var weights: Array[float] = []
	for bid in pool_ids:
		var entry: Dictionary = BlessingCatalog.get_blessing(bid)
		var slot: String = String(entry["node_slot"])
		if slot == "SYNERGY":
			weights.append(SYNERGY_WEIGHT)
		elif slot in ["T2A", "T2B", "T3"]:
			weights.append(PROGRESSION_WEIGHT)
		else:
			weights.append(BASE_WEIGHT)

	while chosen_ids.size() < target_count and not pool_ids.is_empty():
		var picked_idx: int = _weighted_pick_index(weights)
		chosen_ids.append(pool_ids[picked_idx])
		pool_ids.remove_at(picked_idx)
		weights.remove_at(picked_idx)

	# 2. Fill any remaining slots with distinct Infinite Mastery cards (always returns `count` cards)
	if chosen_ids.size() < target_count:
		var mastery_pool: Array[String] = BlessingCatalog.get_mastery_ids()
		mastery_pool.shuffle()
		for mid in mastery_pool:
			if chosen_ids.size() >= target_count:
				break
			if not (mid in chosen_ids):
				chosen_ids.append(mid)

	# 3. Build rich card payloads with real per-blessing icons + 4-node tree_nodes arrays
	var cards: Array[Dictionary] = []
	for bid in chosen_ids:
		cards.append(build_choice_payload(bid))
	return cards


func build_choice_payload(blessing_id: String) -> Dictionary:
	var entry: Dictionary = BlessingCatalog.get_blessing(blessing_id)
	if entry.is_empty():
		return {}

	var payload: Dictionary = entry.duplicate(true)
	payload["icon"] = BlessingIconRegistry.get_icon_for_blessing(entry)
	payload["current_rank"] = get_rank(blessing_id)
	payload["tree_nodes"] = build_tree_nodes(entry, blessing_id)
	return payload


func build_tree_nodes(entry: Dictionary, offered_id: String) -> Array[Dictionary]:
	var slot: String = String(entry.get("node_slot", "T1"))
	var nodes: Array[Dictionary] = []

	if slot in ["T1", "T2A", "T2B", "T3"]:
		var tree: Dictionary = BlessingCatalog.get_tree(String(entry["tree_id"]))
		if not tree.is_empty():
			for slot_key in ["T1", "T2A", "T2B", "T3"]:
				var nid: String = String(tree[slot_key])
				var ndata: Dictionary = BlessingCatalog.get_blessing(nid)
				nodes.append(_make_tree_node_dict(ndata, slot_key, _compute_node_state(nid, offered_id)))
			return nodes

	if slot == "SYNERGY":
		var reqs: Array = entry.get("requires_ids", [])
		var p1_id: String = String(reqs[0]) if reqs.size() > 0 else offered_id
		var p2_id: String = String(reqs[1]) if reqs.size() > 1 else offered_id
		var p1: Dictionary = BlessingCatalog.get_blessing(p1_id)
		var p2: Dictionary = BlessingCatalog.get_blessing(p2_id)
		var m_ids: Array[String] = BlessingCatalog.get_mastery_ids()
		var m_data: Dictionary = BlessingCatalog.get_blessing(m_ids[0]) if not m_ids.is_empty() else entry
		nodes.append(_make_tree_node_dict(p1, "T1", "owned" if has_blessing(p1_id) else "locked"))
		nodes.append(_make_tree_node_dict(p2, "T2A", "owned" if has_blessing(p2_id) else "locked"))
		nodes.append(_make_tree_node_dict(entry, "T2B", "offered"))
		nodes.append(_make_tree_node_dict(m_data, "T3", "available"))
		return nodes

	# MASTERY: display offered mastery + 3 sibling mastery nodes so diamond tree stays populated
	var all_masteries: Array[String] = BlessingCatalog.get_mastery_ids()
	var display_ids: Array[String] = [offered_id]
	for mid in all_masteries:
		if display_ids.size() >= 4:
			break
		if mid != offered_id:
			display_ids.append(mid)
	var slot_labels: Array[String] = ["T1", "T2A", "T2B", "T3"]
	for i in range(mini(4, display_ids.size())):
		var mid: String = display_ids[i]
		var mdata: Dictionary = BlessingCatalog.get_blessing(mid)
		var st: String = "offered" if mid == offered_id else ("owned" if has_blessing(mid) else "available")
		nodes.append(_make_tree_node_dict(mdata, slot_labels[i], st))
	return nodes


func _make_tree_node_dict(ndata: Dictionary, slot_label: String, state_str: String) -> Dictionary:
	return {
		"id": String(ndata.get("id", "")),
		"node_slot": slot_label,
		"title": String(ndata.get("title", "")),
		"short_desc": String(ndata.get("short_desc", "")),
		"icon": BlessingIconRegistry.get_icon_for_blessing(ndata),
		"state": state_str,
	}


func _compute_node_state(node_id: String, offered_id: String) -> String:
	if node_id == offered_id:
		return "offered"
	if has_blessing(node_id):
		return "owned"
	if is_eligible(node_id):
		return "available"
	return "locked"


func _weighted_pick_index(weights: Array[float]) -> int:
	var total: float = 0.0
	for w in weights:
		total += maxf(0.01, w)
	var roll: float = randf() * total
	var accum: float = 0.0
	for i in range(weights.size()):
		accum += maxf(0.01, weights[i])
		if roll <= accum:
			return i
	return weights.size() - 1
