extends Node2D
## Local map coordinates. Soft glows share one texture. No screen copies.
const Dot := preload("res://scripts/presentation/particle_dot.gd")
const JADE := Color("3aff9d")
const LEAF := Color("9cfc72")
const PALE := Color("f5ffcf")
const ICE := Color("9dfbe6")
static var _bloom:GradientTexture2D
var t:=0.

func _init() -> void:
	var add:=CanvasItemMaterial.new()
	add.blend_mode=CanvasItemMaterial.BLEND_MODE_ADD
	material=add
	if not _bloom:
		_bloom=GradientTexture2D.new()
		_bloom.width=96
		_bloom.height=96
		_bloom.fill=GradientTexture2D.FILL_RADIAL
		_bloom.fill_from=Vector2(.5,.5)
		_bloom.fill_to=Vector2(.5,0.)
		var ramp:=Gradient.new()
		ramp.offsets=PackedFloat32Array([0.,.055,.17,.32,.55,.78,1.])
		ramp.colors=PackedColorArray([Color.WHITE, Color(Color.WHITE,.91),Color(Color.WHITE,.62),
			Color(Color.WHITE,.315),Color(Color.WHITE,.106),Color(Color.WHITE,.022),Color(Color.WHITE,0.)])
		_bloom.gradient=ramp

func glow(p:Vector2,r:float,col:Color,a:float,ys:=1.) -> void:
	if r<.1 or a<.002:return
	var v:=Vector2(r,r*ys)
	draw_texture_rect(_bloom,Rect2(p-v,2.*v),false,Color(col,a))

func dot(p:Vector2,r:float,col:Color,a:float) -> void:
	if a<.008: return
	glow(p,r*5.5,col,.65*a)
	Dot.draw(self,p,r,Color(col,a))
	if r>.79: Dot.draw(self,p+Vector2(-.13,-.2)*r,r*.57,Color(PALE,a*.84))

func bell(v:float,spread:float) -> float:
	return exp(-v*v/(spread*spread))

func star(p:Vector2,r:float,c:Color,a:float,angle:=0.) -> void:
	if a<.008:return
	glow(p,r*1.85,c,.34*a)
	var center:=Color(PALE,.96*a)
	var tip:=Color(c,0.)
	for i in 4:
		var v:=Vector2.from_angle(angle+i*PI*.5)
		var n:=v.orthogonal()
		var arm:=v*r*(.76 if i%2==0 else 1.)
		var w:=n*minf(2.45,r*.14)
		draw_primitive([p-w,p+arm,p+w,p],[tip,tip,tip,center],[])
		draw_line(p,p+arm*.81,Color(c,.38*a),.66,true)
	dot(p,r*.12,c,a)

func leaf(p:Vector2,heading:float,roll:float,r:float,a:float) -> void:
	if a<.01:return
	var v:=Vector2.from_angle(heading)*r
	var w:=v.orthogonal()*(.07+.31*cos(roll))
	var base:=p-v
	var tip:=p+v+w*.46
	var mid:=p-w*.1
	var dark:=Color(JADE,.55*a)
	var light:=Color(LEAF,.95*a)
	glow(p,r*2.4,JADE,.23*a)
	draw_primitive([base,p-.27*v+w,tip,mid],[dark,light,light,dark],[])
	draw_primitive([base,mid,tip,p+.12*v-w],[dark,dark,light,dark],[])
	draw_line(base,tip,Color(PALE,.79*a),.65,true)
