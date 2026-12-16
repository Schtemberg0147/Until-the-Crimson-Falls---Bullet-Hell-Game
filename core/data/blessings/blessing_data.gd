class_name BlessingData
extends Resource

@export var id: String = ""
@export var tree_id: String = ""
@export var tree_name: String = ""
@export var node_slot: String = "T1" # "T1" | "T2A" | "T2B" | "T3" | "SYNERGY" | "MASTERY"
@export var character_lock: String = "" # "" | "frey" | "kyle" | "shirou"
@export var title: String = ""
@export var short_desc: String = ""
@export var stat_delta_text: String = ""
@export var penalty_text: String = ""
@export var icon_path: String = ""
@export var requires_ids: Array[String] = []


static func from_dict(d: Dictionary) -> BlessingData:
	var res := BlessingData.new()
	res.id = String(d.get("id", ""))
	res.tree_id = String(d.get("tree_id", ""))
	res.tree_name = String(d.get("tree_name", ""))
	res.node_slot = String(d.get("node_slot", "T1"))
	res.character_lock = String(d.get("character_lock", ""))
	res.title = String(d.get("title", ""))
	res.short_desc = String(d.get("short_desc", ""))
	res.stat_delta_text = String(d.get("stat_delta_text", ""))
	res.penalty_text = String(d.get("penalty_text", ""))
	res.icon_path = String(d.get("icon_path", "res://assets/ui/blessings/%s.png" % res.id))
	var req: Array[String] = []
	for item in d.get("requires_ids", []):
		req.append(String(item))
	res.requires_ids = req
	return res


func to_dict() -> Dictionary:
	return {
		"id": id,
		"tree_id": tree_id,
		"tree_name": tree_name,
		"node_slot": node_slot,
		"character_lock": character_lock,
		"title": title,
		"short_desc": short_desc,
		"stat_delta_text": stat_delta_text,
		"penalty_text": penalty_text,
		"icon_path": icon_path,
		"requires_ids": requires_ids.duplicate(),
	}
