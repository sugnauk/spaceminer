"""Layouts of the five small stations: places on foot, joined by streets, no ride.
Run hulls.py first (it needs med.py, sheet0.py beside it, all in /tmp/w), then: python3 small.py [names]
K is half the medium stations' scale, so hull maps are hulls.pkl at every second tile."""
import sys; sys.path[:0]=['/tmp/w','/home/user/spaceminer/art/voxel/pipeline']
import med,sheet0 as sh,tube_plans as tp,pickle,random,json,collections,numpy as np
from PIL import Image,ImageDraw
from multiprocessing import Pool
HULL={k:v[::2,::2] for k,v in pickle.load(open('/tmp/w/hulls.pkl','rb')).items()}
F,INK,DIM,BG,S=sh.F,sh.INK,sh.DIM,sh.BG,sh.S
V=["armour","guns","pharmacy","law","bar","modules"]
DOCK=[(9,[(0,"@lifts")]),(11,[(0,"outfit outfit2 systems gear ordnance")]),(18,[(0,"@showfloor"),(30,"fleet modules yard @service")])]
DOCKUP=DOCK[::-1]
FLOOR=[(29,[(33,"@trade"),(0,"contracts hidden haulers law @lounge")])]
FLOORW=[(29,[(0,"contracts hidden haulers law @lounge"),(33,"@trade")])]
ST={}
# places: name on the map, x, y, w, strips. ways: points and width. sights: kind, x, y, w, h, label
ST["farwatch"]=dict(title="Farwatch",body="colony",grown="courts",court="The Telescope",look=dict(road=(98,90,80)),
 idea="A listening post. One street, with the great dish at the end of it.",
 places=[("Warden's Dock",14,106,62,DOCK,"wharf"),("Night Watch",92,84,60,[(11,[(0,"cafe noodles bar")]),(19,[(0,"@court @lounge")]),(16,[(0,"@square"),(0,"armour guns")]),(10,[(0,"pharmacy rations")])],"court"),("Listening Floor",10,66,75,FLOOR,"bazaar")],
 about=["Every lift, the ship shops and a ship on show.","Coffee, noodles and the bar round the Telescope. Guns, supplies and the open square.","Jobs, the ore market and the wardens' archive, under the dish."],
 ways=[(8,[(48,58),(48,66)]),(8,[(8,101),(88,101)]),(8,[(86,68),(86,146)]),(6,[(86,76),(156,76)]),(6,[(76,142),(86,142)]),(6,[(86,152),(86,142)]),(7,[(20,58),(84,58),(86,68)])],
 sights=[("dish",20,8,54,44,"The dish"),("masts",112,152,36,20,"Radio masts"),("garden",22,156,44,14,"Garden")])
ST["pale_reach"]=dict(title="Pale Reach",body="colony_b",grown="courts",court="The Relic",look={},
 idea="A diggers' camp. Everything stands round the open dig, and the Relic is in the middle of it.",
 places=[("Archfoot Dock",42,131,62,DOCK,"wharf"),("Diggers' Pot",99,74,46,[(11,[(0,"cafe noodles bar")]),(16,[(0,"@market")]),(11,[(0,"armour guns")]),(10,[(0,"pharmacy rations")])],"bazaar"),("Arch Floor",48,40,75,FLOOR,"court"),("Camp Green",11,80,34,[(24,[(0,"@square")]),(14,[(0,"@green")])],"court")],
 about=["Every lift, the ship shops and a ship on show.","One street of food, then guns and supplies.","Jobs, the ore market and relics just dug up.","Open ground between the tents, for festivals and card cups."],
 ways=[(8,[(50,76),(94,76),(94,123),(50,123),(50,76)]),(7,[(73,123),(73,131)]),(7,[(84,76),(84,70)]),(6,[(94,100),(99,100)]),(6,[(44,100),(50,100)])],
 courtat=(72,100),sights=[("dig",55,81,34,37,"The dig"),("arch",70,8,46,26,"Pale stones"),("garden",112,146,30,24,"Garden")])
ST["abandoned_works"]=dict(title="Abandoned Works",body="colony",grown="courts",court="The Toy Line",look=dict(homes=[(84,74,62),(70,72,74),(98,80,58),(60,62,68)]),
 idea="A dead factory people moved into. One long hall, with shops in the old machine bays.",
 places=[("The Long Hall",10,82,160,[(11,[(50,"cafe noodles bar"),(52,"outfit outfit2 systems gear ordnance"),(0,"armour guns")]),(21,[(50,"@market @court"),(52,"@showfloor"),(0,"@square @lounge")]),(29,[(50,"@trade @lounge"),(52,"fleet modules yard @lifts"),(0,"contracts hidden haulers law @lounge pharmacy rations")])],"wharf")],
 about=["Lifts, ship shops and ships on show in the middle. Food, the Toy Line and the ore market to the west. Guns, supplies, jobs and the open square to the east."],
 ways=[(7,[(90,82),(90,72),(14,72)]),(7,[(48,72),(48,60)]),(7,[(60,150),(60,160),(150,160),(150,150)])],
 sights=[("presses",10,12,32,38,"Dead presses"),("tower",54,12,32,42,"Cooling tower homes"),("drydock",74,166,60,13,"Shut repair yard"),("breakers",16,158,36,18,"Scrap yard"),("garden",106,74,60,6,"Roof garden")])
ST["broodfall"]=dict(title="Broodfall",body="swarm",grown="burrows",court="The Honey Falls",look={},big=V,
 idea="A nursery. Burrows lead in to one warm pool, where the resin falls.",
 places=[("Nest Landing",152,56,64,DOCK,"trade"),("Feeding Hollow",122,127,64,[(11,[(0,"cafe noodles grill bar")]),(14,[(0,"@market @lounge")]),(11,[(0,"armour guns")]),(10,[(0,"helmets pharmacy food2 rations bots")])],"nursery"),("Brood Floor",73,72,75,FLOOR,"trade")],
 about=["Every lift, the shell fitters and a ship on show.","Food round the warm end, then armour, guns and supplies.","Jobs and the ore market."],
 ways=[(8,[(152,66),(150,70),(150,92),(138,114)]),(8,[(164,100),(160,108),(138,114),(112,112),(98,103)]),(8,[(138,114),(140,128)]),(6,[(190,100),(190,166)])],
 courtat=(134,114),courtr=12,sights=[("hatchery",122,40,26,24,"Hatchery"),("cradle",202,104,24,28,"Ship cradle"),("vats",66,112,28,28,"Vats"),("hatchery",86,148,26,16,"Nursery"),("vats",197,140,24,26,"Vats")])
ST["ironwake"]=dict(title="Ironwake",body="clans",grown="hold",court="The Longship",look={},
 idea="A mining camp. The old ore rails run from the dock in the bow to the shaft, and the street follows them.",
 places=[("Belt Dock",54,98,62,DOCK,"yards"),("The Grindstone",142,84,72,[(11,[(0,"cafe noodles grill bar")]),(19,[(0,"@court @square")]),(11,[(0,"armour guns threads barber")]),(10,[(0,"helmets pharmacy food2 rations bots")])],"mess"),("Weigh House",142,42,75,FLOORW,"yards")],
 about=["Every lift, the ship shops and a ship on show.","Four places to eat round the Longship, then armour, guns, clothes and the open square.","Jobs, the ore market and the hauliers."],
 ways=[(9,[(116,116),(124,114),(133,102),(134,84),(140,78),(214,78)]),(6,[(134,100),(142,100)]),(6,[(116,130),(142,130)])],
 rails=[(116,116),(124,114),(133,102),(134,84),(140,78),(214,78)],
 sights=[("shaft",220,62,23,32,"The shaft"),("breakers",217,104,26,26,"Breakers"),("dish",164,14,36,22,"Winding gear"),("smelter",222,30,20,24,"Ore bins"),("breakers",24,112,24,18,"Old warship's bow")])
def bd(m,iterations):
    """Everything within this many tiles, as a square."""
    r=iterations; c=np.pad(np.cumsum(np.cumsum(np.pad(m,r).astype(int),0),1),((1,0),(1,0))); k=2*r+1; h,w=m.shape
    p=np.pad(c,((0,r),(0,r)),mode="edge"); return (p[k:k+h,k:k+w]-p[:h,k:k+w]-p[k:k+h,:w]+p[:h,:w])>0
def build(n):
    P=ST[n]; H=HULL[P["body"]]; hh,ww=H.shape; big=P.get("big",med.BIG); err=[]
    L=dict(body=n,shops={},stores={},raised={},spots={},areas=[]); med.ERR.clear()
    for i,(nm,x,y,w,strips,q) in enumerate(P["places"]):
        _,h=med.area(i,L,"",w,strips,big); L["areas"].append((x,y,w,h))
    err+=med.ERR; med.ERR.clear()
    A=L["areas"]; g=np.full(H.shape," "); g[H]="h"; way=np.zeros(H.shape,bool); Y,X=np.mgrid[0:hh,0:ww]+.5
    for w,pts in P["ways"]:
        for a,b in zip(pts,pts[1:]):
            a,b=np.array(a,float),np.array(b,float); m=max(2,int(np.hypot(*(b-a))*2))
            for t in np.linspace(0,1,m): c=a+(b-a)*t; way|=np.hypot(X-c[0],Y-c[1])<w/2
    area=np.zeros(H.shape,bool); ap=np.zeros(H.shape,bool)
    for i,(x,y,w,h) in enumerate(A):
        if x<0 or y<0 or x+w>ww or y+h>hh or not H[y:y+h,x:x+w].all(): err.append((P["places"][i][0],"off hull",x,y,w,h))
        if area[y:y+h,x:x+w].any(): err.append((P["places"][i][0],"overlap"))
        area[y:y+h,x:x+w]=True; ap[max(0,y-1):y+h+1,max(0,x-1):x+w+1]=True
    if "courtat" in P: c=P["courtat"]; r=P.get("courtr",10); way|=np.hypot(X-c[0],Y-c[1])<r; court=c
    else: i,x,y=L["court"]; court=(A[i][0]+x,A[i][1]+y)
    if n=="pale_reach":   # a ramp down each side of the dig to the Relic
        for (x,y,w,h) in((69,78,6,14),(69,108,6,14)): way[y:y+h,x:x+w]=True
    way&=~area
    if (way&~H).any(): err.append(("way off hull",int((way&~H).sum())))
    way&=H; sights=[]; used=~H|ap|way
    for k,x,y,w,h,lab in P["sights"]:
        if not H[y:y+h,x:x+w].all(): err.append((lab,"off hull"))
        if ap[y:y+h,x:x+w].any() or (way[y:y+h,x:x+w].any() and k!="dig"): err.append((lab,"on a way or place"))
        used[y:y+h,x:x+w]=True; sights.append([k,x,y,w,h])
    p2=np.pad(way,1); used|=p2[2:,1:-1]|p2[:-2,1:-1]|p2[1:-1,2:]|p2[1:-1,:-2]
    used|=~bd(way|area,iterations=24)
    lay=dict(areas=A,quarters=[p[5] for p in P["places"]],grown=P["grown"],neon=(0,0) if P["grown"]!="courts" else (.1,.08),court=1)
    blocks,ex=tp.grown(lay,random.Random(n),used.copy(),g,area)
    g[H&(g=="h")&bd(way|area,iterations=24)]=":"; g[way]="r"
    for k,x,y,w,h in sights:
        m=np.zeros(H.shape,bool); m[y:y+h,x:x+w]=True; g[m&~way]="S"
    shops,spots={},[]
    for i,(ax,ay,aw,ah) in enumerate(A):
        g[ay:ay+ah,ax:ax+aw]="="
        for x,y,w,h in L["raised"][i]: g[ay+y:ay+y+h,ax+x:ax+x+w]="abcd"[i]
        for z,(x,y,sd) in L["shops"][i].items(): shops[z]=[ax+x,ay+y,sd,10 if z in big else 8,6]
        spots+=[[k,ax+x,ay+y,w,h] for k,x,y,w,h in L["spots"][i]]
    q=dict(size=[ww,hh],areas=[list(a) for a in A],names=[p[0] for p in P["places"]],shops=shops,stores={},spots=spots,sights=sights,court=list(court),lifts=[[A[0][0]+a,A[0][1]+b] for a,b in L["lifts"]],line=[],blocks=blocks,rows=["".join(r) for r in g],**ex)
    if "square" in L: i,x,y,w,h=L["square"]; q["squares"]=[[A[i][0]+x,A[i][1]+y,w,h,i]]
    e=np.pad(way,2); near=np.zeros_like(way)
    for a in range(5):
        for b in range(5): near|=e[a:a+hh,b:b+ww]
    walk=way|area|(near&ap)
    for x,y,_,w,h in shops.values(): walk[y:y+h,x:x+w]=False
    fronts={z:(x+w//2,y+h if s=="n" else y-1) for z,(x,y,s,w,h) in shops.items()}
    lx,ly=q["lifts"][2]; D=bfs(walk,(int(lx),int(ly)+2)); far={z:D.get(p) for z,p in fronts.items()}
    for z,v in far.items():
        if v is None: err.append((z,"can't be reached"))
    ok={z:v/4.33 for z,v in far.items() if v}; worst=max(ok,key=ok.get)
    want=set("contracts hidden haulers law cafe noodles bar armour guns pharmacy rations outfit outfit2 systems gear ordnance fleet modules yard".split())
    if n in("ironwake","broodfall"): want|=set("grill helmets food2 bots".split())
    if want-set(shops): err.append(("missing",want-set(shops)))
    print(n,H.shape,"areas",[a[2:] for a in A],"walk",int(walk.sum()),"homes",len(blocks),"farthest",worst,round(ok[worst]),"s, middle",round(sorted(ok.values())[len(ok)//2]),"s"); [print("   ",e) for e in err]
    q["secs"]=round(ok[worst]); return q
def bfs(walk,s):
    import heapq; D={s:0}; Q=[(0,s)]
    while Q:
        d,(x,y)=heapq.heappop(Q)
        if d>D[(x,y)]: continue
        for a,b in((1,0),(-1,0),(0,1),(0,-1),(1,1),(1,-1),(-1,1),(-1,-1)):
            u,v=x+a,y+b
            if 0<=v<walk.shape[0] and 0<=u<walk.shape[1] and walk[v,u]:
                e=d+(1.414 if a and b else 1)
                if e<D.get((u,v),1e9): D[(u,v)]=e; heapq.heappush(Q,(e,(u,v)))
    return D
def now(n):
    """How far the farthest shop is today, on foot from the middle of the docks."""
    j=json.load(open(f'/home/user/spaceminer/godot/src/stations/layouts/{n}.json')); walk=np.array([[c not in ' BM' for c in r.ljust(j['size'][0])] for r in j['rows']]); out=[]
    fr=[]
    for v in j['shops'].values():
        w,h=(v[3:5] if len(v)>4 else (8,5)); walk[v[1]:v[1]+h,v[0]:v[0]+w]=False; fr.append((v[0]+w//2,v[1]+h if v[2]=="n" else v[1]-1))
    for d in j['docks'][1:3]:
        a=np.radians(d[2]); p=(int(d[0]-7*np.cos(a)),int(d[1]-7*np.sin(a))); D=bfs(walk,p); out.append(round(max(D.get(f,0) for f in fr)/4.33))
    return out
import msheet
SL={}
def one(n):
    q=build(n); P=ST[n]; LK={**msheet.LOOK[P["body"]],**P["look"]}; LK.update(bed=tuple(min(255,int(v*1.25)+16) for v in LK["road"]),stops=msheet.COL+[(150,225,150)],round=P["body"]=="swarm",court=P["court"],ban=[])
    q["line"]=[(-90,-90),(-91,-90)]; sh.NICE["decor"]="Decor"; im=sh.paint(q,LK); d=ImageDraw.Draw(im); q["line"]=[]
    # lamps along the streets, and Ironwake's rails
    w=np.array([list(r) for r in q["rows"]])=="r"; r=random.Random(3)
    for y in range(1,w.shape[0]-1,1):
        for x in range(1,w.shape[1]-1):
            if w[y,x] and not w[y-1:y+2,x-1:x+2].all() and (x*3+y*5)%11==0: d.ellipse((x*S-3,y*S-3,x*S+13,y*S+13),fill=(255,214,140))
    if "rails" in P:
        for o in(-9,9): d.line([(x*S+o,y*S+o*.4) for x,y in P["rails"]],fill=(60,46,40),width=5,joint="curve")
    W=2000;M=40; I=Image.new("RGB",(W,4000),BG); D=ImageDraw.Draw(I); y=26
    D.text((M,y),P["title"],font=F(54),fill=INK); y+=74; D.text((M,y),P["idea"],font=F(30,0),fill=DIM); y+=54
    D.text((M,y),"Farthest shop from the lifts: %d s on foot, today up to %d s."%(q["secs"],max(now(n))),font=F(27),fill=INK); y+=52
    k=min((W-2*M)/im.width,1750/im.height); t=im.resize((int(im.width*k),int(im.height*k)),Image.LANCZOS); x0=(W-t.width)//2; I.paste(t,(x0,y)); z=S*k
    for i,(ax,ay,aw,ah) in enumerate(q["areas"]): msheet.lab(D,x0+(ax+aw/2)*z,y+ay*z-4,"%d  %s"%(i+1,q["names"][i]),LK["stops"][i],F(28))
    for s in P["sights"]:
        cy=s[2]+(s[4]/2 if s[0]!="dig" else 7); msheet.lab(D,x0+(s[1]+s[3]/2)*z,y+cy*z,s[5],INK,F(20))
    y+=t.height+24; c=len(q["areas"]); cw=(W-2*M-30*(c-1))//c; yy=y
    for i in range(c):
        x=M+i*(cw+30); D.text((x,y),"%d  %s"%(i+1,q["names"][i]),font=F(28),fill=LK["stops"][i]); ln="";ty=y+42
        for wd in P["about"][i].split()+[None]:
            if wd is None or D.textlength(ln+" "+wd,font=F(25,0))>cw: D.text((x,ty),ln.strip(),font=F(25,0),fill=DIM); ty+=33; ln=wd or ""
            else: ln+=" "+wd
        yy=max(yy,ty)
    I=I.crop((0,0,W,yy+30)); I.save(f"/tmp/w/out/{n}.jpg",quality=88); json.dump({k:(v if k!="secs" else v) for k,v in q.items()},open(f"/tmp/w/out/{n}.json","w"),separators=(",",":"),default=int)
if __name__=="__main__":
    with Pool(4) as p: p.map(one,sys.argv[1:] or list(ST),1)
