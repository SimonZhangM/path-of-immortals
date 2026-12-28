extends RefCounted
## N26, from the back pillar clockwise. XY refer to each carved socket,
## never the label position. Mirrors the seven-petal blossom in Biluolingyuan.
const WOOD := "base.element.wood"
const SOCKETS := {
	"base.element.metal": Vector2(621.5,262.5),
	WOOD: Vector2(753,282.3),
	"base.element.water": Vector2(793.5,340.5),
	"base.element.fire": Vector2(692.5,393.5),
	"base.element.earth": Vector2(522,392.),
	"base.element.wind": Vector2(432.5,340.5),
	"base.element.thunder": Vector2(485,282.5),
}
const Ali = preload("res://scripts/quests/ali_spring_quest.gd")
const SOURCES := {Ali.ARRAY: WOOD}
