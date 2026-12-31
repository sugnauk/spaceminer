import sys; sys.path.insert(0,'/tmp/w')
import pickle,random,json,tube_plans as tp
from PIL import Image,ImageDraw,ImageFont
F=lambda n,b=True:ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans%s.ttf'%('-Bold' if b else ''),n)
BG,INK,DIM=(11,12,18),(240,240,248),(170,176,194)
S=10
NICE={"contracts":"Jobs","hidden":"Hidden trader","haulers":"Haulers","law":"Law office","threads":"Clothes","barber":"Barber","helmets":"Helmets","pharmacy":"Medpens","food2":"Stims","rations":"Grenades","bots":"Bots","armour":"Armour","guns":"Guns","cafe":"Café","noodles":"Noodles","grill":"Grill","bar":"Bar","outfit":"Flight upgrades","outfit2":"Mining upgrades","paint":"Paint","systems":"Ship systems","gear":"Drills","ordnance":"Ship guns","fleet":"Drones","modules":"Base kits","yard":"Small ships"}
def paint(q,P):
    W,H=q["size"]; r=random.Random(4); im=Image.new("RGB",(W*S,H*S),BG); d=ImageDraw.Draw(im)
    R=lambda x,y,w,h,c,**k:d.rectangle((x*S,y*S,(x+w)*S-1,(y+h)*S-1),fill=c,**k)
    for y,row in enumerate(q["rows"]):
        for x,c in enumerate(row):
            if c==" ": continue
            k=(x+y)%2*3
            col=P["hull"] if c=="h" else P["bed"] if c=="r" else tuple(v+k for v in P["street"]) if c in ":BS" else None
            if col: R(x,y,1,1,col)
    for x,y,w in q["road"]: R(x,y,w,2,P["road"])
    for x,y,k in q["street"]:
        c=(255,190,110) if k==0 else (80,150,80)
        d.ellipse((x*S-4,y*S-4,x*S+5,y*S+5),fill=c)
    for k,x,y,w,h in q["yards"]:
        g=k in tp.GARDENS; R(x,y,w,h,(46,84,52) if g else (92,58,34))
        for i in range(w*h//3):
            a,b=(x+r.random()*w)*S,(y+r.random()*h)*S; d.ellipse((a-4,b-4,a+4,b+4),fill=r.choice([(90,170,90),(70,130,70),(180,220,120)] if g else [(255,180,90),(230,90,70),(240,220,150)]))
    for x,y,w,h,k in sorted(q["blocks"],key=lambda b:b[1]+b[3]):
        c=r.choice(P["homes"]); n=max(1,h//2)
        if P["round"]:
            d.rounded_rectangle((x*S+2,y*S+2,(x+w)*S-3,(y+h)*S-3),radius=14,fill=tuple(v+16 for v in c)); d.rounded_rectangle((x*S+2,(y+h-n)*S,(x+w)*S-3,(y+h)*S-3),radius=8,fill=c)
        else: R(x,y,w,h-n,tuple(v+20 for v in c)); R(x,y+h-n,w,n,c)
        for a in range(w*S//11):
            for b in range(n*S//13):
                if r.random()<.55: X,Y=x*S+5+a*11,(y+h-n)*S+4+b*13; d.rectangle((X,Y,X+4,Y+5),fill=r.choice(P["lit"]))
    for k,x,y,w,h in q["sights"]:
        R(x,y,w,h,P["sight"],outline=P["sightline"],width=3)
        if k=="banners":
            for i in range(w//4): R(x+1+i*4,y+1,3,h-2-(i%3),P["ban"][i%len(P["ban"])])
        else:
            cx,cy=(x+w/2)*S,(y+h/2)*S
            for f in (.42,.3,.16): d.ellipse((cx-w*S*f,cy-h*S*f,cx+w*S*f,cy+h*S*f),outline=P["sightline"],width=4)
    L=[(a*S,b*S) for a,b in q["line"]]; L+=L[:2]
    d.line(L,fill=P["bed"],width=58,joint="curve"); d.line(L,fill=(205,215,235),width=6,joint="curve")
    for i,(ax,ay,aw,ah) in enumerate(q["areas"]):
        c=P["stops"][i]; mix=lambda f:tuple(int(v*f+20*(1-f)) for v in c)
        R(ax,ay,aw,ah,mix(.3))
        for y in range(ay,ay+ah):
            for x in range(ax,ax+aw):
                t=q["rows"][y][x]
                if t in "abcde": R(x,y,1,1,mix(.52+.03*((x//2+y//2)%2)))
                elif t=="P": R(x,y,1,1,(245,240,225))
    FL={"trade":"Ore market","market":"Tables and stalls","showfloor":"Ships on show","lounge":"Seats","service":"Fuel and repairs","green":"Resting green","promenade":"A walk hung with lights","yard":"Cargo\nyard","gate":"All ships"}
    def tag(cx,cy,t,f,fill=(25,20,18),bg=None):
        b=d.multiline_textbbox((cx,cy),t,font=f,anchor="mm",align="center")
        if bg: d.rounded_rectangle((b[0]-7,b[1]-5,b[2]+7,b[3]+5),6,fill=bg)
        d.multiline_text((cx,cy),t,font=f,fill=fill,anchor="mm",align="center")
    for k,x,y,w,h in q["spots"]:
        if k=="gate": continue
        d.rounded_rectangle((x*S+4,y*S+4,(x+w)*S-5,(y+h)*S-5),12,outline=(255,240,200),width=2)
        if k=="showfloor":
            sn=max(1,min(3,w//17))
            for a in range(sn):
                for b in range(2 if h>24 else 1):
                    X,Y=(x+w*(a+.5)/sn)*S,(y+h*(b+.5)/(2 if h>24 else 1))*S; d.polygon([(X-80,Y),(X-10,Y-45),(X+80,Y-14),(X+80,Y+14),(X-10,Y+45)],fill=(150,165,175),outline=(230,240,245))
        elif k=="trade":
            X,Y=(x+w/2)*S,(y+h/2)*S
            for f in (100,72,40): d.ellipse((X-f,Y-f,X+f,Y+f),outline=(140,220,255),width=5)
        elif k in("market","lounge") and h>7:
            for a in range(1,w//4):
                for b in range(1,h//4): R(x+a*4-.6,y+b*4-.6,1.3,1.3,(240,200,130))
        if FL[k]: tag((x+w/2)*S,(y+h/2)*S,FL[k],F(19),INK,(20,18,24))
    for z,(x,y,w,h) in q["stores"].items():
        R(x,y,w,h,(70,40,32),outline=(255,210,140),width=5); tag((x+w/2)*S,(y+h/2)*S,"Big %s store"%{"guns":"gun"}.get(z,z),F(25),INK)
    for z,(x,y,sd,w,h) in q["shops"].items():
        R(x,y,w,h,(238,205,150),outline=(60,35,20),width=2); tag((x+w/2)*S,(y+h/2)*S,NICE[z].replace(" ","\n"),F(15))
    if "squares" in q:
        x,y,w,h,_=q["squares"][0]; R(x,y,w,h,(150,60,45),outline=(255,220,150),width=4); tag((x+w/2)*S,(y+h/2)*S,"Open square:\nfestivals and cups",F(19),INK)
    x,y=q["court"]; d.ellipse(((x-9)*S,(y-9)*S,(x+9)*S,(y+9)*S),fill=(60,50,60),outline=(255,225,160),width=5); tag(x*S,y*S,P["court"],F(19),INK)
    for i,(x,y) in enumerate(q["lifts"]): d.ellipse((x*S-24,y*S-24,x*S+24,y*S+24),fill=(250,250,255),outline=(40,40,60),width=4)
    return im
def sheet(q,P,out):
    im=paint(q,P); W=2000;M=40; sh=Image.new("RGB",(W,9000),BG); d=ImageDraw.Draw(sh); y=30
    d.text((M,y),P["title"],font=F(54),fill=INK); y+=80
    for l in P["intro"]: d.text((M,y),l,font=F(29,0),fill=DIM); y+=40
    y+=14; k=(W-2*M)/im.width; t=im.resize((W-2*M,int(im.height*k)),Image.LANCZOS); sh.paste(t,(M,y)); q1=S*k
    def lab(cx,cy,t,c,f):
        b=d.textbbox((cx,cy),t,font=f,anchor="mm"); d.rounded_rectangle((b[0]-11,b[1]-8,b[2]+11,b[3]+8),9,fill=BG,outline=c,width=2); d.text((cx,cy),t,font=f,fill=c,anchor="mm")
    for i,(ax,ay,aw,ah) in enumerate(q["areas"]): lab(M+(ax+aw/2)*q1,y+(ay+ah/2)*q1,"%d  %s"%(i+1,P["names"][i]),P["stops"][i],F(27))
    for x,yy,t in P["labs"]: lab(M+x*q1,y+yy*q1,t,INK,F(21))
    y+=t.height+26 if hasattr(t,"height") else int(im.height*k)+26
    X=M
    for c,t in((P["homes"][0],"Homes"),((92,58,34),"Markets"),((46,84,52),"Gardens"),(P["sight"],"Sights beside the ride"),((205,215,235),"The tube"),((250,250,255),"Lifts to your ship")):
        d.rectangle((X,y,X+30,y+30),fill=c,outline=DIM); d.text((X+42,y),t,font=F(25,0),fill=INK); X+=80+d.textlength(t,font=F(25,0))+20
    y+=66
    for i,(ax,ay,aw,ah) in enumerate(q["areas"]):
        d.text((M,y),"%d  %s"%(i+1,P["names"][i]),font=F(40),fill=P["stops"][i]); y+=54
        for l in P["about"][i]: d.text((M,y),l,font=F(28,0),fill=DIM); y+=38
        y+=8; g=9; c=im.crop([max(0,(ax-g*3)*S),max(0,(ay-g)*S),min(im.width,(ax+aw+g*3)*S),min(im.height,(ay+ah+g)*S)])
        f=min((W-2*M)/c.width,1050/c.height); c=c.resize((int(c.width*f),int(c.height*f)),Image.LANCZOS); sh.paste(c,(M,y)); y+=c.height+44
    sh=sh.crop((0,0,W,y)); sh.save(out,quality=90); print(sh.size)
ST=[(255,214,130),(120,190,255),(255,130,120),(255,170,90),(110,225,195)]
C=dict(title="Clan Hold: five stops",names=["The Muster Deck","The War Table","Iron Row","The Long Table","The Prize Yard"],stops=ST,round=False,court="The Anchor",
 intro=["The dead warship becomes a town you ride through, from its bow to the yard welded on its side."],
 hull=(30,27,29),bed=(58,50,48),street=(52,45,42),road=(96,80,66),homes=[(74,48,38),(84,58,40),(62,52,50),(92,50,36)],lit=[(255,190,100),(255,150,70),(255,220,150)],
 sight=(44,48,54),sightline=(255,140,60),ban=[(190,50,40),(220,150,50),(60,90,120),(110,60,40),(200,190,160)],
 labs=[(179,168,"The Banner Wall"),(147,229,"Breakers"),(212,213,"Breakers"),(243,282,"Dry dock"),(173,286,"Dish"),(285,26,"Shipyard"),(461,77,"Shipyard"),(468,248,"Old engines"),(393,227,"Tower")],
 about=[["Lifts for every dock, and a parade ground in the middle for festivals and card cups."],["In the old warship’s bow. The clans’ war council, jobs, and the ore market."],["The armourers stand in ranks, with a big armour store and a big gun store."],["One long feast hall along the top of the yard, with the Anchor beside it."],["Captured ships, fitted out and sold. The way into the hall of every ship is here."]])
V=dict(title="Vharr Hive: five stops",names=["The Landing Maw","The Feeding Pools","The Shell Terraces","The Speaking Hollow","The Growing Sheds"],stops=[(255,190,130),(255,130,150),(215,140,255),(130,200,255),(130,235,150)],round=True,court="The Comb",
 intro=["The body and both claws are lived in, and one long ride crosses open space between the claws."],
 hull=(28,21,32),bed=(56,40,58),street=(46,32,46),road=(84,56,66),homes=[(74,44,62),(88,50,52),(62,42,78),(96,62,56)],lit=[(255,170,90),(255,110,150),(200,130,255)],
 sight=(52,34,58),sightline=(255,120,190),ban=[],
 labs=[(52,240,"Open space"),(249,312,"Hatchery"),(304,300,"Vats"),(223,121,"Ship cradle"),(259,138,"Hatchery"),(365,94,"Vats"),(352,167,"Ship cradle"),(416,275,"Hatchery"),(358,273,"Vats")],
 about=[["Lifts for every dock, in the hive’s throat."],["In the small claw. Places to eat round warm pools, with the open space crossing next."],["In the great claw. Armour, guns and supplies on shell steps."],["Jobs, the ore market, and the Comb in the middle of its own round."],["Ships grown between ribs of bone, and the shops that fit them out."]])
if __name__=="__main__":
    n=sys.argv[1]; q=pickle.load(open(f"/tmp/w/{n}.pkl","rb")); sheet(q,C if n=="clan_hold" else V,f"/tmp/w/{n}.jpg")
