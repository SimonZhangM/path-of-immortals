extends RefCounted
## Separate the moving pigment from the exposed scenery at subpixel edges.
var box: Rect2i
var id: int
var _photo: Image
var _patch: Rect2i
var _atlas: Image
var _dist: PackedFloat32Array
var _width: int
var _height: int

func start(photo: Image, area: Rect2i, size: Vector2i) -> void:
	_patch=area
	_photo=photo.get_region(area)
	_atlas=Image.create_empty(size.x,size.y,false,Image.FORMAT_RGBA8)
	_atlas.fill(Color(0.,0.,0.,0.))

func begin(section: int, origin: Vector2i, size: Vector2i) -> void:
	id=section
	box=Rect2i(origin,size)
	assert(_patch.encloses(box))
	_width=size.x
	_height=size.y
	_dist.resize(_width*_height)
	_dist.fill(-9.)

func shape(path: Array) -> void:
	var poly:=PackedVector2Array()
	for i in range(0,path.size(),2):
		poly.append(Vector2(path[i],path[i+1]))
	var edge:=path.duplicate()
	edge.append_array([path[0],path[1]])
	line(0.,edge)
	for y in _height:
		for x in _width:
			if Geometry2D.is_point_in_polygon(Vector2(x+.5,y+.5),poly):
				_dist[y*_width+x]*=-1.

func line(r: float, path: Array) -> void:
	var a:=Vector2(path[0],path[1])
	for j in range(2,path.size(),2):
		var b:=Vector2(path[j],path[j+1])
		var pad:=Vector2.ONE*(r+4.)
		var low:=(a.min(b)-pad).floor().max(Vector2.ZERO)
		var high:=(a.max(b)+pad).ceil().min(Vector2(_width,_height))
		for y in range(int(low.y),int(high.y)):
			for x in range(int(low.x),int(high.x)):
				var p:=Vector2(x+.5,y+.5)
				var d:=p.distance_to(Geometry2D.get_closest_point_to_segment(p,a,b))
				var i:=y*_width+x
				_dist[i]=maxf(_dist[i],r-d)
		a=b

# Fill only the hidden strip from neighbouring scenery. Normalised colour
# pyramids prevent a dark strand from entering the estimate of its own sky.
func _backdrop(source: Image) -> Image:
	var field:=Image.create_empty(_width,_height,false,Image.FORMAT_RGBAF)
	for y in _height:
		for x in _width:
			var outside:=1.-smoothstep(-2.35,-1.25,_dist[y*_width+x])
			field.set_pixel(x,y,source.get_pixel(x,y)*outside)
	field.generate_mipmaps()
	var levels: Array[Image]=[]
	var bytes:=field.get_data()
	for i in range(1,field.get_mipmap_count()+1):
		var w:=maxi(1,_width>>i)
		var h:=maxi(1,_height>>i)
		var offset:=field.get_mipmap_offset(i)
		levels.append(Image.create_from_data(w,h,false,Image.FORMAT_RGBAF,bytes.slice(offset,offset+w*h*16)))
	var paint:=Image.create_empty(_width,_height,false,Image.FORMAT_RGB8)
	for y in _height:
		for x in _width:
			if _dist[y*_width+x]<-2.4: continue
			var uv:=Vector2(x+.5,y+.5)/Vector2(box.size)
			var total:=Color(0.,0.,0.,0.)
			for mip in levels:
				var size:=mip.get_size()
				var pos:=(uv*Vector2(size)-Vector2(.5,.5)).clamp(Vector2.ZERO,Vector2(size-Vector2i.ONE))
				var a:=Vector2i(pos)
				var b:=(a+Vector2i.ONE).min(size-Vector2i.ONE)
				var left:=mip.get_pixel(a.x,a.y).lerp(mip.get_pixel(a.x,b.y),pos.y-a.y)
				var right:=mip.get_pixel(b.x,a.y).lerp(mip.get_pixel(b.x,b.y),pos.y-a.y)
				var s:=left.lerp(right,pos.x-a.x)
				if s.a<.0001: continue
				var weight:=(1.-total.a)*smoothstep(0.,.37,s.a)
				total+=s*(weight/s.a)
				if total.a>.997: break
			paint.set_pixel(x,y,total/maxf(total.a,.0001))
	return paint

func _rgb(c: Color) -> Vector3:
	return Vector3(c.r,c.g,c.b)

func _coverage(source: Image, x: int, y: int, c: Vector3, bg: Vector3) -> float:
	var i:=y*_width+x
	var d:=_dist[i]
	var delta:=c-bg
	if id==1:
		var direction:=bg-Vector3(.098,.065,.085)
		var pigment:=-delta.dot(direction)/maxf(.025,direction.length_squared())
		return smoothstep(-1.68,-.34,d)*smoothstep(.012,.092,pigment)*clampf(pigment*1.09,0.,1.)
	if d>1.6: return 1.
	# Estimate edge coverage from the nearest interior fabric and the local
	# background, with the traced contour as fallback on like-coloured folds.
	var slope:=Vector2(_dist[i+1]-_dist[i-1],_dist[i+_width]-_dist[i-_width]).normalized()
	var inside:=Vector2i((Vector2(x,y)+slope*(2.2-d)).round()).clamp(Vector2i.ZERO,box.size-Vector2i.ONE)
	var dye:=_rgb(source.get_pixelv(inside))-bg
	var a:=clampf(delta.dot(dye)/maxf(.001,dye.length_squared()),0.,1.)
	var weight:=smoothstep(.05,.35,dye.length())*(1.-smoothstep(.04,.39,(delta-dye*a).length()))
	var result:=lerpf(smoothstep(-.94,1.,d),a,weight)
	return smoothstep(-1.67,-.57,d)*lerpf(result,1.,smoothstep(.46,1.55,d))

func separate(at: Vector2i) -> void:
	var offset:=box.position-_patch.position
	var source:=_photo.get_region(Rect2i(offset,box.size))
	var hidden:=_backdrop(source)
	for y in _height:
		for x in _width:
			var d:=_dist[y*_width+x]
			if d< -2.4: continue
			var src:=_rgb(source.get_pixel(x,y))
			var bg:=_rgb(hidden.get_pixel(x,y))
			# The light outline painted around the hem belongs to the cloth.
			# Retain its specular component in the moving RGB instead of
			# leaving the light in a fixed outline in the distant cloud.
			bg=src.lerp(bg,smoothstep(-2.4,-.82,d))
			var a:=_coverage(source,x,y,src,bg)
			var delta:=src-bg
			var bound:=(delta.abs()/(Vector3(.5,.5,.5)-delta.sign()*(bg-Vector3(.5,.5,.5))).max(Vector3(.24,.24,.24)))
			a=maxf(a,clampf(bound[bound.max_axis_index()],0.,1.))
			var ink:=(src-bg*(1.-a)).clamp(Vector3.ZERO,Vector3.ONE*a)
			var p:=offset+Vector2i(x,y)
			_atlas.set_pixelv(p,Color(bg.x,bg.y,bg.z,1.))
			_atlas.set_pixel(at.x+x,at.y+y,Color(ink.x,ink.y,ink.z,a))

func finish() -> Image:
	# Filtering the moving layer against the original painting would leave a
	# stationary, hair-thin double edge. Pad the plate by the filter footprint.
	var mask:=_atlas.get_region(Rect2i(Vector2i.ZERO,_patch.size))
	for y in range(2,_patch.size.y-2):
		for x in range(2,_patch.size.x-2):
			if mask.get_pixel(x,y).a<.5: continue
			for k in range(-2,3):
				for l in range(-2,3):
					if _atlas.get_pixel(x+k,y+l).a<.5:
						_atlas.set_pixel(x+k,y+l,_photo.get_pixel(x+k,y+l))
	return _atlas
