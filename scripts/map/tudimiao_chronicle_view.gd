extends RefCounted
## Read-only projection of existing story facts. No journal, reward or save writes.
const DATA := "res://data/maps/tudimiao_chronicles.json"

static func entries(quests: Dictionary, narrative: Dictionary, granted_rewards: Dictionary = {}, calendar: Dictionary = {}) -> Array:
	return preload("res://scripts/quests/growth_chronicles.gd").entries(quests, narrative, granted_rewards, calendar)
