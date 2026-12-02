class_name CompanionCard
extends HBoxContainer

var portrait_card: PartyMemberCard
var slots: Array[TraitSlot] = []
var companion: CompanionState

func configure(manager: GameManager, member: CompanionState, side: int, index: int) -> void:
	companion = member
	add_theme_constant_override("separation", 6)
	portrait_card = PartyMemberCard.new()
	add_child(portrait_card)
	portrait_card.configure(index, member)
	portrait_card.custom_minimum_size.x = 147
	for slot in 2:
		var view := TraitSlot.new()
		add_child(view)
		view.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		view.configure(manager, member.traits[slot] if slot < member.traits.size() else {}, BattleSimulation.trait_key(side, index, slot))
		slots.append(view)

func _process(_delta: float) -> void:
	portrait_card.refresh(companion)
