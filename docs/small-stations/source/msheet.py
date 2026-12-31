import sys; sys.path.insert(0,'/tmp/w')
import med,sheet0 as sh,tube_plans as tp,pickle,os
from PIL import Image,ImageDraw
from multiprocessing import Pool
sh.tp=tp; F,INK,DIM,BG,S=sh.F,sh.INK,sh.DIM,sh.BG,sh.S
LOOK={
"concord":dict(hull=(26,30,42),bed=(48,54,70),street=(46,52,68),road=(92,92,100),homes=[(70,82,108),(88,96,118),(104,92,84),(62,74,92)],lit=[(255,214,150),(255,190,120),(190,225,255)],sight=(38,46,64),sightline=(150,210,255)),
"clans":dict(hull=(30,27,29),bed=(58,50,48),street=(52,45,42),road=(96,80,66),homes=[(74,48,38),(84,58,40),(62,52,50),(92,50,36)],lit=[(255,190,100),(255,150,70),(255,220,150)],sight=(44,48,54),sightline=(255,140,60)),
"swarm":dict(hull=(28,21,32),bed=(56,40,58),street=(46,32,46),road=(84,56,66),homes=[(74,44,62),(88,50,52),(62,42,78),(96,62,56)],lit=[(255,170,90),(255,110,150),(200,130,255)],sight=(52,34,58),sightline=(255,120,190)),
"colony":dict(hull=(28,29,34),bed=(52,52,58),street=(54,50,50),road=(98,90,80),homes=[(96,78,62),(74,82,92),(108,88,70),(66,72,84)],lit=[(255,205,130),(255,180,110),(170,225,235)],sight=(44,50,54),sightline=(120,220,200))}
LOOK["colony_b"]=LOOK["colony"]
T={ # title, court, idea, what each stop is, names of its sights
"highbank":("Highbank","The Vault","A bank built as a ring. The ride runs right round it, past the vaults.",["Your ship, the ship shops and ships on show.","A long arcade either side of the great vault door.","Jobs, the ore market and a quiet garden."]),
"aurora":("Aurora","The Veil","A resort. The longest ride sweeps past falls of light.",["Your ship and the ship shops.","Cafés round the Veil, in the west window.","Clothes, guns, the clinic, jobs and cargo, with a dance floor for festivals."]),
"glacier":("Glacier","The Berg","Ice haulers. Three sheltered places, with the ice works in between.",["Your ship and the ship shops.","Jobs, the ore market and an open square.","Soup, wool and guns round the Berg."]),
"ember":("Ember","The Spire","Miners settled this one. The ride skirts the glowing Cut.",["Your ship and the ship shops.","The canteens first, then clothes and guns.","Jobs and the ore market, on the edge of the Cut."]),
"anvil":("Anvil","The Turbine","Smelter town. Every shop stands on one long lane across the south deck.",["Your ship and the ship shops.","A big armour store, guns and the canteens in one row.","In the old bow: jobs, the ore market and the Turbine."]),
"cinder":("Cinder","The Slag Fall","Foundry folk who eat together, with burning fields beside the line.",["Your ship and the ship shops.","Jobs and the ore market.","A feast ground round the Slag Fall, with armour and guns behind."]),
"foundry":("Foundry","The Printer","The shipyards. The dock is the biggest of all, and ships are welded along the line.",["Your ship, every ship shop and a long row of ships on show.","Food, clothes, armour and guns.","Jobs, the ore market and the cargo yard."]),
"keth":("Keth","The Loom","A hive that makes things. The resin forges stand on every bend.",["Your ship and the shell fitters.","Food, armour and guns round the Loom.","Jobs and the ore market."]),
"silith":("Silith","The Geode","Quiet and glassy. The ride crosses open space to the great horn and back.",["Your ship and the shell fitters.","Out in the horn: food, armour and guns on two terraces.","Jobs, the ore market and the Geode."]),
"vharr_gate":("Vharr Gate","The Nautilus","Where outsiders trade. Scanners watch the line all the way.",["Your ship and the shell fitters.","Food, out in the small claw across open space.","Jobs, the ore market, armour and guns."]),
"haven":("Haven","The Lantern","An old mining town round its shaft, with one square for every shop.",["Your ship and the ship shops.","Jobs, the ore market and a garden.","Food, clothes, armour and guns round one town square."]),
"eidolon":("Eidolon","The Pendulum","The relic order's house. The line folds back on itself round the Fold.",["Your ship and the ship shops.","A long quiet hall: food, armour and guns.","Jobs, relics and the Pendulum."]),
"crossroads":("Crossroads","The Reeds","A busy junction. The line bends in through the lit lanes.",["Your ship and the ship shops.","Jobs, the ore market and the cargo yard.","Food at one end, armour and guns at the other."]),
"narrows":("Narrows","The Lens","The toll station. The long ride home runs down the toll line, past held cargo.",["Your ship and the ship shops.","Everything you queue for: food, armour and guns.","Jobs, the ore market and held cargo."])}
SN={"vaults":"Vaults","garden":"Garden","berths":"Ships at dock","lightfall":"Falls of light","iceworks":"Ice works","dish":"Dish","thecut":"The Cut","breakers":"Breakers","drydock":"Dry dock","smelter":"Smelter","stokers":"Stokers","slip":"Shipyard","burning":"Burning field","tower":"Tower","reactor":"Engines","printers":"Hull printers","resin":"Resin forge","vats":"Vats","cradle":"Ship cradle","glass":"Glass garden","scanner":"Scanner","hatchery":"Hatchery","shaft":"The Shaft","fold":"The Fold","lanes":"Lit lanes","tolls":"Toll beacons","cargo":"Held cargo"}
G={"concord":("Concord stations",["highbank","aurora","glacier","ember"]),"clans":("Clan stations",["anvil","cinder","foundry"]),"vharr":("Vharr stations",["keth","silith","vharr_gate"]),"independent":("Independent stations",["haven","eidolon","crossroads","narrows"])}
COL=[(255,214,130),(120,190,255),(255,140,130)]
def lab(d,cx,cy,t,c,f):
    b=d.textbbox((cx,cy),t,font=f,anchor="mm"); d.rounded_rectangle((b[0]-10,b[1]-7,b[2]+10,b[3]+7),9,fill=BG,outline=c,width=2); d.text((cx,cy),t,font=f,fill=c,anchor="mm")
def plan(n):
    try: return tp.plan(n)
    except SystemExit as e: raise RuntimeError(str(e))
def one(n):
    L,_,err=med.go(n); q=plan(n); pickle.dump((L,q),open(f"/tmp/w/{n}.pkl","wb"))
    P=dict(LOOK[L["body"]],stops=COL,round=L["body"]=="swarm",court=T[n][1],ban=[]); sh.NICE["decor"]="Decor"
    im=sh.paint(q,P); W=2000;M=40; I=Image.new("RGB",(W,5000),BG); d=ImageDraw.Draw(I); y=24
    title,_,idea,about=T[n]; d.text((M,y),title,font=F(52),fill=INK); y+=70; d.text((M,y),idea,font=F(29,0),fill=DIM); y+=52
    k=min((W-2*M)/im.width,1330/im.height); t=im.resize((int(im.width*k),int(im.height*k)),Image.LANCZOS); x0=(W-t.width)//2; I.paste(t,(x0,y)); z=S*k
    for i,(ax,ay,aw,ah) in enumerate(q["areas"]): lab(d,x0+(ax+aw/2)*z,y+(ay+ah/2)*z,"%d  %s"%(i+1,L["names"][i][0]),COL[i],F(26))
    for s in q["sights"]: lab(d,x0+(s[1]+s[3]/2)*z,y+(s[2]+s[4]/2)*z,SN[s[0]],INK,F(19))
    y+=t.height+20
    at=[s[0] for s in q["stops"]]+[q["loop"]]; secs=[round((b-a)*.024+2) for a,b in zip(at,at[1:])]
    cw=(W-2*M-40)//3; top=y; yy=y
    for i,(ax,ay,aw,ah) in enumerate(q["areas"]):
        x=M+i*(cw+20); d.text((x,top),"%d  %s"%(i+1,L["names"][i][1]),font=F(28),fill=COL[i])
        words=about[i].split(); ln="" ; ty=top+42
        for w in words+[None]:
            if w is None or d.textlength(ln+" "+w,font=F(24,0))>cw: d.text((x,ty),ln.strip(),font=F(24,0),fill=DIM); ty+=32; ln=w or ""
            else: ln+=" "+w
        d.text((x,top+42+32*3),"Ride to %s: %d s"%(L["names"][(i+1)%3][0],secs[i]),font=F(24),fill=INK)
        g=5; c=im.crop((max(0,(ax-g)*S),max(0,(ay-g)*S),min(im.width,(ax+aw+g)*S),min(im.height,(ay+ah+g)*S))); f=min(cw/c.width,760/c.height); c=c.resize((int(c.width*f),int(c.height*f)),Image.LANCZOS)
        I.paste(c,(x,top+186)); yy=max(yy,top+186+c.height)
    I=I.crop((0,0,W,yy+50)); I.save(f"/tmp/w/out/{n}.png")
    A=sum(b[2]*b[3] for b in q["blocks"]); ga=sum(v[3]*v[4] for v in q["yards"] if v[0] in tp.GARDENS); tr=sum(v[3]*v[4] for v in q["yards"])-ga
    return n,len(q["blocks"]),[round(100*v/(A+ga+tr)) for v in(A,ga,tr)],secs,err
if __name__=="__main__":
    want=sys.argv[1:] or [n for _,l in G.values() for n in l]
    with Pool(min(4,os.cpu_count())) as p:
        for r in p.imap_unordered(one,want): print(*r)
    for g,(t,l) in G.items():
        if not set(l)&set(want): continue
        ims=[Image.open(f"/tmp/w/out/{n}.png") for n in l]; I=Image.new("RGB",(2000,sum(i.height for i in ims)+150),BG); d=ImageDraw.Draw(I)
        d.text((40,26),t+": three stops each",font=F(46),fill=INK); X=40
        for c,s in(((96,78,62),"Homes"),((92,58,34),"Markets"),((46,84,52),"Gardens"),((205,215,235),"The tube"),((250,250,255),"Lifts to your ship")):
            d.rectangle((X,96,X+26,122),fill=c,outline=DIM); d.text((X+36,94),s,font=F(23,0),fill=INK); X+=70+d.textlength(s,font=F(23,0))
        y=150
        for i in ims: I.paste(i,(0,y)); y+=i.height
        I.save(f"/tmp/w/out/{g}.jpg",quality=88); print(g,I.size)
