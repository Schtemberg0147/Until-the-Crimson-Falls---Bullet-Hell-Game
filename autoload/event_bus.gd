extends Node

signal minute_reached(minute: int, is_endless: bool)
signal mini_boss_spawned(boss_name: String, subtitle: String)
signal mini_boss_defeated(boss_id: String, drop_pos: Vector2)
signal signature_set_completed(character_id: String)
signal seraphim_rescued(total_rescued_in_run: int)
signal crystal_shattered(remaining_crystals: int)
signal chronicle_unlocked(chronicle_id: String, title: String)
signal run_ended(is_victory: bool)
signal kit_slot_changed(slot_index: int, kit_data: Dictionary)
signal kit_morph_started(slot_index: int, duration: float)
