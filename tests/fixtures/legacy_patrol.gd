extends RefCounted
## Isolated pre-retirement rules for the existing two-commission regression suites.
const Patrol = preload("res://scripts/quests/monthly_patrol_quest.gd")

static func enable() -> void:
	if Patrol.enabled(): return
	Patrol.data.enabled = true
	RiverBountyQuest.boards[Patrol.data.board_id].commissions.append(Patrol.ID)
	QuestTracking.presentation.display_entries.append({
		"id": Patrol.ID,
		"category": "commission",
		"title": "镇外巡护",
		"summary": "巡查河湾三处兽患，按月领取巡护报酬。",
		"image": "res://assets/UI-task-mid-commission-hewanchuhuan.webp",
		"detail_image": "res://assets/UI-task-right-commission-hewanchuhuan.webp",
		"stage_id": "patrolling",
		"introductions": {
			"patrolling": "接取后，在青石河湾战胜三处不同的普通遭遇。须在当月回客栈前街口领取二十枚灵石。跨月后进度清零，需重新接取。",
			"returning": "三处巡护已完成。请在本月内回客栈前街口找周镇长领酬。过了月，这二十枚灵石便不能补领。",
			"completed": "本月巡护报酬已领取。下月可再到客栈前街口找周镇长重新接取。"
		},
		"accepted_at": null,
		"updated_at": null,
		"accepted_location": ""
	})
