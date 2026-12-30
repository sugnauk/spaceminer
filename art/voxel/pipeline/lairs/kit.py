"""The places seven outlaws and Sanna Kroll are fought in (godot/src/onfoot/duel_place.gd), each a script of its own
beside this file: `python ivy.py` builds the place block by block (scene3d.py), lights it, looks at it from the on-foot
camera and writes godot/assets/places/duel_ivy.webp, duel_ivy_bare.webp and duel_ivy_map.png. `python ivy.py out.png`
only draws it. Needs numba; about a minute each.

Cells: half a voxel (0.75 game units), x right, y up the picture (north), z up; you stand 52 tall. The floor of the
fight lies round (cx, cy) and is as big as duel.gd ARENAS says (a tile is 32 cells). What the game draws itself (cover
that breaks, lamps that go out, the boss) is left out here: spots() says where, in the same shares of the floor the
boss's own file uses.

What the pictures hold besides colour:
  duel_x.webp       alpha: 255 = floor, or 254 - n for something that stands up, n steps of 4 cells south of the
                    floor's north edge, so whoever is behind it can be hidden by it
  duel_x_bare.webp  the same without what lies loose (loose()): shown where it has been trodden down or blown away
  duel_x_posts.webp things that stand by themselves and rock when touched (posts in the json), side by side
  duel_x_map.png    a quarter of the size: r glows, g water, b loose"""
import sys, os, json, math
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
os.environ.setdefault('NUMBA_CACHE_DIR', '/tmp/nbc')
import numpy as np, numba as nb, voxlib, scene3d as S
from scene3d import mat, M, noise2, smooth, vn, _h
from PIL import Image, ImageFilter
nb.set_num_threads(1)                            # thousands of small shapes go faster on one core; the picture takes them all
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..', '..', 'godot', 'assets', 'places')
SOUTH = 100                                      # cells left off the south end of the picture
BAND = 4
NO = {v: k for k, v in voxlib.BOOK_NO.items()}
_vol = {}
def vol(name):
    """The model with its book's own colours, as ids of the scene's palette, and its voxel size."""
    if name in _vol: return _vol[name]
    f=os.path.join(voxlib.OUT,name); man=json.load(open(f+'.json')); im=np.asarray(Image.open(f+'.png').convert('RGBA')); w,d,p=man['w'],man['depth'],man['pad']
    g=np.zeros((w,man['h'],d),np.uint16)
    for z in range(d):
        sl=im[:,w*(1+z):w*(2+z)]; g[:,:,z]=np.where(sl[:,:,3]>127,sl[:,:,0],0)[::-1].T
    book=NO.get(int(im[0,0,3]))
    if book:
        tr=np.arange(1024,dtype=np.uint16)
        for i,(n,c,e,m) in enumerate(voxlib.BOOKS[book]): tr[voxlib.BOOK0+i]=mat('bk_'+book+n,c,e,m)
        g=tr[g]
    _vol[name]=(g[p:-p or None,p:-p or None],man.get('fine',1.0)*2); return _vol[name]
@nb.njit(cache=True,parallel=True)
def _part(G,V,o,B,k,piv):
    n=np.array(V.shape,np.float64)*0.5*k; R=math.sqrt((n*n*4).sum()+ (piv*piv).sum())
    for x in nb.prange(max(0,int(o[0]-R)),min(G.shape[0],int(o[0]+R))):
        for y in range(max(0,int(o[1]-R)),min(G.shape[1],int(o[1]+R))):
            for z in range(max(0,int(o[2]-R)),min(G.shape[2],int(o[2]+R))):
                a=x+.5-o[0]; b=y+.5-o[1]; c=z+.5-o[2]
                i=math.floor((a*B[0,0]+b*B[1,0]+c*B[2,0]+piv[0])/k+V.shape[0]*.5)
                if i<0 or i>=V.shape[0]: continue
                j=math.floor((a*B[0,1]+b*B[1,1]+c*B[2,1]+piv[1])/k+V.shape[1]*.5)
                if j<0 or j>=V.shape[1]: continue
                l=math.floor((a*B[0,2]+b*B[1,2]+c*B[2,2]+piv[2])/k)
                if l<0 or l>=V.shape[2]: continue
                if V[i,j,l]: G[x,y,z]=V[i,j,l]
@nb.njit(cache=True,parallel=True)
def _prism(G,a,d,u,v,r,L,cols,n,tip):
    R=r*1.2+1; b=a+d*L
    for x in nb.prange(max(0,int(min(a[0],b[0])-R)),min(G.shape[0],int(max(a[0],b[0])+R)+1)):
        for y in range(max(0,int(min(a[1],b[1])-R)),min(G.shape[1],int(max(a[1],b[1])+R)+1)):
            for z in range(max(0,int(min(a[2],b[2])-R)),min(G.shape[2],int(max(a[2],b[2])+R)+1)):
                p=x+.5-a[0]; q=y+.5-a[1]; s=z+.5-a[2]
                t=p*d[0]+q*d[1]+s*d[2]
                if t<-2 or t>L: continue
                U=p*u[0]+q*u[1]+s*u[2]; W=p*v[0]+q*v[1]+s*v[2]
                an=math.atan2(W,U); f=int((an+math.pi)/(2*math.pi)*n)%n; m=(f+.5)/n*2*math.pi-math.pi
                lim=r if t<L-tip else r*(L-t)/tip
                if U*math.cos(m)+W*math.sin(m)<=lim*.92: G[x,y,z]=cols[f%len(cols)]
@nb.njit(cache=True,parallel=True)
def voro(nx,ny,sc,seed,warp):
    """nearest cell: id, distance to its border, and where its middle is"""
    I=np.zeros((nx,ny),np.int64); E=np.zeros((nx,ny),np.float32); CX=np.zeros((nx,ny),np.float32); CY=np.zeros((nx,ny),np.float32)
    for x in nb.prange(nx):
        for y in range(ny):
            px=x+(vn(x/sc*1.7,y/sc*1.7,.5,seed+3)-.5)*warp; py=y+(vn(x/sc*1.7,y/sc*1.7,9.5,seed+4)-.5)*warp
            i=math.floor(px/sc); j=math.floor(py/sc); b1=1e9; b2=1e9; id=0; ax=ay=bx=by=0.
            for a in range(-2,3):
                for b in range(-2,3):
                    qx=(i+a+.1+.8*_h(i+a,j+b,1,seed))*sc; qy=(j+b+.1+.8*_h(i+a,j+b,2,seed))*sc; d=(qx-px)**2+(qy-py)**2
                    if d<b1: b2=b1;bx=ax;by=ay; b1=d;ax=qx;ay=qy;id=(i+a+64)*4096+j+b+64
                    elif d<b2: b2=d;bx=qx;by=qy
            I[x,y]=id; E[x,y]=(b2-b1)/(2*math.sqrt((ax-bx)**2+(ay-by)**2)+1e-6); CX[x,y]=ax; CY[x,y]=ay
    return I,E,CX,CY
def rnd(I,k):                                    # a number 0..1 a cell
    v=np.sin(I*12.9898%6283.0+k*78.233)*43758.5453; return v-np.floor(v)
def pick(v,names):                               # v 0..1 -> a colour of the row
    t=np.array([M[n] for n in names],np.uint16); return t[np.clip((v*len(names)).astype(int),0,len(names)-1)]
def mats(d,e=0):
    for k,c in d.items(): mat(k,*((c,e) if isinstance(c,str) else c))
def rot(yaw,pitch=0,roll=0): return S.Frame((0,0,0),yaw,pitch,roll).R
class Place(S.Scene):
    def __init__(s,key,seed=1,rows=13,z0=42,nx=990,ny=960,nz=230):
        super().__init__(nx,ny,nz); s.key,s.nx,s.ny=key,nx,ny; s.r=np.random.default_rng(seed); s.dith=np.random.default_rng(9).random((nx,ny)).astype(np.float32)
        s.w,s.h=704,rows*32; s.cx,s.cy=nx/2,440.; s.z0=z0; s.wet=None; s.lie=[]; s.solids=[]
        s.X,s.Y=np.mgrid[0:nx,0:ny].astype(np.float32)
        a=abs(s.X-s.cx)-s.w/2; b=abs(s.Y-s.cy)-s.h/2
        s.out=np.where((a>0)&(b>0),np.hypot(np.maximum(a,0),np.maximum(b,0)),np.maximum(a,b)).astype(np.float32)   # how far outside the fight's floor
    def spots(s,*F):
        """Shares of the floor (as in the boss's file, y down) as cells."""
        return [(s.cx+f[0]*s.w,s.cy-f[1]*s.h) for f in F]
    def solid(s,x,y,a,b):
        """Nobody walks through this: half sizes in cells."""
        s.solids.append([round(float(v),1) for v in((x-s.cx)*.75,(s.cy-y)*.75,a*.75,b*.75)])
    def light(s,p,col,r,k=1.0): S.Scene.light(s,p,r,col,k)
    def loose(s,f):
        """What can be trodden down or blown away: laid last of all, over the bare place."""
        s.lie.append(f); return f
    def land(s,H,T,D):
        s.H=np.clip(H,2,s.g.shape[2]-2); S._ground(s.g,s.H.astype(np.int64),T.astype(np.uint16),D.astype(np.uint16) if hasattr(D,'shape') else np.full((s.nx,s.ny),M[D],np.uint16))
    def part(s,name,p,B,pivot=(0,0,0),k=1.0):
        """B: columns forward, side, up. pivot in world voxels from the model's middle and foot."""
        V,f=vol(name); _part(s.g,V,np.asarray(p,float),np.ascontiguousarray(np.asarray(B,float)),f*k,np.asarray(pivot,float)*2*k)
    def prism(s,p,d,r,L,cols,n=6,tip=None,turn=0.):
        d=np.asarray(d,float); d/=np.linalg.norm(d); u=np.cross(d,(.3,.9,.2)); u/=np.linalg.norm(u); v=np.cross(d,u); u,v=u*math.cos(turn)+v*math.sin(turn),v*math.cos(turn)-u*math.sin(turn)
        _prism(s.g,np.asarray(p,float),d,u,v,float(r),float(L),np.array([M[c] for c in cols],np.uint16),n,float(tip or r*1.8))
    def slab(s,p,B,size,m,rough=.8): s.blob(p,size,m,f=B,pw=8,rough=rough,sc=9)
    def stone(s,x,y,r,m,flat=.7,z=None):
        a=s.r.uniform(0,6.28); B=np.array([[math.cos(a),-math.sin(a),0],[math.sin(a),math.cos(a),0],[0,0,1]])
        s.blob((x,y,(s.at(x,y) if z is None else z)+r*flat*.25),(r,r*s.r.uniform(.6,.95),r*flat),m,f=B,pw=3.2,rough=r*.22,sc=4)
    def tuft(s,x,y,h,cols,n=7,wind=(.8,-.3)):
        z=s.at(x,y)-1
        for _ in range(n):
            a=s.r.normal(0,.35,2); L=h*s.r.uniform(.6,1); q=np.array((x+a[0]*4,y+a[1]*4,z)); t=q+np.array((a[0]*L+wind[0]*L*.5,a[1]*L+wind[1]*L*.5,L)); mid=(q+t)/2+np.array((-wind[0]*L*.12,0,L*.12)); c=cols[int(s.r.integers(len(cols)))]
            s.bar(q,mid,1.0,c,r2=.8,mode=1); s.bar(mid,t,.8,c,r2=.45,mode=1)
    def n(s,sc,seed): return noise2(s.nx,s.ny,sc,seed).astype(np.float32)
    def pts(s,k,test=None,pad=8,gap=0):
        """k tries at places, those kept where test (a map 0..1 of how likely)"""
        P=np.column_stack([s.r.uniform(pad,s.nx-pad,k),s.r.uniform(pad,s.ny-pad,k)])
        if test is not None: P=P[s.r.random(k)<test[P[:,0].astype(int),P[:,1].astype(int)]]
        if gap:
            seen={}; o=[]
            for p in P:
                i,j=int(p[0]//gap),int(p[1]//gap)
                if any(np.hypot(*(p-q))<gap for a in(-1,0,1) for b in(-1,0,1) for q in seen.get((i+a,j+b),())): continue
                seen.setdefault((i,j),[]).append(p); o.append(p)
            P=np.array(o).reshape(-1,2)
        return P
    def put(s,name,x,y,yaw=0,z=None,k=1.0,pitch=0,roll=0): s.part(name,(x,y,s.at(x,y) if z is None else z),rot(yaw,pitch,roll),k=k)
    def candle(s,x,y,h=9,r=2.2,z=None,wax=('wax1','wax2'),fl='flame',flc='flame2'):
        z=s.at(x,y) if z is None else z
        s.bar((x,y,z-1),(x,y,z+h),r,wax,r2=r*.85); s.bar((x,y,z),(x,y,z+1.5),r*1.6,wax); s.bar((x,y,z+h+1),(x,y,z+h+5),1.3,fl,r2=.5); s.bar((x,y,z+h+1),(x,y,z+h+2),1.6,flc)
    def cable(s,P,r,c,lift=0):
        """a cable laid along ground points, lying on whatever is there"""
        C,_=smooth([(x,y,0) for x,y in P],1,max(8,int(sum(np.hypot(P[i+1][0]-P[i][0],P[i+1][1]-P[i][1]) for i in range(len(P)-1))/5)))
        q=None
        for x,y,_ in C:
            p=(x,y,s.at(x,y)+r*.6+lift)
            if q is not None: s.bar(q,p,r,c,mode=1)
            q=p
    def box(s,x,y,w,d,h,yaw,c,trim=None,z=None):
        """a crate or a case, w by d by h, with its edges in trim"""
        z=s.at(x,y) if z is None else z; B=rot(yaw); s.blob((x,y,z+h/2),(w/2,d/2,h/2),c,f=B,pw=24,sc=7)
        if trim:
            o=np.array((x,y,z)); q=lambda a,b,e:o+B@np.array((a*w/2,b*d/2,e*h))
            for a,b in((-1,-1),(-1,1),(1,-1),(1,1)): s.bar(q(a,b,0),q(a,b,1),1.3,trim)
            for a in(-1,1): s.bar(q(a,-1,1),q(a,1,1),1.3,trim); s.bar(q(-1,a,1),q(1,a,1),1.3,trim)
        return z+h
    def sheet(s,x,y,w,d,yaw,c,z=None,tip=0):
        s.blob((x,y,(s.at(x,y) if z is None else z)+.6),(w/2,d/2,.9),c,f=rot(yaw,tip),pw=24)
    def view(s,ks,south=SOUTH):
        """The place from the camera: colour, what glows, and how far south and how high each pixel lies."""
        px=2.; t=math.radians(42.); st,ct=math.sin(t),math.cos(t); W,H=int(s.nx*px),int((s.ny-south)*ct*px)//4*4
        oy=s.ny+s.z0*st/ct; sun=np.array(ks.get('sun',(-.4,.35,.75)),float); sun/=np.linalg.norm(sun); zs=np.nonzero(s.g.any(axis=(0,1)))[0]
        L=np.array(s.lights,float).reshape(-1,7); V=[np.array(ks[q],float) for q in('sunc','amb','fill')]
        nb.set_num_threads(int(os.environ.get('CORES',nb.config.NUMBA_NUM_THREADS)))
        col,glow,z=S._render(s.g,s.g,W,H,px,0.,float(oy),st,ct,sun,*V,S.RGB.astype(float),S.EMIT.astype(float),S.METAL.astype(float),L,0.,int(zs[-1])+1,0)
        nb.set_num_threads(1); hit=z>0; g=Image.fromarray((np.clip(glow,0,1)*255).astype(np.uint8)).resize((W//4,H//4),Image.BILINEAR)
        col=col+ks.get('bloom',.7)*sum(np.asarray(g.filter(ImageFilter.GaussianBlur(r)).resize((W,H),Image.BILINEAR),np.float32)/255.*k for r,k in((3,.9),(10,.9),(30,.8)))
        col=1.12*col/(1+.16*col); im=(np.clip(col,0,1)**.86*255).astype(np.uint8)
        y=oy-(np.arange(H)[:,None]/px+z*st)/ct
        return im,glow.max(2),y,z,hit
    def sheet_of(s,k,draw,ks,w=48,h=72):
        """k pictures side by side of single things that move when touched; draw(q,i) builds one at the middle of q."""
        o=Image.new('RGBA',(w*2*k,h*2))
        for i in range(k):
            q=Place(s.key,seed=i+1,z0=4,nx=w,ny=64,nz=80); q.H=np.full((w,64),4); q.land(q.H,np.full((w,64),0),np.full((w,64),0,np.uint16)); draw(q,w/2,20.,i); im,_g,y,z,hit=q.view({**ks,'bloom':0},south=0)
            t=math.radians(42.); foot=int(((64-20)*math.cos(t))*2); a=Image.fromarray(np.dstack([im,hit*np.uint8(255)])); o.paste(a.crop((0,foot-h*2+12,w*2,foot+12)),(i*w*2,0))       # its foot is 12 pixels from the bottom
        return o
    def done(s,posts=None,**ks):
        """Bare first, then with everything on it."""
        ks={'sunc':(.6,.6,.7),'amb':(.22,.22,.28),'fill':(.18,.18,.22),**ks}; top=s.cy+s.h/2
        bare=s.view(ks)[0]; kept=s.g.copy()
        for f in s.lie: f()
        im,glow,y,z,hit=s.view(ks); H,W=glow.shape; tall=hit&(z>s.z0+6)&(y<top)
        a=np.where(tall,254-np.clip((top-y)//BAND,0,150),255).astype(np.uint8)
        q=lambda A:np.asarray(Image.fromarray((np.clip(A,0,1)*255).astype(np.uint8)).resize((W//4,H//4),Image.BOX))
        xi=np.clip(np.arange(W)//2,0,s.nx-1)[None]; yi=np.clip(y,0,s.ny-1).astype(int)
        wet=s.wet[xi,yi]&(z<s.z0+2) if s.wet is not None else np.zeros((H,W))
        far=(abs(im.astype(int)-bare).max(2)>10)
        mp=np.dstack([q(glow),q(wet*1.),q(far*1.)])
        P=s.sheet_of(posts[1],posts[2],ks) if posts else None
        if len(sys.argv)>1: Image.fromarray(im).save(sys.argv[1]); P and P.save(sys.argv[1]+'_posts.png'); print('tall',tall.mean()); return
        os.makedirs(OUT,exist_ok=True); f=os.path.join(OUT,'duel_'+s.key)
        Image.fromarray(np.dstack([im,a])).save(f+'.webp',quality=92,exact=True,method=4)
        m=48; x0,x1=int((s.cx-s.w/2-m)*2),int((s.cx+s.w/2+m)*2); t=math.radians(42.); r0=int((s.ny-top-m)*math.cos(t)*2); r1=min(H,int((s.ny-top+s.h+m)*math.cos(t)*2))
        if s.lie: Image.fromarray(bare[r0:r1,x0:x1]).save(f+'_bare.webp',quality=90,method=4)
        Image.fromarray(mp).save(f+'_map.png')
        if P: P.save(f+'_posts.webp',quality=92,exact=True)
        json.dump({'size':[W,H],'bare':[x0,r0,x1-x0,r1-r0],'solids':s.solids,**({'posts':[[round(float((x-s.cx)*.75),1),round(float((s.cy-y)*.75),1),int(i)] for x,y,i in posts[0]]} if posts else {})},open(f+'.json','w'))
        print(s.key,W,H,'bare',x1-x0,r1-r0,'kB',[os.path.getsize(f+e)//1024 for e in('.webp','_bare.webp','_map.png') if os.path.exists(f+e)])
mats({'wax1':'#d9cdb4','wax2':'#b9a988'}); mat('flame','#ffe7a0',1.5); mat('flame2','#ff9a3a',1.2)
