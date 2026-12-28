extends Node2D
# Warm stony powder from two small cracks. Use normal alpha for dust, never an additive flash.
const Dot:=preload("res://scripts/presentation/particle_dot.gd")
var age:float=-1.
var wisp:=GradientTexture2D.new()

func _init() -> void:
	wisp.width=64
	wisp.height=64
	wisp.fill=GradientTexture2D.FILL_RADIAL
	wisp.fill_from=Vector2(.5,.5)
	wisp.fill_to=Vector2(.5,0.)
	var ramp:=Gradient.new()
	ramp.offsets=PackedFloat32Array([0.,.45,.87,1.])
	ramp.colors=PackedColorArray([Color.WHITE,Color(1,1,1,.56),Color(1,1,1,.07),Color(1,1,1,0)])
	wisp.gradient=ramp

func _draw()->void:
	if age<0. or age>1.48:return
	for i in 45:
		var s:=1. if i%2 else -1.
		var phi:=2.39996*i
		var u:float=(age-.14*absf(sin(11.*phi)))/(.68+.62*absf(cos(phi)))
		if u<0. or u>1.:continue
		var x:=s*(8.+(1.-pow(1.-u,3.))*(25.+14.*sin(phi)))
		var y:=5.*cos(phi)-u*(18.+11.*sin(phi*3.))
		var p:=Vector2(x,y)
		var a:=smoothstep(0.,.12,u)*(1.-smoothstep(.24,.94,u))
		if i<20:
			var r:=Vector2(1.,.71)*(5.+16.*sqrt(u))
			var tone:=Color(.59,.49,.37) if i%3 else Color(.98,.92,.81)
			draw_texture_rect(wisp,Rect2(p-r,2.*r),false,Color(tone,a*.39))
		else:
			p.y-=sin(u*PI)*(5.+6.*cos(phi))
			Dot.draw(self,p,.65+.25*sin(phi),Color(.94,.85,.68,.79*a))
