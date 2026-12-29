# Run from repository root with mapbox-vector-tile, shapely 2 and numpy. Supply the 25 uncompressed OpenFreeMap z13 tiles under roads6/X-Y. See README.
import mapbox_vector_tile as m,glob,math,collections,struct,gzip,os
from shapely.geometry import LineString,box,Point
from shapely import STRtree
scale=40075016.7*math.cos(math.radians(30.91))/8192/4096
segments=set();names={};bounds=box(-10000,-10000,10000,10000)
for f in sorted(glob.glob("roads6/*")):
 x,y=map(int,f.split('/')[1].split('-'))
 source=m.decode(open(f,'rb').read(),default_options={'y_coord_down':True})
 for layer in ['transportation','transportation_name']:
  for feat in source.get(layer,{}).get('features',[]):
   props=feat['properties'];kind=props.get('class'); geom=feat['geometry']
   if 'LineString' not in geom['type']:continue
   for path in ([geom['coordinates']] if geom['type']=='LineString' else geom['coordinates']):
    pts=[(round(((x-5822.5)*4096+i)*scale),round(((y-3355.5)*4096+j)*scale)) for i,j in path]
    if layer.endswith('name'):
     name=props.get('name') or props.get('ref')
     if name and name.isascii():names.setdefault(name,[]).extend(pts)
     continue
    w={'minor':6,'service':5,'tertiary':9,'secondary':11,'primary':13,'trunk':14,'motorway':16}.get(kind)
    if not w:continue
    line=LineString(pts).simplify(1.7)
    for a,b in zip(line.coords,list(line.coords)[1:]):
     if not (-128<=a[0]/scale+4096*(5822.5-x)<=4224):continue
     n=max(1,math.ceil(math.dist(a,b)/100))
     for k in range(n):
      c,d=[tuple(round(u+(v-u)*t/n) for u,v in zip(a,b)) for t in (k,k+1)]
      if math.dist(c,d)>1 and bounds.intersects(LineString([c,d])):segments.add((*min(c,d),*max(c,d),w))
segments=sorted(segments)
print(len(segments),sum(math.dist(l[:2],l[2:4])for l in segments)/1000)
for name in names:
 if name in ('Ferozepur Road','Ferozpur Road','Chandigarh Road','NH44','Mall Road','Gill Road','Brown Road','Hambran Road','Sher Shah Suri Marg - GT Road'):
  print(name,names[name][:2],names[name][-2:])
import numpy as np,shapely
road=np.array(segments)
ls=shapely.linestrings(road[:,:4].reshape(-1,2,2))
tree=STRtree(ls)
cells=collections.defaultdict(list)
for i,(x,y,a,b,w) in enumerate(segments):
 cells[round((x+a)/500),round((y+b)/500)].append(i)
lots=collections.defaultdict(list)
from random import Random
rng=Random(250)
taken=set()
for i in sorted(range(len(ls)),key=lambda j:-segments[j][4]):
 x,y,a,b,w=segments[i]
 l=math.hypot(b-y,a-x)
 if l<21:continue
 for side in (-1,1):
  for n in range(int(l//20)):
   t=(n+.5)/int(l//20)
   u=round(x+(a-x)*t-side*(b-y)/l*(w/2+12))
   v=round(y+(b-y)*t+side*(a-x)/l*(w/2+12))
   if abs(u)>10000 or abs(v)>10000 or math.hypot(u+5746,v-2922)<42:continue
   cell=round(u/250),round(v/250)
   if len(lots[cell])>=35:continue
   k,h=round(u/10),round(v/10)
   if (k,h) in taken:continue
   pt=Point(u,v)
   q=tree.query(pt,predicate='dwithin',distance=17)
   if len(q) and min(shapely.distance(ls[q],pt)-road[q,4]*.5)<10:continue
   taken.update((k+di,h+dj)for di in range(-2,3) for dj in range(-2,3))
   lots[cell].append((u,v,round(math.atan2((a-x)*side,(b-y)*side)*1000)))
out=bytearray()
for cell in cells.keys()|lots.keys():
 out+=struct.pack('<bbHH',*cell,len(cells[cell]),len(lots[cell]))
 for i in cells[cell]:out+=struct.pack('<hhhhB',*segments[i])
 for lot in lots[cell]:out+=struct.pack('<hhh',*lot)
data=gzip.compress(out,mtime=0)
print(len(data),sum(map(len,lots.values())))
open('assets/streets.bin','wb').write(data)
print([s for s in segments if math.hypot(s[0]+5746,s[1]-2922)<53][:15])
