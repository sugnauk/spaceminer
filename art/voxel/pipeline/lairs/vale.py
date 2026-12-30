from kit import *
s=Place('vale',61,13,43); X,Y,out,n=s.X,s.Y,s.out,s.n; cx,cy=s.cx,s.cy
mats({'p1':'#6d452c','p2':'#5c3924','p3':'#7e5335','p4':'#4b2e1e','p5':'#8d6140','jn':'#2c1b13','wd1':'#4a2c20','wd2':'#3b231a','wd3':'#5f3a29','br':'#c39a45','br2':'#8d6c2e','br3':'#e6c574','ru1':'#6a2a6e','ru2':'#55205b','ru3':'#8a3f86','cr':'#d8bf86','nk':'#2a2140',
 'pa1':'#e6dcc2','pa2':'#d3c6a6','pa3':'#c2b28e','ink':'#5a5148','bk1':'#6e2c2a','bk2':'#2c4a5e','bk3':'#3f5a3a','bk4':'#7d5a2c','bk5':'#4b2d5c','bk6':'#b09a72','bk7':'#262a3a','le':'#4a2432','le2':'#38202a','gr1':'#3e6a3c','gr2':'#2e5230','gr3':'#5c8a4c','pot':'#8c5136','st':'#6f6a70','st2':'#565158','sky1':'#1d1838','sky2':'#2d2355','sky3':'#4a3377','pl':'#a86a52','pl2':'#7c4640','fr':'#2e2028'})
mat('la','#ffcf7a',1.4); mat('la2','#ffe9b8',1.6); mat('star','#f2ecff',1.2); mat('vi','#a878ff',1.1); mat('sk4','#7a4fa0',.35); mat('plg','#d88a62',.3)
# oak blocks laid in a herringbone, polished where he walks
W_=9; A=np.floor((X+Y)/1.414); Bq=np.floor((X-Y)/1.414); L=W_*4
i=np.floor(X/W_).astype(int); j=np.floor(Y/W_).astype(int); k=(i-j)%8; hz=k<4; id=np.where(hz,(i-k)*911+j*17,i*577+(j-(7-k))*29+5)
u=np.where(hz,k*W_+X%W_,(7-k)*W_+Y%W_); w=np.where(hz,Y%W_,X%W_); ed=np.minimum(np.minimum(u,L-u),np.minimum(w,W_-w))
H=40+rnd(id,1)*1.4; gr=np.sin((np.where(hz,Y,X)*1.7+n(18,3)*9+rnd(id,2)*20))*.12; T=pick(np.clip(rnd(id,3)*.7+gr+n(90,4)*.25+s.dith*.08,0,.99),('p4','p2','p2','p1','p1','p3','p3','p5')); T=np.where(ed<.9,M['jn'],T); H=np.where(ed<.9,H-2,H)
bd=(abs(out+30)<5); T=np.where(bd,pick(s.dith*.5+n(6,5)*.5,('br2','br','br')),T); bd2=(out>-24)&(out<8); T=np.where(bd2,pick(np.clip(((X+Y)//22%2)*.5+s.dith*.4,0,.99),('wd2','wd1','wd3','p2')),T)
wall=out>8; nz=Y>cy+s.h/2; H=np.where(wall,np.where(nz,42,46),H); T=np.where(wall,pick(s.dith,('wd2','jn')),T)
s.land(H,T,'jn'); yw=int(cy+s.h/2+26)
# the carpets
def rug(x,y,a,b,yaw,sd=0):
    B=rot(yaw); s.blob((x,y,42),(a,b,2.4),('ru1','ru2','ru1'),f=B,pw=30,sc=5)
    for q,c in((.95,'cr'),(.88,'nk'),(.84,'br'),(.40,'cr')):
        for sg in(-1,1): s.bar(np.array((x,y,44.6))+B@np.array((-a*q,sg*b*q,0)),np.array((x,y,44.6))+B@np.array((a*q,sg*b*q,0)),1.1,c); s.bar(np.array((x,y,44.6))+B@np.array((sg*a*q,-b*q,0)),np.array((x,y,44.6))+B@np.array((sg*a*q,b*q,0)),1.1,c)
    for t in range(-7,8):
        for sg in(-1,1): p=np.array((x,y,44.6))+B@np.array((t*a/8.2,sg*b*.62,0)); s.blob(p,(4,4,.9),'ru3',f=B@rot(45),pw=8); s.blob(p,(1.6,1.6,1.3),'br3')
    s.blob((x,y,44.6),(a*.3,b*.3,1),'ru3',f=B@rot(45),pw=9)
s.put('vx_vale_rug',cx,cy-10,0,k=1.35); rug(235,320,70,42,4); rug(755,545,72,44,-5); rug(765,320,58,38,8); rug(240,560,58,38,-3)
# the room's back: ledgers to the ceiling, and tall windows on the evening
bc=('bk1','bk2','bk3','bk4','bk5','bk6','bk7','bk1','bk4')
def shelf(x,y,w,yaw,h=118,rows=6):
    B=rot(yaw); z=s.at(x,y); o=np.array((x,y,z),float); s.blob(o+(0,0,h/2),(w/2,9,h/2),('wd1','wd2'),f=B,pw=40)
    for r in range(rows):
        zz=6+r*(h-8)/rows; hh=(h-8)/rows-4; s.blob(o+B@np.array((0,-8,zz+hh/2)),(w/2-4,4,hh/2),'jn',f=B,pw=40); t=-w/2+5
        while t<w/2-7:
            q=s.r.uniform(2.2,5); hb=hh*s.r.uniform(.66,.98); c=bc[int(s.r.integers(9))]
            if s.r.random()<.05: t+=q*2; continue
            s.blob(o+B@np.array((t+q/2,-10,zz+hb/2)),(q/2,4,hb/2),c,f=B@rot(0,0,s.r.normal(0,2)),pw=14)
            if s.r.random()<.5: s.blob(o+B@np.array((t+q/2,-14,zz+hb*.7)),(q/2,.8,1),'br',f=B)
            t+=q+.4
        s.bar(o+B@np.array((-w/2,-11,zz-1)),o+B@np.array((w/2,-11,zz-1)),1.4,'wd3')
    s.blob(o+(0,0,h+3),(w/2+3,12,4),('wd3','wd1'),f=B,pw=24); s.bar(o+B@np.array((-w/2,-13,h)),o+B@np.array((w/2,-13,h)),1.2,'br')
s.g[:,yw+14:,:175]=np.where(s.g[:,yw+14:,:175]>0,s.g[:,yw+14:,:175],M['wd2'])
for x in(80,300,500,690,910): shelf(x,yw,118 if x!=500 else 128,0)
def window(x,w=78,h=122,moon=0):
    HX,HZ=np.mgrid[0:w,0:h]; arch=(HZ<h-w/2)|(np.hypot(HX-w/2,HZ-(h-w/2))<w/2); 
    sk=HZ/h+(n(26,41)[int(x):int(x)+w,0:h]-.5)*.5; c=pick(np.clip(1-sk,0,.99),('sky1','sky2','sky2','sky3','sk4','sk4')); c=np.where(s.r.random((w,h))<.012,M['star'],c)
    pr=np.hypot(HX-w*.62,(HZ-h*.45)*.93)+(0 if moon else 999); c=np.where(pr<27,np.where(HX-w*.62+HZ-h*.36>3,M['plg'],np.where((HZ//4)%2,M['pl'],M['pl2'])),c); fr=(HX%26<2)|(HZ%30<2); c=np.where(fr,M['br2'],c)
    x0=int(x-w/2)
    for yy in range(yw-14,yw+15): q=s.g[x0:x0+w,yy,50:50+h]; q[arch]=0
    q=s.g[x0:x0+w,yw+10,50:50+h]; q[arch]=c[arch]
    for i in range(24): a=i/23*math.pi; b=(i+1)/23*math.pi; s.bar((x+math.cos(a)*w/2,yw-4,50+h-w/2+math.sin(a)*w/2),(x+math.cos(b)*w/2,yw-4,50+h-w/2+math.sin(b)*w/2),2.6,('br','br2')) if i<23 else None
    for sg in(-1,1): s.bar((x+sg*w/2,yw-4,44),(x+sg*w/2,yw-4,50+h-w/2),2.6,('br','br2'))
    for sg in(-1,1):
        for f in range(5): s.bar((x+sg*(w/2+2+f*3.4),yw-9-f%2*2,50+h+4),(x+sg*(w/2+6+f*3),yw-9-f%2*2,44),2.3,('ru1','ru2'))
    s.light((x,yw-60,100),'#a070ff',190,1.1)
for x in(190,400,595,800): window(x,moon=x==595)
for sd,x in((1,118),(-1,872)):
    for y in(285,390,495,600): shelf(x,y,92,90*sd*-1 if sd>0 else 90,96,5) if False else None
# at the sides: filing cases, piled ledgers, plants
for x0,x1 in((40,122),(868,950)):
    for y in np.arange(236,650,30):
        x=(x0+x1)/2+s.r.normal(0,3); zt=s.box(x,y,54,25,58+s.r.uniform(-6,8),0,('wd1','wd2'),'br2')
        for r in range(4):
            for q in(-14,14): s.blob((x+q,y-13,s.at(x,y)+8+r*14),(11,1.6,5),('wd3','wd1'),pw=20); s.blob((x+q,y-15,s.at(x,y)+9+r*14),(2.5,1.2,1),'br3')
        for i in range(int(s.r.integers(3,9))): s.box(x+s.r.uniform(-18,18),y+s.r.uniform(-4,5),s.r.uniform(9,15),s.r.uniform(7,11),3,s.r.uniform(-25,25),bc[int(s.r.integers(9))],z=zt+(i%3)*3)
keep=np.ones((s.nx,s.ny)); D=s.spots((-.33,-.12),(.33,-.12),(-.21,.24),(.21,.24),(-.42,.26),(.42,.26))+[(cx,cy+s.h/2-61)]                 # his safes and his desk, which the game draws
for x,y in D: keep[(abs(X-x)<34)&(abs(Y-y)<24)]=0
s.put('vx_vale_desk',650,250,2); s.solid(650,250,54,17); keep[(abs(X-650)<62)&(abs(Y-250)<28)]=0
for x,y in s.spots((-.24,-.38),(.24,-.38),(-.45,.02),(.45,.02),(-.30,.42),(.30,.42)): s.light((x,y-6,102),'#ffc468',230,.8)       # his lamps, which the game draws
def heap(x,y,R):
    for _ in range(int(R*R*.55)): a=s.r.uniform(0,6.3); d=R*abs(s.r.normal(0,.5)); px,py=x+math.cos(a)*d,y+math.sin(a)*d*.8; h=max(0,(1-d/R))*R*.38; s.blob((px,py,s.at(px,py)+h),(2.5,2.5,.9),('br','br3','br2')[int(s.r.integers(3))],f=rot(0,s.r.normal(0,16),s.r.normal(0,16)))
for x,y,R in((375,435,20),(690,408,18),(455,255,17),(200,480,22),(790,565,20),(560,620,15),(275,600,13),(835,345,16)): heap(x,y,R)
# paper: contracts, receipts and pages out of ledgers, over everything
dn=np.clip((n(70,51)*.65+n(18,52)*.35-.36)*5,0,1)*(out<4)*keep
@s.loose
def papers():
    for x,y in s.pts(3600,dn,gap=8.5):
        a=s.r.uniform(0,180); w=s.r.uniform(5.5,8.5); z=s.at(x,y)+s.r.uniform(.8,2); s.sheet(x,y,w,w*1.4,a,('pa1','pa2','pa1','pa3')[int(s.r.integers(4))],z=z+3*(abs(X[int(x),0]-cx)<116 and abs(y-cy+10)<68),tip=s.r.normal(0,5))
        B=rot(a); 
        if s.r.random()<.55:
            for l in(-3,0,3): s.bar(np.array((x,y,z+2.1))+B@np.array((-w*.3,l,0)),np.array((x,y,z+2.1))+B@np.array((w*.3,l,0)),.4,'ink',mode=1)
    for x,y in s.pts(500,(out<-6)*keep,gap=30)[:46]:
        z=s.at(x,y)
        for i in range(int(s.r.integers(2,8))): s.box(x+s.r.normal(0,1.6),y+s.r.normal(0,1.6),13,10,3.2,s.r.normal(0,16)+x,bc[int(s.r.integers(9))],z=z+i*3.4)
    for x,y in s.pts(300,(out<-10)*1.,gap=26)[:60]: z=s.at(x,y); [s.bar((x+q*4,y,z),(x+q*4,y,z+s.r.uniform(3,12)),1.9,('br','br3')) for q in range(int(s.r.integers(1,4)))]
def plant(x,y):
    z=s.at(x,y); s.bar((x,y,z),(x,y,z+16),8,('pot',),r2=10); 
    for i in range(16): a=i*2.4; L=s.r.uniform(14,26); m=np.array((x+math.cos(a)*L*.5,y+math.sin(a)*L*.5,z+30+s.r.uniform(0,10))); e=np.array((x+math.cos(a)*L,y+math.sin(a)*L,z+22+s.r.uniform(-4,8))); s.bar((x,y,z+15),m,1.1,'gr2'); s.bar(m,e,3.2,('gr1','gr2','gr3')[i%3],r2=.7,flat=.5)
for x,y in((156,636),(834,636),(156,246),(834,246),(290,640),(700,640)): plant(x,y); s.solid(x,y,10,8)
def chair(x,y,a): B=rot(a); z=s.at(x,y); o=np.array((x,y,z)); s.blob(o+(0,0,13),(15,15,8),('le','le2'),f=B,pw=6); s.blob(o+B@np.array((0,13,26)),(16,5,17),('le','le2'),f=B,pw=5); [s.blob(o+B@np.array((q,0,20)),(4,14,7),('le','le2'),f=B,pw=4) for q in(-15,15)]
for x,y,a in((168,395,70),(822,482,-70),(815,560,-110),(cx,cy+186,180)): chair(x,y,a); s.solid(x,y,18,14)
s.light((cx,cy+10,110),'#ffdca8',190,1.0)
s.done(sun=(-.25,-.5,.8),sunc=(.55,.46,.50),amb=(.24,.2,.26),fill=(.2,.17,.2),bloom=.6)
