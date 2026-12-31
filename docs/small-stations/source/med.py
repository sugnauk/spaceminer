"""Layouts of the fourteen medium stations, from strips. python3 med.py [names]: checks, draws a quick plan."""
import sys,pickle; sys.path.insert(0,'/home/user/spaceminer/art/voxel/pipeline'); sys.path.insert(0,'/tmp/w')
import tube_plans as tp, numpy as np
NORTH={"haulers","law","contracts","hidden","cafe","noodles","grill","bar","threads","barber","armour","guns","outfit","outfit2","paint","systems","ordnance","gear"}
ERR=[]
def chk(ok,m):
    if not ok: ERR.append(m)
BIG=["systems","modules","armour","pharmacy","law"]
def area(i,L,plat,w,strips,big):
    """strips: [height, [[width or 0, "what stands in it"], ...]], north to south"""
    l,t,r,b=(5 if plat=="W" else 1),(9 if plat=="N" else 1),(6 if plat=="E" else 1),(6 if plat=="S" else 1)
    y=t; L["raised"][i]=[]; sp=L["spots"].setdefault(i,[]); sh=L["shops"].setdefault(i,{})
    for h,cells in strips:
        room=w-l-r-2*(len(cells)-1); auto=[c for c in cells if not c[0]]; rest=room-sum(c[0] for c in cells); x=l
        for cw,what in cells:
            cw=cw or rest//len(auto); chk(cw>0,(L["body"],i,what))
            L["raised"][i].append((x,y,cw,h)); tk=what.split(); n=[z for z in tk if z in NORTH]; s=[z for z in tk if z[0]!="@" and z not in NORTH]; at=[z[1:] for z in tk if z[0]=="@"]
            for row,yy,sd in((n,y+2,"n"),(s,y+h-7,"s")):
                if not row: continue
                ws=[10 if z in big else 8 for z in row]; g=(cw-sum(ws))/(len(row)+1); chk(g>=.7,("tight",i,row,cw,sum(ws))); a=x+g
                for z,ww in zip(row,ws): sh[z]=(int(round(a)),yy,sd); a+=ww+g
            y0,y1=y+(10 if n else 1),y+h-(9 if s else 1)
            fix={"court":22,"square":26,"trade":31}; k=[q for q in at if q not in fix]; free=cw-2-sum(fix.get(q,0) for q in at); a=x+1
            for q in at:
                d=fix.get(q) or free//max(1,len(k)); hh=y1-y0
                if q=="lifts": L["lifts"]=[(round(x+cw*(j+.5)/5),y+4) for j in range(5)]
                elif q=="court": chk(hh>=17,("court",i,hh)); L["court"]=(i,a+11,(y0+y1)//2)
                elif q=="square": chk(hh>=14,("square",i,hh)); L["square"]=(i,a+1,(y0+y1)//2-7,24,14)
                elif q.startswith("store_"):
                    z=q[6:]; sw,sd=(32,19) if z=="armour" else (28,17); chk(hh>=sd and d>=sw,(i,q,d,hh)); L["stores"].setdefault(i,{})[z]=(a+(d-sw)//2,y0,sw,sd)
                elif q=="trade":
                    d=31; chk(hh>=27,(i,"trade",hh)); sp.append((q,a,y0+(hh-27)//2,29,27))
                else:
                    if q=="trade": chk(d>=29 and hh>=27,(i,"trade",d,hh)); q=(q,a+(d-29)//2,y0+(hh-27)//2,29,27)
                    else: chk(hh>=5,(i,q,hh)); q=(q,a,y0,d,hh)
                    sp.append(q)
                a+=d
            x+=cw+2
        y+=h+2
    return w,y-2+b
PL={180:"N",0:"S",90:"W",-90:"E"}
def make(body,seed,look,grown,quarters,kinds,names,stops,via,rooms,sights,open=(),big=BIG,**kw):
    """stops: x, y, way, straight before, after, how far the area sits off the middle"""
    L=dict(body=body,seed=seed,look=look,grown=grown,neon=(0,0) if grown!="courts" else (.1,.08),quarters=quarters,kinds=kinds,names=names,via=via,open=list(open),sights=[list(s) for s in sights],big=big,shops={},stores={},raised={},spots={},plots={},areas=[],stops=[])
    for i,(x,y,d,a,b,off) in enumerate(stops):
        w,h=area(i,L,PL[d],*rooms[i],big)
        ax,ay={180:(x-w//2+off,y+3),0:(x-w//2+off,y-3-h),90:(x+3,y-h//2+off),-90:(x-3-w,y-h//2+off)}[d]
        L["areas"].append((ax,ay,w,h)); L["stops"].append((x,y,d,-1,a,b))
    L["bad"]=ERR[:]; ERR.clear(); L.update(kw); return L
P,E_,S_="port","exchange","shops"
ST={}
# ---------------------------------------------------------------- Concord: 499 x 394
ST["highbank"]=make("concord",41,"glass","courts",["wharf","bazaar","court"],[P,S_,E_],
 [["Vault Dock","The Vault Dock","Your ship · shipworks"],["Gilt Arcade","The Gilt Arcade","Clothes · armour · guns · food"],["Counting Floor","The Counting Floor","Contracts · ore and cargo"]],
 [(215,322,180,50,50,0),(215,72,0,62,62,0),(392,190,90,34,34,0)],
 [[(112,274),(78,196),(112,118)],[(326,104)],[(342,282)]],
 [(96,[(9,[(0,"@lifts")]),(12,[(0,"outfit outfit2 paint systems gear ordnance")]),(24,[(30,"fleet modules @service"),(0,"yard @showfloor")])]),
  (104,[(11,[(0,"threads barber armour guns"),(0,"cafe noodles grill bar")]),(19,[(0,"@lounge @court @square")]),(10,[(0,"helmets bots decor pharmacy food2 rations")])]),
  (62,[(11,[(0,"contracts hidden")]),(29,[(33,"@trade"),(20,"@lounge")]),(17,[(0,"haulers law @green")])])],
 [[0,"vaults",96,200,30,34],[0,"garden",96,146,18,32],[1,"vaults",276,92,30,16],[2,"vaults",318,226,34,22],[2,"berths",424,226,38,26]])
ST["aurora"]=make("concord",43,"glass","courts",["wharf","court","bazaar"],[P,"food",E_],
 [["Veil Landing","The Veil Landing","Your ship · shipworks"],["Lightfall Terrace","The Lightfall Terrace","Cafés · clothes · guns"],["Long Dusk","The Long Dusk Rooms","Contracts · clinic · cargo"]],
 [(384,226,90,42,42,0),(94,190,-90,36,36,0),(216,70,0,66,66,0)],
 [[(352,300),(262,268),(180,280),(118,262)],[(112,112)],[(322,96),(376,150)]],
 [(78,[(11,[(0,"outfit outfit2 paint systems gear ordnance")]),(9,[(0,"@lifts")]),(24,[(0,"@showfloor")]),(18,[(0,"fleet modules yard @service")])]),
  (56,[(11,[(0,"cafe noodles grill bar")]),(20,[(0,"@court @market")]),(20,[(0,"@green pharmacy food2 rations")])]),
  (110,[(11,[(0,"threads barber armour guns"),(0,"contracts hidden")]),(29,[(0,"@square @lounge"),(50,"@trade @green")]),(10,[(0,"helmets bots decor"),(0,"haulers law")])])],
 [[0,"lightfall",218,286,44,24],[0,"garden",290,226,34,26],[1,"lightfall",122,100,30,28],[2,"garden",282,46,34,24],[2,"lightfall",330,126,28,28]])
ST["glacier"]=make("concord",47,"ice","courts",["wharf","bazaar","court"],[P,E_,S_],
 [["Shelf Dock","The Shelf Dock","Your ship · shipworks"],["Cold Exchange","The Cold Exchange","Contracts · ice and cargo"],["The Thaw","The Thaw","Hot food · warm clothes · guns"]],
 [(108,214,-90,40,40,0),(250,60,0,42,42,0),(300,250,180,56,56,0)],
 [[(134,122),(178,100)],[(330,88),(362,140),(410,178),(388,232)],[(214,274),(174,296),(128,286)]],
 [(76,[(9,[(0,"@lifts")]),(12,[(0,"outfit outfit2 paint systems gear ordnance")]),(18,[(0,"@showfloor")]),(18,[(0,"fleet modules yard @service")])]),
  (72,[(11,[(0,"contracts hidden haulers law")]),(29,[(33,"@trade"),(0,"@square")])]),
  (92,[(22,[(0,"cafe noodles @lounge"),(28,"@court"),(0,"grill bar @lounge")]),(24,[(0,"threads barber @green food2 rations"),(0,"armour guns @market helmets bots"),(26,"@lounge decor pharmacy")])])],
 [[0,"iceworks",150,120,34,24],[0,"garden",176,64,30,24],[1,"iceworks",356,82,32,28],[1,"dish",424,130,24,26],[1,"iceworks",352,178,30,24],[2,"garden",196,298,30,22],[2,"iceworks",146,238,28,28]])
ST["ember"]=make("concord",53,"rust","courts",["wharf","bazaar","wharf"],[P,S_,E_],
 [["Claim Dock","The Claim Dock","Your ship · shipworks"],["Warm Seam","The Warm Seam","Canteens · clothes · guns"],["The Cut","The Cut","Contracts · ore and cargo"]],
 [(214,78,0,52,52,0),(396,186,90,48,48,0),(168,300,180,38,38,0)],
 [[(308,100),(372,108)],[(388,280),(330,304),(270,262),(226,284)],[(92,268),(104,196),(76,150),(118,98)]],
 [(92,[(12,[(0,"outfit outfit2 paint systems gear ordnance")]),(18,[(0,"@showfloor")]),(18,[(0,"@service fleet modules yard")]),(9,[(0,"@lifts")])]),
  (64,[(34,[(0,"cafe noodles grill bar @market food2 rations pharmacy")]),(20,[(0,"@court @green")]),(26,[(0,"threads barber armour guns @lounge helmets bots decor")])]),
  (80,[(29,[(33,"@trade"),(0,"contracts hidden haulers law @lounge")]),(18,[(0,"@square @lounge")])])],
 [[0,"thecut",316,102,42,34],[1,"thecut",330,322,0,0],[1,"breakers",286,276,32,26],[2,"thecut",118,216,40,36],[2,"breakers",36,148,30,28],[2,"drydock",128,102,20,36]])
# ---------------------------------------------------------------- Clans: 512 x 307
ST["anvil"]=make("clans",59,"rust","hold",["yards","mess","yards"],[P,S_,E_],
 [["Slag Dock","The Slag Dock","Your ship · shipworks"],["Works Lane","The Works Lane","Armour · guns · canteens"],["Smelter Floor","The Smelter Floor","Contracts · ore and cargo"]],
 [(378,68,0,54,54,0),(330,236,180,70,70,0),(106,232,-90,28,28,0)],
 [[(454,92),(450,170),(438,218)],[(214,266),(160,284),(124,284)],[(140,186),(210,204),(282,190),(286,100)]],
 [(100,[(12,[(0,"outfit outfit2 paint systems gear ordnance")]),(18,[(34,"@service"),(0,"@showfloor")]),(9,[(0,"fleet modules yard")]),(9,[(0,"@lifts")])]),
  (130,[(36,[(36,"@store_armour"),(0,"guns threads barber cafe noodles grill bar @market @square helmets pharmacy food2 rations bots")])]),
  (66,[(11,[(0,"contracts hidden")]),(29,[(33,"@trade"),(0,"@court")]),(9,[(0,"haulers law")])])],
 [[0,"smelter",422,20,40,34],[0,"smelter",456,190,28,30],[1,"stokers",214,222,38,26],[2,"breakers",170,216,34,26],[2,"smelter",294,130,40,34],[2,"slip",262,50,34,28]])
ST["cinder"]=make("clans",61,"rust","hold",["yards","yards","mess"],[P,E_,"food"],
 [["Ash Landing","The Ash Landing","Your ship · shipworks"],["Fire Floor","The Fire Floor","Contracts · ore and cargo"],["Feast Ground","The Feast Ground","One long table · armour · guns"]],
 [(230,262-24,180,46,46,0),(322,122,-90,34,34,0),(404,150,90,50,50,0)],
 [[(150,258),(108,228),(134,192),(220,196),(306,190)],[(340,56),(384,52)],[(384,236),(318,222)]],
 [(84,[(9,[(0,"@lifts")]),(12,[(0,"outfit outfit2 paint systems gear ordnance")]),(27,[(0,"@showfloor fleet modules yard")])]),
  (62,[(11,[(0,"contracts hidden")]),(29,[(33,"@trade"),(20,"@yard")]),(18,[(0,"haulers law @lounge")])]),
  (76,[(12,[(0,"cafe noodles grill bar")]),(34,[(0,"@court @market")]),(24,[(0,"@square @green")]),(28,[(0,"threads barber armour guns @lounge helmets pharmacy food2 rations bots")])])],
 [[0,"burning",60,214,34,30],[0,"burning",164,204,40,24],[1,"stokers",348,60,34,26],[1,"tower",272,30,24,28],[2,"burning",340,150,38,32],[2,"reactor",420,234,32,28],[2,"breakers",346,240,30,26]])
ST["foundry"]=make("clans",67,"rust","hold",["yards","mess","yards"],[P,S_,E_],
 [["Slipways","The Slipways","Your ship · every ship shop"],["Rivet Row","Rivet Row","Food · armour · guns"],["Keel Office","The Keel Office","Contracts · ore and cargo"]],
 [(190,226,180,66,66,0),(330,62,0,46,46,0),(416,204,90,34,34,0)],
 [[(84,232),(74,214),(110,190),(200,184),(270,170),(268,96)],[(444,74),(452,120),(420,146)],[(396,270),(330,286),(284,240)]],
 [(130,[(9,[(0,"@lifts")]),(33,[(0,"outfit outfit2 paint systems gear ordnance @showfloor fleet modules yard"),(30,"@service")])]),
  (88,[(11,[(0,"cafe noodles grill bar threads barber armour guns")]),(19,[(0,"@square @court @lounge")]),(10,[(0,"helmets pharmacy food2 rations bots")])]),
  (64,[(11,[(0,"contracts hidden"),(0,"@lounge")]),(29,[(33,"@trade"),(0,"@yard")]),(17,[(0,"haulers law")])])],
 [[0,"slip",28,214,38,28],[0,"slip",130,192,0,0],[0,"slip",210,190,44,26],[1,"drydock",284,92,20,36],[1,"slip",392,84,36,30],[2,"breakers",340,240,32,26],[2,"printers",284,190,36,26],[2,"slip",446,244,38,30]])
# ---------------------------------------------------------------- Swarm: 473 x 425
VB=["armour","guns","pharmacy","law","bar","modules"]
ST["keth"]=make("swarm",71,"hive","burrows",["trade","nursery","trade"],[P,"food",E_],
 [["Shell Dock","The Shell Dock","Your ship · shell fitters"],["Loom Gallery","The Loom Gallery","Food · armour · guns"],["Resin Floor","The Resin Floor","Contracts · ore and cargo"]],
 [(394,190,90,44,44,0),(276,300,180,52,52,0),(238,140,0,36,36,0)],
 [[(390,286)],[(204,292),(158,262),(150,206),(168,150)],[(318,122),(380,132)]],
 [(64,[(11,[(0,"outfit outfit2 systems gear ordnance")]),(9,[(0,"@lifts")]),(22,[(0,"@showfloor")]),(18,[(0,"fleet modules yard @service")])]),
  (96,[(12,[(0,"cafe noodles grill bar armour guns")]),(20,[(0,"@market @court"),(34,"@green")]),(10,[(0,"helmets pharmacy food2 rations bots")])]),
  (66,[(11,[(0,"contracts hidden"+""),(0,"@lounge")]),(29,[(33,"@trade"),(26,"@lounge haulers law")])])],
 [[0,"resin",356,244,32,28],[1,"resin",226,254,34,26],[1,"vats",116,206,28,26],[1,"resin",174,196,34,28],[2,"cradle",300,140,24,34],[2,"resin",332,76,34,28],[2,"vats",396,118,30,22]],big=VB)
ST["silith"]=make("swarm",73,"hive","burrows",["nursery","trade","trade"],[P,S_,E_],
 [["Glass Landing","The Glass Landing","Your ship · shell fitters"],["Horn Terraces","The Horn Terraces","Food · armour · guns"],["Quiet Floor","The Quiet Floor","Contracts · ore and cargo"]],
 [(318,298,180,44,44,0),(140,62,0,50,50,0),(330,146,0,38,38,0)],
 [[(226,308),(152,268),(136,206),(40,176),(22,128),(46,84)],[(214,96),(262,144)],[(412,166),(424,226),(396,290)]],
 [(84,[(9,[(0,"@lifts")]),(12,[(0,"outfit outfit2 systems gear ordnance")]),(22,[(0,"@showfloor"),(32,"@service")]) ,(9,[(0,"fleet modules yard")])]),
  (84,[(10,[(0,"cafe noodles grill bar armour guns")]),(8,[(0,"@promenade")]),(10,[(0,"helmets pharmacy food2 rations bots")])]),
  (68,[(11,[(0,"contracts hidden"),(0,"@green")]),(29,[(33,"@trade"),(26,"@court")]),(9,[(0,"haulers law")])])],
 [[0,"glass",222,262,40,28],[0,"glass",150,180,34,34],[1,"glass",236,110,34,18],[2,"glass",386,190,30,34],[2,"cradle",430,240,24,34],[2,"glass",350,250,32,26]],big=VB)
ST["vharr_gate"]=make("swarm",79,"hive","burrows",["trade","nursery","trade"],[P,"food",E_],
 [["Customs Maw","The Customs Maw","Your ship · where outsiders land"],["Sap Claw","The Sap Claw","Food and drink"],["Weighing Floor","The Weighing Floor","Contracts · cargo · armour · guns"]],
 [(388,224,90,44,44,0),(154,366,180,28,28,0),(246,152,0,54,54,0)],
 [[(380,306),(320,332),(238,334)],[(98,338),(100,296),(146,256),(150,204),(180,162)],[(346,150)]],
 [(70,[(9,[(0,"@lifts")]),(12,[(0,"outfit outfit2 systems gear ordnance")]),(20,[(0,"@showfloor")]),(18,[(0,"@service fleet modules yard")])]),
  (58,[(20,[(0,"cafe noodles grill bar @market")])]),
  (96,[(11,[(0,"contracts hidden haulers law"),(24,"armour guns")]),(29,[(33,"@trade"),(0,"@court @lounge")]),(10,[(0,"helmets pharmacy food2 rations bots")])])],
 [[0,"scanner",346,200,34,30],[0,"scanner",340,344,34,20],[0,"vats",262,298,28,26],[1,"vats",160,216,28,26],[1,"scanner",196,176,36,26],[2,"hatchery",346,106,34,24],[2,"cradle",330,170,24,34],[2,"scanner",412,130,30,26]],big=VB)
# ---------------------------------------------------------------- Independent: 359 x 370 and 305 x 466
ST["haven"]=make("colony",83,"sand","courts",["wharf","court","bazaar"],[P,E_,S_],
 [["Pithead Dock","The Pithead Dock","Your ship · shipworks"],["Shaft Floor","The Shaft Floor","Contracts · ore and cargo"],["Haven Square","Haven Square","Every shop front in town"]],
 [(272,214,90,42,42,0),(134,300,180,52,54,0),(90,76,0,56,56,0)],
 [[(262,286),(226,306)],[(58,282),(52,244),(70,190),(34,146),(20,104)],[(166,104),(178,150),(236,152)]],
 [(76,[(9,[(0,"@lifts")]),(11,[(0,"outfit outfit2 paint systems gear ordnance")]),(20,[(0,"@showfloor")]),(18,[(0,"fleet modules yard @service")])]),
  (92,[(29,[(33,"@trade"),(0,"contracts hidden haulers law @lounge")]),(12,[(0,"@green"),(0,"@market")])]),
  (104,[(11,[(0,"cafe noodles grill bar threads barber armour guns")]),(20,[(0,"@market @square @court @green")]),(10,[(0,"helmets bots decor pharmacy food2 rations")])])],
 [[0,"shaft",196,246,40,32],[1,"shaft",84,206,36,34],[1,"garden",92,250,26,30],[2,"garden",20,162,24,26],[2,"breakers",196,170,32,28],[2,"garden",126,120,26,24]])
ST["eidolon"]=make("colony",89,"neon","courts",["court","bazaar","court"],[P,S_,E_],
 [["Fold Landing","The Fold Landing","Your ship · shipworks"],["Lodging Hall","The Lodging Hall","Food · armour · guns"],["Order's House","The Order's House","Contracts · relics and cargo"]],
 [(84,190,-90,40,40,0),(124,70,0,40,40,0),(264,204,90,36,36,0)],
 [[(66,108)],[(172,96),(146,138),(138,194),(176,236),(210,196),(236,152)],[(252,284),(196,316),(112,302)]],
 [(76,[(9,[(0,"@lifts")]),(12,[(0,"outfit outfit2 systems gear ordnance")]),(18,[(0,"@showfloor")]),(18,[(0,"fleet modules yard @service")])]),
  (92,[(11,[(0,"cafe noodles bar armour guns")]),(18,[(0,"@square @lounge @green")]),(10,[(0,"pharmacy rations")])]),
  (66,[(11,[(0,"contracts hidden"),(0,"@lounge")]),(29,[(33,"@trade"),(0,"@court")]),(17,[(0,"haulers law @green")])])],
 [[1,"fold",152,170,30,40],[1,"fold",212,140,26,28],[2,"fold",150,264,40,30],[2,"garden",62,304,30,28],[2,"dish",218,316,26,26],[2,"garden",286,262,28,26]])
ST["crossroads"]=make("colony_b",97,"neon","courts",["wharf","court","bazaar"],[P,E_,S_],
 [["Four Lanes Dock","The Four Lanes Dock","Your ship · shipworks"],["Halfway Floor","The Halfway Floor","Contracts · ore and cargo"],["Long Market","The Long Market","Food · clothes · armour · guns"]],
 [(188,388,180,46,46,0),(82,230,-90,36,36,0),(204,112,90,64,64,0)],
 [[(104,356),(76,300)],[(112,140),(138,72),(174,34),(198,34)],[(206,220),(150,262),(150,306),(214,334),(250,370)]],
 [(76,[(9,[(0,"@lifts")]),(12,[(0,"outfit outfit2 paint systems gear ordnance")]),(16,[(0,"@showfloor")]),(18,[(0,"fleet modules yard @service")])]),
  (64,[(11,[(0,"contracts hidden"),(0,"@lounge")]),(29,[(33,"@trade"),(20,"@yard")]),(17,[(0,"haulers law @lounge")])]),
  (78,[(28,[(0,"cafe noodles grill bar @market food2 rations pharmacy")]),(19,[(0,"@court @square @green")]),(28,[(0,"threads barber armour guns @lounge helmets bots decor")])])],
 [[0,"lanes",92,326,0,0],[1,"lanes",126,170,34,30],[1,"berths",92,90,28,30],[2,"lanes",228,226,40,28],[2,"tower",166,292,24,26],[2,"garden",244,306,28,24],[2,"garden",104,270,30,26]])
ST["narrows"]=make("colony_b",101,"rust","courts",["wharf","bazaar","court"],[P,S_,E_],
 [["Toll Dock","The Toll Dock","Your ship · shipworks"],["Queue Street","Queue Street","Food · armour · guns"],["Customs Hall","The Customs Hall","Contracts · held cargo"]],
 [(206,72,0,44,44,0),(214,250,90,56,56,0),(150,398,180,34,34,0)],
 [[(268,100),(262,160),(222,176)],[(218,340),(206,386)],[(82,346),(64,262),(66,180),(104,110),(140,80)]],
 [(80,[(12,[(0,"outfit outfit2 systems gear ordnance")]),(9,[(0,"fleet modules yard")]),(20,[(0,"@showfloor"),(20,"@service")]),(9,[(0,"@lifts")])]),
  (72,[(11,[(0,"cafe noodles bar")]),(20,[(0,"@market @court")]),(11,[(0,"armour guns"),(0,"@lounge")]),(18,[(0,"@square @green")]),(10,[(0,"pharmacy rations")])]),
  (80,[(29,[(33,"@trade"),(0,"contracts hidden haulers law @lounge")])])],
 [[0,"tolls",232,120,24,26],[1,"tolls",176,322,28,34],[2,"cargo",28,250,28,44],[2,"cargo",74,300,34,28],[2,"tolls",76,196,28,34],[2,"cargo",78,130,24,36],[2,"tolls",118,96,26,24]])
def snap(L,H):
    """Each sight to the nearest place beside the line where it fits."""
    line=tp.ring(L)[0]; taken=[tuple(a) for a in L["areas"]]; out=[]
    free=H.copy(); F=np.pad(H,1)
    for px,py in line: free[max(0,int(py)-4):int(py)+5,max(0,int(px)-4):int(px)+5]=False
    for x,y,w,h in taken: free[max(0,y-3):y+h+3,max(0,x-3):x+w+3]=False
    for s in L["sights"]:
        _,k,x,y,w,h=s; I=np.pad(np.cumsum(np.cumsum(free,0),1),((1,0),(1,0))); best=None
        full=(I[h:,w:]-I[:-h,w:]-I[h:,:-w]+I[:-h,:-w])==w*h; ys,xs=np.nonzero(full); o=np.argsort(np.hypot(xs-x,ys-y))
        for j in o[::3][:4000]:
            X,Y=int(xs[j]),int(ys[j]); cx=np.clip(line[:,0],X,X+w);cy=np.clip(line[:,1],Y,Y+h)
            if 5<=np.hypot(cx-line[:,0],cy-line[:,1]).min()<=9: best=(X,Y); break
        if not best: print("   no room for",k); continue
        X,Y=best; mv=np.hypot(X-x,Y-y)
        if mv>30: print("   moved",k,(x,y),"to",best)
        free[max(0,Y-8):Y+h+8,max(0,X-8):X+w+8]=False; out.append([s[0],k,X,Y,w,h])
    L["sights"]=out
def go(n):
    L=ST[n]; L["sights"]=[s for s in L["sights"] if s[4]]; tp.LAYOUTS[n]=L
    err=[]
    H=pickle.load(open("/tmp/w/hulls.pkl","rb"))[L["body"]]
    snap(L,H)
    boxes=[("area%d"%i,)+tuple(a) for i,a in enumerate(L["areas"])]+[tuple(s[1:]) for s in L["sights"]]
    line,stops,loop,leg,_=tp.ring(L); d=lambda x,y:np.hypot(line[:,0]-x,line[:,1]-y).min()
    for k,x,y,w,h in boxes:
        if y<0 or x<0 or not H[y:y+h,x:x+w].all() or y+h>H.shape[0]: err.append((k,x,y,w,h,"off hull"))
        inside=(line[:,0]>x-3.3)&(line[:,0]<x+w+3.3)&(line[:,1]>y-3.3)&(line[:,1]<y+h+3.3)
        if k[:4]!="area" and inside.any() or k[:4]=="area" and ((line[:,0]>x-2.9)&(line[:,0]<x+w+2.9)&(line[:,1]>y-2.9)&(line[:,1]<y+h+2.9)).any(): err.append((k,x,y,w,h,"on track"))
        cx=np.clip(line[:,0],x,x+w);cy=np.clip(line[:,1],y,y+h); far=np.hypot(cx-line[:,0],cy-line[:,1]).min()
        if far>13: err.append((k,x,y,w,h,"far from line %d"%far))
    for i,a in enumerate(boxes):
        for b in boxes[i+1:]:
            if a[1]<b[1]+b[3]+1 and b[1]<a[1]+a[3]+1 and a[2]<b[2]+b[4]+1 and b[2]<a[2]+a[4]+1: err.append((a,b,"overlap"))
    li=np.clip(line.astype(int),0,None); out=[tuple(p) for p in li if p[1]>=H.shape[0] or p[0]>=H.shape[1] or not H[p[1],p[0]]]
    if out: err.append(("line off hull",len(out),out[0],out[-1]))
    # the line near itself
    m=len(line)
    for i in range(0,m,3):
        q=np.arange(m); gap=np.minimum((q-i)%m,(i-q)%m)*2; c=(np.hypot(*(line-line[i]).T)<9)&(gap>40)
        if c.any(): err.append(("line meets itself",tuple(li[i]))); break
    legs=[round(b-a) for a,b in zip(list(stops),list(stops[1:])+[loop])]
    miss=set("contracts hidden haulers law cafe noodles grill bar threads barber armour guns helmets pharmacy food2 rations bots decor outfit outfit2 paint systems gear ordnance fleet modules yard".split())-{z for a in list(L["shops"].values())+list(L["stores"].values()) for z in a}
    print("==",n,"areas",[a[2:] for a in L["areas"]],"legs",legs,"s",[round(l*.024+2,1) for l in legs],"missing",sorted(miss),"court" in L,"square" in L)
    err+=L.pop("bad")
    for e in err: print("   ",e)
    return L,line,err
def quick(n,L,line):
    from PIL import Image,ImageDraw
    H=pickle.load(open("/tmp/w/hulls.pkl","rb"))[L["body"]]; s=2; im=Image.fromarray(np.where(H,70,10).astype(np.uint8)).resize((H.shape[1]*s,H.shape[0]*s),0).convert("RGB"); d=ImageDraw.Draw(im)
    for v in range(0,500,50): d.line((v*s,0,v*s,999),fill=(95,95,60)); d.line((0,v*s,1100,v*s),fill=(95,95,60)); d.text((v*s+2,0),str(v)); d.text((0,v*s),str(v))
    for k,(x,y,w,h) in enumerate(L["areas"]): d.rectangle((x*s,y*s,(x+w)*s,(y+h)*s),fill=[(150,120,50),(60,100,170),(170,70,100)][k]); d.text((x*s+4,y*s+4),L["names"][k][0])
    for _,k,x,y,w,h in L["sights"]: d.rectangle((x*s,y*s,(x+w)*s,(y+h)*s),outline=(120,255,160)); d.text((x*s+3,y*s+3),k)
    d.line([tuple(p*s) for p in line]+[tuple(line[0]*s)],fill=(255,255,255),width=5); d.text((im.width//2,im.height-14),n,fill=(255,255,0)); return im
if __name__=="__main__":
    from PIL import Image
    names=sys.argv[1:] or list(ST); ims=[quick(n,*go(n)[:2]) for n in names]
    c=3 if len(ims)>2 else len(ims); W=max(i.width for i in ims); R=[ims[i:i+c] for i in range(0,len(ims),c)]
    I=Image.new("RGB",(W*c,sum(max(i.height for i in r)+8 for r in R))); y=0
    for r in R:
        for k,i in enumerate(r): I.paste(i,(k*W,y))
        y+=max(i.height for i in r)+8
    I.save("/tmp/w/quick.png")
