extends "res://tools/start_menu_coast/fields.gd"
## Keep the original sea in R. G and B carry premultiplied phase and
## enclosure (window vs pier). A gives the soft reach of each lamp.
const PIER:=[
	[1043,671,6.3,9.2],[1224,642,5.8,8.9],[1406,734,8.7,12.5],
	[1625,727,7.2,10.4],[1841,727,7.6,11.2],
	[1499,633,5.1,7.4],[1697,647,5.9,8.3]]
const ROOMS:=[
	[1518,630,9.,6.5],[1724,644,10.,5.3],[1867,639,12.2,11.6],
	[2170,673,18.,15.],[2347,678,24.,20.],[2696,762,34.,26.]]

func build()->Image:
	image=Image.create_empty(960,540,false,Image.FORMAT_RGBA8)
	image.fill(Color(0,0,0,0))
	pool([0,208,316,212,312,255,322,266,371,281,381,294,411,295,420,307,475,317,506,292,570,297,648,298,693,322,706,350,673,380,609,406,493,441,475,421,425,417,389,452,435,460,370,489,323,476,274,495,244,522,232,504,168,540,0,540])
	ellipses(0,[[201,244,20,18,-1],[420,381,35,14,-1],[319,408,22,11,-1],[355,410,15,8,-1],[557,356,35,8,-1],[511,408,44,8,-1],[591,340,21,6,-1],[480,302,25,10,-1],[430,301,22,8,-1],[561,297,22,6,-1],[325,503,55,24,-1]],.35)
	for i in PIER.size():_lamp(PIER[i],i,false)
	for i in ROOMS.size():_lamp(ROOMS[i],i+PIER.size(),true)
	return image

func _lamp(a:Array,i:int,room:bool)->void:
	var center:=Vector2(a[0],a[1])/2.9
	var radii:=Vector2(a[2],a[3])/2.9
	var r:=ceili(3.7*maxf(radii.x,radii.y))
	var seed:=fposmod(.117+i*.618034,1.)
	for y in range(maxi(0,int(center.y)-r),mini(540,int(center.y)+r+1)):
		for x in range(maxi(0,int(center.x)-r),mini(960,int(center.x)+r+1)):
			var v:=((Vector2(x+.5,y+.5)-center)/radii).abs()
			var weight:=.62*exp(-1.09*v.length_squared())+.38*exp(-.32*v.length_squared())
			if room:
				var edge:=(v-Vector2(.72,.72)).max(Vector2.ZERO)
				weight=.89*exp(-2.41*edge.length_squared())+.11*exp(-.59*edge.length_squared())
			var c:=image.get_pixel(x,y)
			if weight<=maxf(c.a,.006):continue
			image.set_pixel(x,y,Color(c.r,weight*seed,weight if room else 0.,weight))
