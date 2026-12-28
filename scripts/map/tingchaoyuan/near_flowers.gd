extends "res://scripts/map/qingheyuan/breeze.gd"
## Only the white bed just southwest of N09 passes in front of the chest
## marker. Its flowers keep their original schedule, drift and landing.
const BED := Rect2(1000,414,92,69)

func _ready() -> void:
	# The parent breeze provides the only clock, even after pausing the map.
	set_process(false)

func attach(wind: Node2D) -> void:
	name = "ChestBlossoms"
	# Later than the points (2), earlier than the walker at the same depth.
	z_index = 3
	for e: Dictionary in wind._events.duplicate():
		if e.white and BED.has_point(e.origin*ART_SCALE):
			_events.append(e)
			wind._events.erase(e)
	wind.add_child(self)
	sync(wind._petal_time,wind._petals_enabled)

func sync(seconds: float, enabled: bool) -> void:
	_petal_time = fposmod(seconds,CYCLE)
	visible = enabled and _events.any(_in_flight)
	if visible: queue_redraw()

func _in_flight(e: Dictionary) -> bool:
	return fposmod(_petal_time-e.t,CYCLE) <= e.life
