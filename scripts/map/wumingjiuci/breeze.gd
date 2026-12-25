extends "res://scripts/map/qingheyuan/breeze.gd"
## Shrine draught. Leaf clusters, attached silk and suspended cloth share a
## clock. The foreground reuses the same wind grid and cloth material.
const PNG := Vector2(2780,1575)
# Half-size guide, in pixels. Keep masonry, carved pillars and the statue rigid.
const CLUSTERS := [
	# Western canopy and the stone gate.
	[92,66,26,19,.73], [116,54,33,21,.85], [141,27,32,20,.82],
	[165,49,27,16,.83], [186,18,31,17,.89], [210,7,21,11,.71],
	[125,90,25,17,.91], [135,109,18,14,.82], [164,96,17,17,.83],
	[165,126,9,22,.87], [234,46,9,22,.75], [232,67,6,14,.67],
	[268,53,6,15,.68], [307,29,9,12,.56], [353,14,9,14,.69],
	[326,4,27,8,.72], [393,53,6,13,.59], [449,26,14,24,.8],
	[453,57,14,23,.83], [445,85,9,17,.72], [478,64,16,14,.62],
	[457,158,12,15,.71], [18,203,32,24,.86], [39,158,26,18,.76],
	[14,182,23,19,.78], [12,255,18,28,.79], [69,241,19,14,.77],
	[79,273,11,19,.72], [56,320,23,21,.9], [34,350,18,18,.78],
	[9,374,18,29,.81], [7,410,10,17,.74], [362,377,9,11,.62],
	# Main hall eaves and tendrils between the lions.
	[629,136,27,12,.82], [634,151,10,14,.79], [689,134,24,12,.75],
	[723,132,18,10,.73], [604,180,21,15,.73], [640,178,10,18,.83],
	[615,195,12,12,.7], [732,178,24,15,.79], [715,203,9,19,.76],
	[535,218,28,15,.81], [550,239,15,19,.82], [530,250,12,15,.76],
	[557,264,6,21,.84], [452,254,12,21,.86], [461,283,7,20,.72],
	[562,330,11,20,.8], [564,353,7,15,.75], [584,308,15,8,.63],
	[620,320,23,15,.77], [632,339,9,15,.83], [654,324,10,20,.81],
	[726,293,20,13,.67], [719,330,17,17,.74], [718,354,7,16,.77],
	[792,336,11,16,.79], [790,359,6,16,.81], [804,221,22,15,.83],
	[814,251,13,21,.82], [896,281,10,20,.72], [908,288,6,15,.77],
	[603,419,12,11,.64], [592,449,12,17,.67], [741,427,16,11,.67],
	[531,450,13,8,.6], [811,449,11,10,.6],
	# Eastern gallery, window and outer trees.
	[859,46,12,15,.66], [879,71,11,16,.67], [890,149,9,20,.78],
	[926,35,10,15,.76], [954,19,11,20,.8], [987,19,16,15,.76],
	[998,63,8,28,.88], [1027,11,28,14,.84], [1054,9,21,13,.8],
	[1040,42,9,25,.82], [1164,62,8,30,.8], [1193,32,22,21,.78],
	[1195,83,12,25,.79], [1200,133,8,31,.87], [1217,114,9,34,.8],
	[1221,169,8,27,.71], [1239,24,11,16,.71], [1263,55,19,25,.82],
	[1254,94,23,21,.83], [1295,116,24,19,.81], [1337,152,33,24,.88],
	[1352,194,28,22,.8], [1322,217,17,18,.79], [1253,245,15,14,.72],
	[1379,274,20,27,.85], [1295,303,21,15,.8], [1312,326,16,13,.8],
	[1328,365,17,22,.77], [1363,427,20,29,.85], [1382,460,15,25,.73],
	[972,246,26,12,.77], [949,217,10,13,.76], [1241,336,13,21,.85],
	[1234,362,7,19,.77], [1255,419,18,13,.81], [1190,439,15,7,.67],
	[1048,479,15,17,.75], [1017,513,14,9,.69], [1319,105,17,12,.66],
	# South gate and the vegetation growing in the fallen stones.
	[45,549,28,24,.82], [71,575,23,19,.83], [102,605,25,17,.82],
	[119,634,19,27,.78], [63,639,20,18,.78], [87,675,25,17,.83],
	[10,713,25,29,.82], [22,756,32,28,.9], [68,753,26,25,.81],
	[116,756,34,29,.84], [149,782,34,18,.78], [171,705,25,15,.81],
	[245,586,33,17,.76], [225,630,25,22,.81], [259,607,19,16,.75],
	[269,649,13,18,.72], [270,686,13,14,.71], [246,767,32,22,.79],
	[338,733,32,23,.79], [372,752,31,24,.85], [413,771,35,21,.87],
	[352,621,22,15,.81], [347,654,8,23,.74], [370,661,7,23,.89],
	[402,610,14,13,.75], [400,647,6,20,.79], [486,721,13,11,.72],
	[575,541,17,11,.72], [563,563,9,13,.77], [619,563,12,13,.73],
	[644,567,24,14,.76], [620,589,7,14,.8], [719,548,16,17,.83],
	[724,573,8,29,.84], [752,555,21,15,.79], [861,595,17,11,.78],
	[946,639,8,28,.8], [963,637,10,19,.77], [958,665,8,16,.74],
	[1008,621,14,19,.7], [1008,652,8,19,.72], [796,741,31,21,.82],
	[827,760,31,22,.87], [872,779,27,14,.75], [976,712,20,22,.76],
	[1007,752,34,23,.83], [1044,774,30,15,.77], [1077,605,22,17,.76],
	[1109,618,26,17,.81], [1124,691,23,15,.78], [1151,704,21,14,.81],
	[1176,622,19,16,.81], [1253,637,27,18,.82], [1293,615,26,17,.81],
	[1317,592,23,19,.75], [1366,607,20,17,.8], [1351,641,26,16,.86],
	[1324,681,26,19,.84], [1378,701,24,23,.79], [1359,740,35,25,.83],
	[1281,740,31,21,.82], [1224,721,30,22,.86], [1198,767,38,21,.81],
	[1132,771,25,17,.76],
]

# Web centres, radii, then local pull vector, phase and secondary deflection.
# The outer radius meets a fastening on the original timber or stone.
const WEBS := [
	# Upper courts.
	[413,265,49,45, 1.44,1.57,.24,.79],
	[478,248,19,29, .69,.84,.47,.46],
	[1862,124,28,38, 1.28,1.78,2.24,.61],
	[1763,161,15,20, .78,.95,2.6,.32],
	# Torn roof, west store room: upper V and the net on the next upright.
	[448,674,74,65, 1.1,3.48,1.43,1.1],
	[600,650,57,56, -.89,3.38,1.88,.91],
	[640,723,45,50, .47,2.33,2.15,.53],
	# Broken shelves and the strands stretching out to the door frame.
	[425,818,43,37, 2.66,-.62,1.75,.78],
	[183,778,24,33, 1.58,1.25,.2,.42],
	[165,873,30,52, .57,2.94,.53,.91],
	[182,940,35,22, -1.67,.48,.91,.62],
	[642,835,37,30, 1.72,-1.2,2.22,.66],
	[636,905,23,25, 1.03,1.02,2.61,.32],
	[308,1020,32,21, 1.11,.88,.88,.38],
]

# Left edge, seam height, width and drop to the last remaining thread.
# Short strips tucked under vines start below the top beam.
const PANELS := [
	[954,524,74,177], [897,586,27,159], [1680,535,76,187], [1789,594,26,138],
	[1125,714,22,128], [1170,695,63,127], [1240,699,17,102],
	[1506,741,37,109], [1552,725,16,105],
	[2050,651,51,143], [2329,649,50,133],
	[989,1197,60,156], [1650,1206,66,199],
	[1199,1204,26,100], [1236,1205,21,63], [1277,1211,10,28],
	[1455,1163,35,93], [1507,1203,16,95],
]

var _silk := ShaderMaterial.new()
var _cloth := ShaderMaterial.new()
var _wind_grid: Image

func _ready() -> void:
	if _background.texture.get_size() != PNG or _background.centered:
		push_warning("Check shrine artwork coordinates before using the wind layers.")
		set_process(false)
		return
	_surface.shader = preload("ivy.gdshader")
	_silk.shader = preload("silk.gdshader")
	_cloth.shader = preload("cloth.gdshader")
	var leaves := MeshInstance2D.new()
	leaves.name = "Foliage"
	leaves.texture = _background.texture
	leaves.material = _surface
	leaves.scale = Vector2.ONE * ART_SCALE
	var grid := Vector2.ONE * 2. / (STEP * ART_SCALE)
	# One sample every seven source pixels, including the outer mesh vertices.
	_wind_grid = Image.create(399, 227, false, Image.FORMAT_R8)
	leaves.mesh = _build_leaf_mesh(_wind_grid, CLUSTERS, grid, PNG)
	add_child(leaves)
	for spec: Array in WEBS:
		var area := Sprite2D.new()
		area.centered = false
		var c := Vector2(spec[0],spec[1])
		var r := Vector2(spec[2],spec[3])
		area.position = c-r
		area.texture = _background.texture
		area.region_enabled = true
		area.region_rect = Rect2(c-r,r*2.)
		area.material = _silk
		area.set_instance_shader_parameter(&"net", Vector4(c.x,c.y,r.x,r.y))
		area.set_instance_shader_parameter(&"pull", Vector4(spec[4],spec[5],spec[6],spec[7]))
		add_child(area)
	var banners := MeshInstance2D.new()
	banners.name = "Banners"
	banners.texture = _background.texture
	banners.mesh = _panels()
	banners.material = _cloth
	add_child(banners)
	_update_wind()

# A single indexed surface. Each strip has its own sewn edge and enough
# subdivisions for the bottom corners to move out of phase.
func _panels() -> ArrayMesh:
	var verts := PackedVector2Array()
	var data := PackedColorArray()
	var st := PackedVector2Array()
	var faces := PackedInt32Array()
	for spec: Array in PANELS:
		var seam := Vector2(spec[0],spec[1])
		var span := Vector2(spec[2],spec[3])
		var cols := maxi(8,ceili(2.*span.x/5.))
		var rows := maxi(8,ceili(1.2*span.y/5.))
		for row in rows+1:
			for col in cols+1:
				var k := verts.size()
				var ratio := Vector2(float(col)/cols,float(row)/rows)
				# Match the eight-bit coordinates sent in the vertex colour.
				ratio = (ratio*255.).round()/255.
				var p := seam + (ratio*Vector2(2.,1.2)-Vector2(.5,0.))*span
				verts.append(p)
				data.append(Color(ratio.x,ratio.y,span.y/255.,span.x/255.))
				st.append(p/PNG)
				if col<cols and row<rows:
					faces.append_array([k,k+1,k+cols+2,k,k+cols+2,k+cols+1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = data
	arrays[Mesh.ARRAY_TEX_UV] = st
	arrays[Mesh.ARRAY_INDEX] = faces
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

func _update_wind() -> void:
	var phase := _time / CYCLE
	_surface.set_shader_parameter(&"phase",phase)
	_silk.set_shader_parameter(&"phase",phase)
	_cloth.set_shader_parameter(&"phase",phase)
