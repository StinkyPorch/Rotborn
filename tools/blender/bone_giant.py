"""The bone giant (2026-12-31, picked by the user): the skeleton of a dragon lying across the cavern: models/caverns/giant.glb.
Run:  blender -b -P tools/blender/bone_giant.py [-- fast]
Its tail lies on the lookout of corner 0, its lower jaw on that of corner 2 (ring_caves.gd); you walk along its back and
through its skull. Points below are the game's (x, up, z). Meshes:
  GiantBone   all you can stand on or bump into (its own collision)   GiantGrow  caps and moss at the sides
  GiantEyes   the glow in the sockets                                 GiantVines what hangs (alpha: how far down)
Two of its legs stand on the floor: enemies climb those. All else stays 8.8 m up, over the Rot King's head.
Prints PATH, WING (the ways up the legs) and what the checks find (bone_giant.gd)."""
import os,sys,math,random,time
D=os.path.dirname(os.path.abspath(__file__)); _s=open(os.path.join(D,"ring_caves.py")).read(); T0=time.time()
FAST="fast" in sys.argv
exec(compile(_s.split("# the floor of the cave: level")[0].replace("os.path.abspath(__file__)","r'"+os.path.join(D,"x")+"'"),"a","exec"))
exec(compile("MESH=[]\ndef put"+_s.split("MESH=[]\ndef put")[1].split("bpy.ops.wm.read_factory")[0].replace('"CAVE"','"GIANT"'),"b","exec"))
exec(compile("VI,VD"+_s.split("\nVI,VD")[1].split("b=Body([]); N=0")[0],"c","exec"))
OUT=os.path.join(D,"..","..","models","caverns","giant.glb"); rr=random.Random(8)
bpy.ops.wm.read_factory_settings(use_empty=True)
# ---- the way along it
WAY=[(29.6,14.03,-32.3),(26.7,14.25,-30.3),(24.3,15.2,-24.5),(21,17.0,-13),(17.5,17.9,0),(11.5,17.9,12.6),(1.5,17.2,20.3),(-8.5,16.35,23.6),(-16,16.0,26),(-22.6,15.4,28.5),(-26.6,14.5,30.6),(-29.7,14.03,32.3)]
_q=np.array([tuple(p) for p in curve([V(G(p)) for p in WAY],400)]); _l=np.concatenate([[0],np.cumsum(np.linalg.norm(np.diff(_q[:,:2],axis=0),axis=1))]); LEN=_l[-1]
SS=np.arange(0,LEN,.5); W3=np.stack([np.interp(SS,_l,_q[:,k]) for k in range(3)],1)
for _ in range(6): W3[1:-1,2]=(W3[:-2,2]+2*W3[1:-1,2]+W3[2:,2])/4
at=lambda s:np.array([np.interp(s,SS,W3[:,k]) for k in range(3)])
def dirs(s): d=at(min(s+.6,LEN-.5))-at(max(s-.6,0)); d[2]=0; d/=np.linalg.norm(d); return d,np.array([-d[1],d[0],0])   # forwards, left
near_s=lambda x,z:float(SS[np.argmin(np.hypot(W3[:,0]-x,W3[:,1]+z))])
S_PEL,S_LUM,S_RIB0,S_NECK,S_SK,S_MOUTH=near_s(20.2,-9.6),near_s(17.5,0),near_s(14.6,7.6),near_s(3.0,19.4),near_s(-16,26),near_s(-22.6,28.5)
# distance, place along it and side of every spot on the map, once
GX=np.arange(-52,52,.25); gx,gy=np.meshgrid(GX,GX,indexing="ij"); q=np.stack([gx.ravel(),gy.ravel()],1); bd=np.full(len(q),1e9); bs=np.zeros(len(q)); sg=np.ones(len(q))
for i in range(len(W3)-1):
    a=W3[i,:2]; e=W3[i+1,:2]-a; t=np.clip(((q-a)@e)/(e@e),0,1); r=q-a-t[:,None]*e; d=np.hypot(r[:,0],r[:,1]); k=d<bd; bd[k]=d[k]; bs[k]=SS[i]+.5*t[k]; sg[k]=np.sign(e[0]*r[k,1]-e[1]*r[k,0])
N=len(GX); LAT=(bd*sg).reshape(N,N); SGR=bs.reshape(N,N); HGR=np.interp(SGR,SS,W3[:,2])
def look(A,P):
    u=np.clip((P[:,0]+52)/.25,0,N-1.001); v=np.clip((P[:,1]+52)/.25,0,N-1.001); i=u.astype(int); j=v.astype(int); u=u-i; v=v-j
    return (A[i,j]*(1-u)+A[i+1,j]*u)*(1-v)+(A[i,j+1]*(1-u)+A[i+1,j+1]*u)*v
# ---- the spine: how thick, a joint every VERT m
VERT=2.9; RS=lambda s:np.interp(s,[0,5,12,S_PEL,S_LUM,S_RIB0+6,S_NECK,S_SK-6,S_SK],[1.0,1.35,1.9,2.6,2.65,2.75,2.45,2.35,2.3])
HALFW=lambda s:RS(s)*.83
def cap_b(P,pts,rs,pad=2.2):   # round limbs, only where they are
    a=np.array(pts); m=np.max(rs)+pad; k=np.all((P>a.min(0)-m)&(P<a.max(0)+m),axis=1); d=np.full(len(P),9.0)
    if k.any(): d[k]=caps(P[k],[tuple(p) for p in pts],list(rs))
    return d
# ---- ribs, side spurs, hips
LIMBS=[]; KNOBS=[]; RIBTIPS=[]
s=4.0; n=0
while s<S_SK-7.5:
    p=at(s); f,o=dirs(s); r=float(RS(s)); n+=1; big=(r-1.0)/1.7
    for k in (1,-1):
        w=HALFW(s)
        KNOBS.append(([p+o*k*w*.95+(0,0,-r*.55),p+o*k*(w+.75*big+.35)+(0,0,-.10)-f*.25,p+o*k*(w+.95*big+.4)+(0,0,.40+(1.55 if n%2 else 1.05)*big)-f*(.45+1.0*big)],[.66*r/2.4,.50*r/2.4,.11]))
    if S_RIB0<=s<=S_NECK-1:
        t=(s-S_RIB0)/(S_NECK-1-S_RIB0); L=(7.6+3.0*math.sin(t*math.pi)); L=min(L+rr.uniform(-.7,.7),p[2]-9.3); ow=3.0+1.9*math.sin(t*math.pi*.9+.2)
        for k in (1,-1):
            broke=(n+k)%7==0
            ribs=[p+o*k*r*.55+(0,0,-r*.75),p+o*k*(r+ow*.55)+(0,0,-r*.55-.2),p+o*k*(r+ow)+(0,0,-r*.6-L*.25),p+o*k*(r+ow*1.02)+(0,0,-r*.6-L*.5)+f*.5,p+o*k*(r+ow*.72)+(0,0,-r*.5-L*.75)+f*1.0,p+o*k*(r+ow*.25)+(0,0,-L)+f*1.4]
            c=np.array([tuple(x) for x in curve([V(tuple(x)) for x in ribs],14)]); rs=np.interp(np.linspace(0,1,15),[0,.2,.6,1],[.80,.56,.48,.12])
            if broke: c=c[:9]; rs=rs[:9]
            LIMBS.append((c,rs)); RIBTIPS.append(c[-1])
    s+=VERT
HIP=at(S_PEL); HF,HO=dirs(S_PEL)
def hips(P):
    d=np.full(len(P),9.0)
    for k in (1,-1):   # a wing of bone each side, hollowed, with a hole through it
        c=HIP+HO*k*3.9+np.array([0,0,-1.1]); q=P-c; u=q@HF; v=q@HO*k; z=q[:,2]; m=(np.abs(u)<7)&(np.abs(v)<5)&(np.abs(z)<6)
        if not m.any(): continue
        u,v,z=u[m],v[m],z[m]; v=v-.35*z*.9-.05*u*u*.6; e=(np.sqrt((u/3.7)**2+((z-.1*u)/2.5)**2+(v/.75)**2)-1)*.75
        hole=np.sqrt(((u+.7)/1.25)**2+((z+.8)/.85)**2)-1; e=np.maximum(e,-hole*.85); d[m]=np.minimum(d[m],e)
    return d
def on(s0,k,l,z): p=at(s0); return p+dirs(s0)[1]*k*l+np.array([0,0,z])      # l m to the side k of the back, z over it
INNER=1 if dirs(S_LUM)[1]@-at(S_LUM)>0 else -1                          # the map's middle, with the altar's tower
S_SH=S_NECK+1.0; WING={}; LEG={}
for k in (1,-1):
    g=.80 if k==INNER else 1.0
    sh,el,wr=on(S_SH,k,1.9,-1.0),on(S_SH-6.5,k,7.2*g,3.0),on(S_SH+2.6,k,9.2*g,6.6); WING[k]=(wr,g)
    LIMBS.append(([tuple(on(S_SH+2.5,k,1.6,-1.6)),tuple(sh),tuple(on(S_SH-3.6,k,3.4,-.9))],[.7,1.25,.45]))   # shoulder blade
    LIMBS.append(([tuple(sh),tuple((sh*.55+el*.45)+(0,0,.5)),tuple(el)],[1.05,.62,.88])); LIMBS.append(([tuple(el),tuple((el+wr)/2+(0,0,.35)),tuple(wr)],[.82,.50,.74]))
# legs: the hind one on the outside and the front one on the inside stand on the floor (clear in seeds 5, 11, 23), the others hang
FEET={"hind":np.array(G((25.0,0.0,-2.0))),"fore":np.array(G((-6.0,0.0,14.0))),"hind2":np.array(G((12.6,0.0,-9.0)))}   # (2027-01-01: the other hind leg hung in the air, far too short)
up3=lambda x,z:np.array([x[0],x[1],z])
for nm,s0,k,stand in (("hind",S_PEL,-INNER,1),("fore",S_SH+.6,INNER,1),("hind2",S_PEL,INNER,1),("fore",S_SH+.6,-INNER,0)):
    f,o=dirs(s0)
    if stand:
        ft=FEET[nm]; hp=on(s0,k,1.9 if nm=="fore" else 2.9,-1.6)
        if nm=="hind": kn=on(s0+6.6,k,6.9,-5.6); an=up3(ft-f*2.3+o*k*.2,5.0)
        elif nm=="hind2": kn=on(s0+4.2,k,6.2,-5.9); an=up3(ft-f*2.1-o*k*.2,4.8)
        else: kn=up3((hp*.55+ft*.45)-f*1.6+o*k*1.0,hp[2]-5.4); an=up3(ft-f*1.2,3.7)
        bs_=up3(ft,.55); LIMBS.append(([tuple(hp),tuple((hp+kn)/2+(0,0,.4)),tuple(kn)],[1.2,.74,.98])); LIMBS.append(([tuple(kn),tuple((kn+an)/2),tuple(an)],[.86,.52,.68])); LIMBS.append(([tuple(an),tuple((an*.45+bs_*.55)),tuple(bs_)],[.66,.42,.62]))
        LEG[nm,1]=([hp,kn,an,bs_],s0,k)
    else:
        if nm=="hind": hp,kn,an=on(s0,k,3.7,-1.5),on(s0+5.2,k,5.9,-2.4),on(s0-.6,k,6.5,-4.6)
        else: hp,kn,an=on(s0,k,1.9,-1.4),on(s0+.6,k,5.4,-3.2),on(s0+3.8,k,5.6,-4.9)
        LIMBS.append(([tuple(hp),tuple((hp+kn)/2+(0,0,.3)),tuple(kn)],[1.15,.70,.92])); LIMBS.append(([tuple(kn),tuple((kn+an)/2-(0,0,.25)),tuple(an)],[.80,.48,.62])); LEG[nm,0]=([hp,kn,an],s0,k)
# ---- the skull, in its own measures: a forwards, b left, z over the chamber's floor
C0=at(S_SK); SF=at(S_MOUTH)-C0; SF[2]=0; SF/=np.linalg.norm(SF); SO=np.array([-SF[1],SF[0],0])
L3=lambda a,b,z:tuple(C0+SF*a+SO*b+np.array([0,0,z]))
def ell(a,b,z,c,r):
    x=np.sqrt(((a-c[0])/r[0])**2+((b-c[1])/r[1])**2+((z-c[2])/r[2])**2); return (x-1)*min(r)
HORN=[[(-1.2,k*3.0,5.0),(-4.2,k*4.3,6.9),(-8.2,k*5.5,7.9),(-12.2,k*5.9,8.9),(-15.8,k*5.2,11.2)] for k in (1,-1)]; HR=[1.35,1.10,.84,.55,.09]
HORN2=[[(-2.4,k*4.2,3.4),(-5.0,k*6.1,3.9),(-8.4,k*7.2,5.6)] for k in (1,-1)]; HR2=[.92,.60,.08]
SPIKES=[([(a,k*b,z),(a-.9*q,k*(b+.75*q),z+.35*q),(a-2.1*q,k*(b+1.1*q),z+u*q)],[.50*q,.32*q,.07]) for k in (1,-1) for a,b,z,q,u in ((4.6,3.6,5.7,.8,1.4),(2.6,4.2,5.4,1.0,1.5),(.4,4.2,4.9,1.15,1.4),(3.2,4.6,1.9,.9,.2),(.4,5.0,1.3,1.2,.1),(-2.0,4.7,.3,1.15,-.2))]   # brow, then cheek
def horn(P,pts,rs,ring):
    c=np.array([tuple(x) for x in curve([V(L3(*p)) for p in pts],14)]); r=np.interp(np.linspace(0,1,15),np.linspace(0,1,len(rs)),rs); d=cap_b(P,c,r,2.5); k=d<1.5
    if k.any(): u=np.linalg.norm(P[k]-c[0],axis=1); d[k]+=ring*np.sin(u*6.0)*np.clip(u/3,0,1)*np.clip((14-u)/8,.2,1)
    return d
JS=[S_SK+3,S_MOUTH,S_MOUTH+3,LEN-3.6,LEN-2.0,LEN]; JW=[3.4,2.85,2.6,2.4,1.7,1.4]   # half the jaw's width (the vine of the lookout hangs close by)
def skull(P,floor):
    a=(P-C0)@SF; b=(P-C0)@SO; z=P[:,2]-C0[2]; B=np.abs(b); jaw=look(LAT,P); s_=look(SGR,P)
    d=ell(a,b,z,(-.6,0,2.2),(5.6,5.0,4.5))
    d=smin(d,ell(a,b,z,(3.2,0,4.4),(4.2,3.7,2.1)),1.2)                                                      # forehead
    sn=np.interp(a,[2,5,9,14],[3.4,2.6,1.85,1.45]); top=np.interp(a,[2,5,8,11.5,13,15],[6.4,5.7,4.85,4.35,4.55,3.2]); low=np.interp(a,[2,6,10,15],[3.2,3.15,2.85,2.35])
    mid=(top+low)/2; hh=(top-low)/2; box=np.maximum((np.sqrt((b/sn)**2+((z-mid)/hh)**4)-1)*np.minimum(sn,hh)*.8,np.maximum(a-14.7+.34*b*b+.5*np.exp(-(b/.16)**2),1.0-a)); d=smin(d,box,.9)   # the long upper jaw
    d=smin(d,caps(np.stack([a,B,z],1),[(1.5,4.1,5.0),(4.2,3.95,5.5),(6.4,2.7,5.2)],[.8,.85,.5]),.5)          # brows
    d=smin(d,caps(np.stack([a,B,z],1),[(7.2,2.5,3.1),(4.6,4.2,1.9),(1.2,4.9,1.5),(-1.8,4.7,1.2)],[.55,.72,.75,.8]),.5)   # cheek bones
    d=smin(d,caps(np.stack([a,b,z],1),[(5.5,0,5.6),(9,0,4.8),(12,0,4.4)],[.5,.4,.3]),.6)                    # the ridge of the nose
    d=np.maximum(d,-(np.sqrt(((a-4.0)/1.55)**2+((z-3.75)/1.22)**2+((B-4.55)/1.75)**2)-1)*1.2)              # sockets
    d=np.maximum(d,-caps(np.stack([a,B,z],1),[(14.9,.62,3.85),(13.6,.85,4.25),(12.3,1.1,4.1)],[.38,.50,.3]))   # nostrils
    # the lower jaw: a floor from the chamber out to its tip, sides rising to the hinge
    hw=np.interp(s_,JS,JW); dz=P[:,2]-floor; flat=np.maximum(np.abs(jaw)-hw,np.abs(dz+.75)-.75+.22*np.clip(np.abs(jaw)/hw,0,1)**4*-1)
    flat=np.where(s_>LEN-.55,np.maximum(flat,look(DGR,P)-hw),flat); flat=np.maximum(flat,S_SK+1-s_)
    J=[(-1.6,4.2,1.0),(1.5,4.2,-.9),(5.0,3.35,-1.0)]
    d2=smin(flat,caps(np.stack([a,B,z],1),J,[.9,1.05,.75]),.6)
    rim=np.hypot(np.abs(jaw)-hw,dz+.15)-.42; rim=np.maximum(rim,np.maximum(S_SK+4-s_,s_-(LEN-3.7))); d2=smin(d2,rim,.35); d=smin(d,d2,.25)
    # hollow: the chamber, the way in at the back, the way out over the jaw, a window in each temple
    room=np.maximum(ell(a,b,z,(-.35,0,1.55),(4.6,4.0,3.35)),-z+0*a)
    back=np.maximum(np.maximum(np.hypot(jaw,np.maximum(dz-1.45,0))-2.05,-dz),np.maximum(-9.5-a,a-0))
    out=np.maximum(np.maximum(np.hypot(jaw,np.maximum(dz-1.4,0))-np.interp(a,[0,4,9],[2.8,2.6,2.45]),-dz),np.maximum(-a,a-15))
    win=np.sqrt(((a+1.2)/1.15)**2+((z-2.7)/.95)**2)-1; win=np.maximum(win,2-B)
    hol=smin(smin(room,back,.35),out,.35); hol=np.maximum(hol,-dz-.0); d=np.maximum(d,-hol); d=np.maximum(d,-win)
    for h_,r_,g_ in [(x,HR,.055) for x in HORN]+[(x,HR2,.03) for x in HORN2]+[(x,y,0) for x,y in SPIKES]: d=smin(d,horn(P,h_,r_,g_),.45)
    return d
DGR=bd.reshape(N,N)
def giant(P):
    out=np.full(len(P),2.0); dist=look(DGR,P); fl=look(HGR,P); m=(dist<14.5)&(P[:,2]<fl+16)
    if not m.any(): return out
    P=P[m]; dist=dist[m]; fl=fl[m]; s=look(SGR,P); lat=dist; r=RS(s); ph=(s-4.0)/VERT; w=.5+.5*np.cos(TAU*ph); dz=P[:,2]-fl
    u_=np.clip((-dz-.25*r)/(.6*r),0,1); thick=r*((.92+.12*w)*(1-u_)+(.74+.34*w**2.5)*u_); d=np.hypot(lat,dz+r*.55)-thick                                                        # waisted between its joints
    d=np.where(s>S_SK-1.5,np.maximum(d,s-S_SK+1.5),d); nose=np.hypot(lat,0)
    for q_ in KNOBS: d=smin(d,cap_b(P,*q_),.38)
    for q_ in LIMBS: d=smin(d,cap_b(P,*q_),.5)
    h=hips(P); d=smin(d,h,.7)
    low=dz<-.25; crown=.10*np.clip(lat/(r*.83),0,1.3)**2+.05*w**8                                                   # flat along its back, a groove at each joint
    walk=np.maximum(dz+crown,-(1.0)*(HWALK(s)+.35-lat)); body=np.hypot(lat,dz+r*.55)-thick
    d=np.where(lat<HWALK(s)+.35,np.maximum(d,dz+crown),d)
    a=(P-C0)@SF; k=(a>-13.5)&(a<18)
    if k.any(): d[k]=smin(d[k],skull(P[k],fl[k]),.3); a_=a[k]; e=d[k]; dzk=dz[k]; j=(a_>-9)&(a_<-2.5); e[j]=np.maximum(e[j],-np.maximum(np.hypot(lat[k][j],np.maximum(dzk[j]-1.45,0))-2.05,-dzk[j])); d[k]=e
    crack=np.abs(vn(P*np.array([1,1,.6]),.62,3)); off=np.where((np.abs(dz)<.5)&(lat<2.8),0,1); d=d+.05*vn(P,1.1,5)+.16*np.clip(1-crack/.05,0,1)*off
    # (2027-01-01: it was smooth as soap. Old bone: long furrows, finer cracks across them, bits broken out)
    fur=np.abs(vn(P*np.array([1,1,.45]),1.5,11)); cr2=np.abs(vn(P,1.25,13)); chip=np.clip(vn(P,.8,17)-.30,0,1)
    d=d+off*(.085*np.clip(1-fur/.16,0,1)**2+.10*np.clip(1-cr2/.05,0,1)+.22*chip)
    out[m]=d; return out
HWALK=lambda s:RS(s)*.80
VOX=.42 if FAST else .215
lo=tuple(W3.min(0)-np.array([15,15,0])); lo=(lo[0],lo[1],-.6); hi=W3.max(0)+15
bone=surface(lo,(hi[0],hi[1],31.0),VOX,giant,.0 if not FAST else .0); print("surface %.0fs"%(time.time()-T0),len(bone.verts))
# only the biggest piece
seen=set(); best=[]; bone.verts.ensure_lookup_table()
for v in bone.verts:
    if v in seen: continue
    st=[v]; seen.add(v); isl=[]
    while st:
        x=st.pop(); isl.append(x)
        for e in x.link_edges:
            y=e.other_vert(x)
            if y not in seen: seen.add(y); st.append(y)
    if len(isl)>len(best): best=isl
gone=set(bone.verts)-set(best); bmesh.ops.delete(bone,geom=list(gone),context="VERTS"); print("loose bits off:",len(gone))
bmesh.ops.smooth_vert(bone,verts=bone.verts,factor=.18,use_axis_x=True,use_axis_y=True,use_axis_z=True); bone.normal_update(); T=BVHTree.FromBMesh(bone)
# ---- colour
co=np.array([tuple(x.co) for x in bone.verts]); no=np.array([tuple(x.normal) for x in bone.verts]); K=lambda x:np.array(h(x))
DIRS=[V(d).normalized() for d in ((0,0,1),(1,0,.5),(-1,0,.5),(0,1,.5),(0,-1,.5),(.6,.6,-.5),(-.6,-.6,-.5))]
occ=np.array([sum(1 for d in DIRS if (lambda e:e.dot(v.normal)>.05 and T.ray_cast(v.co+v.normal*.03,e,1.5)[0])((d+v.normal*1.05).normalized())) for v in bone.verts])/len(DIRS)
dist=look(DGR,co); s_=look(SGR,co); dz=co[:,2]-look(HGR,co); g=np.clip(.55+.55*vn(co,.45,2)+.35*vn(co*np.array([1,1,.35]),1.7,4),0,1)[:,None]
c=K("6f6048")+(K("b3a584")-K("6f6048"))*g
crack=np.abs(vn(co*np.array([1,1,.6]),.62,3)); c=c*(1-.62*np.clip(1-crack/.075,0,1)*np.where((np.abs(dz)<.5)&(dist<2.8),.3,1))[:,None]
st=np.clip(vn(co*np.array([1.6,1.6,.22]),1.3,7)*1.6,0,1)*np.clip(1-np.abs(no[:,2])*1.6,0,1); c=c*(1-.38*st)[:,None]                    # dark runs down its sides
way=np.exp(-(dist/1.15)**2)*(dz>-.6)*(dz<.6)
mo=np.clip((no[:,2]-.48)*2.6+vn(co,.55,5)*1.5+vn(co,1.9,6)*.7-1.05*way-.10,0,1)*np.clip((no[:,2]-.15)*3,0,1); mo=mo*np.where((dist<3.4)&((co-C0)@SF>-6)&((co-C0)@SF<6)&(dz<3)&(dz>-.5),.35,1)
mc=(K("1d2c12")+(K("39501f")-K("1d2c12"))*np.clip(.5+.8*vn(co,2.3,8),0,1)[:,None]); c=c*(1-mo[:,None]*.93)+mc*mo[:,None]*.93
c=c*(1-.66*occ)[:,None]; al=np.zeros(len(co)); print("painted %.0fs"%(time.time()-T0))
b=Body([]); b.parts=[(bone,[(*x,y) for x,y in zip(c,al)])]
IV,IVD=h("c9bc98"),h("6b5a3c")
def tooth(p,d,L,r,lean):
    p,d,lean=V(tuple(p)),V(tuple(d)).normalized(),V(tuple(lean)); x=(lean-d*lean.dot(d)).normalized(); y=d.cross(x); bm=bmesh.new(); R=[]
    for t,k in ((-.25,.95),(0,1.08),(.12,.98),(.35,.84),(.6,.62),(.82,.36),(1,.05)):
        q=p+d*L*t+x*L*(.16*math.sin(max(t,0)*2.6)); R.append([bm.verts.new(q+x*math.cos(a*TAU/8)*r*k+y*math.sin(a*TAU/8)*r*k*.8) for a in range(8)])
    for A,B in zip(R,R[1:]):
        for a in range(8): bm.faces.new((A[a],A[(a+1)%8],B[(a+1)%8],B[a]))
    bm.faces.new(R[-1]); bm.faces.new(R[0][::-1]); bmesh.ops.recalc_face_normals(bm,faces=bm.faces); b.add(bm,IV,.35,lambda co_,n_:mix(IVD,IV,((co_-p).dot(d))/L*1.6+.2+.3*n3(co_,3)))
for k in (1,-1):
    for j in range(10):   # above: out along the edge of the jaw, two long ones in front
        a=4.9+j*.98; sn=np.interp(a,[2,5,9,14],[3.4,2.6,1.85,1.45])*.86; z=float(np.interp(a,[2,6,10,15],[3.2,3.15,2.85,2.35])); L=[.55,.65,.75,.7,.8,.9,.8,.9,1.0,.8][j]
        tooth(L3(a,k*sn,z+.15),(SF*.06+SO*k*.10+np.array([0,0,-1])),L,.17+.09*L,SO*k)
    for j in range(7):   # below: the rim of the way out
        s0=S_MOUTH-1.6+j*1.15
        if s0>LEN-3.9: break
        p=at(s0); f,o=dirs(s0); hw=float(np.interp(s0,JS,JW)); L=[.7,.9,1.0,.8,1.0,1.35,.8][j]; tooth(p+o*k*(hw+.12)+(0,0,.10),(o*k*.18+np.array([0,0,1])),L,.17+.09*L,o*k)
OLD=lambda co_,n_:mix(h("5f523c"),h("a89a78"),.55+.6*n3(co_,.7)+.35*n3(co_,2.4)-.25*max(0,-n_.z))
def bone_rod(pts,rs,seg=8):   # long bones, thick at their joints
    c=[V(tuple(x)) for x in pts]; b.tube(c,rs,(0,0,0),0,seg,max(8,int(sum((x-y).length for x,y in zip(c,c[1:]))/.55)),OLD)
def claw(p,q,e,r_): b.tube([V(tuple(p)),V(tuple(q)),V(tuple(e))],[r_,r_*.7,.03],(0,0,0),.35,8,8,lambda co_,n_:mix(h("2e2519"),h("6f5f45"),.4+.6*n3(co_,2)))
FING={}
for k in (1,-1):
    wr,g=WING[k]; FING[k]=[]; s1=S_SH+2.6
    claw(wr+(0,0,.3),on(s1+1.9,k,9.4*g,8.0),on(s1+3.6,k,9.0*g,7.2),.45)
    for (d1,l1,z1),(d2,l2,z2),(d3,l3,z3) in (((-8,10.6,7.4),(-15,11.6,4.2),(-20.5,11.4,-1.2)),((-7,11.4,4.0),(-12.5,12.4,-1.0),(-16.5,12.0,-6.0)),((-4.4,11.6,1.6),(-8.0,12.7,-3.8),(-10.2,12.2,-8.6)),((-1.2,11.2,.8),(-2.8,12.3,-4.4),(-3.2,11.7,-9.4))):
        A,B_,C_=on(s1+d1,k,l1*g,z1),on(s1+d2,k,l2*g,z2),on(s1+d3,k,l3*g,z3); C_[2]=max(C_[2],9.3); c=curve([V(tuple(x)) for x in (wr,A,B_,C_)],30); FING[k].append(c)
        bone_rod(c[::2],[.52,.30,.26,.24,.36,.25,.21,.20,.29,.19,.15,.12,.05])
PLANT0=[]
for (nm,stand),(pp,s0,k) in LEG.items():
    f,o=dirs(s0); an=pp[-1]
    for a_,l_ in ((-.95,2.0),(-.3,2.5),(.3,2.5),(.95,2.0)) if stand else ((-.9,2.3),(0,2.6),(.9,2.3)):
        u=f*math.cos(a_)+o*k*math.sin(a_) if stand else f*math.cos(a_*.55)+o*k*math.sin(a_*.55)
        if stand: m1=an+u*l_*.55+(0,0,.35); e1=up3(an+u*l_,.42); bone_rod([an,m1,e1],[.50,.32,.42,.30]); claw(e1,up3(e1+u*.75,.62),up3(e1+u*1.35,-.10),.34)
        else: m1=an+u*l_*.6+(0,0,-.30); e1=an+u*l_+(0,0,-.9); bone_rod([an,m1,e1],[.46,.26,.36,.24]); claw(e1,e1+u*.7+(0,0,-.30),e1+u*.95+(0,0,-1.15),.30)
    h_=up3(an-f*1.3,.35) if stand else an-f*1.2+(0,0,-.3); bone_rod([an,h_],[.42,.25]); claw(h_,h_-f*.5+(0,0,.1 if stand else -.4),up3(h_-f*.9,-.1) if stand else h_-f*.5+(0,0,-1.1),.25)
put("GiantBone",b)
# ---- eyes (the burning ones are put in by bone_giant.gd)
G_=lambda p:tuple(round(float(x),2) for x in (p[0],p[2],-p[1]))
b=Body([])
for k in (1,-1):
    b.blob(L3(3.85,k*3.2,3.7),.30,h("ffb050"),1,(1,1,1),2); print("EYE",G_(L3(3.95,k*3.45,3.72)),G_(SO*k+SF*.35))
    for j in range(0): a=j*TAU/5; p=V(L3(4.0+math.cos(a)*.95,k*3.75,3.7+math.sin(a)*.72)); b.blob(p,.10,h("8dffc0"),1,sub=2)
put("GiantEyes",b)
# ---- caps and moss at the sides, never on the way
b=Body([]); PAL=[("5d3b6e","c79ad6"),("2f6474","93d3da"),("8a4a2e","e0a56a"),("4f6b34","b5cf86")]
def spot(s0,k,l): p=at(s0); f,o=dirs(s0); return T.ray_cast(V(tuple(p+o*k*l+(0,0,6))),V((0,0,-1)),12)
for i in range(46):
    s0=rr.uniform(4,S_SK-8); k=rr.choice((1,-1)); q=spot(s0,k,float(HALFW(s0))*rr.uniform(.98,1.12))
    if not q[0] or q[1].z<.2: continue
    cl=PAL[int(s0/9)%4]
    for j in range(rr.choice((1,2,3))):
        r=rr.uniform(.22,.62)*(1 if j==0 else .6); p=q[0]+V((rr.uniform(-.5,.5)*(j>0),rr.uniform(-.5,.5)*(j>0),-.12)); o=V(tuple(dirs(s0)[1]*k)); b.cap(p,(o*.35+V((0,0,1))),r,rr.uniform(.35,1.1)*r*2,h(cl[0]),h(cl[1]),h("9d9074"),3 if r>.4 else 0,h("cfc4a4"),.5,.35,0,i,12)
def tuft(p,n_,s1):
    for j in range(7): a=rr.uniform(0,TAU); u=V((math.cos(a),math.sin(a),0)); b.tube([p,p+u*s1*.35+V((0,0,s1*.6)),p+u*s1*.9+V((0,0,s1*rr.uniform(.5,.95)))],[.05*s1*2,.045*s1*2,.008],mix(h("24371a"),h("465f2a"),rr.random()),.7,4,3,None,.35)
for i in range(110):
    s0=rr.uniform(2,S_SK-7); k=rr.choice((1,-1)); q=spot(s0,k,float(HALFW(s0))*rr.uniform(.72,1.05))
    if q[0] and q[1].z>.5: tuft(q[0]-V((0,0,.04)),q[1],rr.uniform(.22,.5))
for i in range(26):   # on the skull and its brows
    q=T.ray_cast(V(L3(rr.uniform(-4.5,11),rr.uniform(-3.6,3.6),14)),V((0,0,-1)),16)
    if q[0] and q[1].z>.5 and q[0].z>C0[2]+3.4:
        if i%3: tuft(q[0],q[1],rr.uniform(.35,.7))
        else: cl=PAL[i%4]; b.cap(q[0]-V((0,0,.1)),(0,0,1),rr.uniform(.3,.75),rr.uniform(.4,1.0),h(cl[0]),h(cl[1]),h("9d9074"),4,h("cfc4a4"),.5,.35,0,i,14)
for i in range(16):   # shelves on its flanks
    s0=rr.uniform(8,S_NECK); k=rr.choice((1,-1)); p=at(s0); f,o=dirs(s0); o=V(tuple(o*k)); q=T.ray_cast(V(tuple(p))+o*9+V((0,0,-1.1)),-o,9)
    if q[0]: cl=PAL[int(s0/9)%4]; [b.cap(q[0]-o*.12+V((0,0,-.45*j)),(o*.3+V((0,0,1))),rr.uniform(.35,.7),.03,h(cl[0]),h(cl[1]),None,0,flat=.35,glow=.35,frill=5,seed=i+j,n=12) for j in range(3)]
def rag(A,B_,t0,t1,seed):   # what is left of the skin between two fingers
    bm=bmesh.new(); NU,NT=14,12; g_=[]
    at_=lambda c,t:(lambda x:c[int(x)].lerp(c[min(int(x)+1,30)],x-int(x)))(t*30)
    for i in range(NU+1):   # every strip ends where it tore: long along the bones, frayed between
        u=i/NU; e=.30+.62*abs(2*u-1)**1.5+.20*n3(V((u*2.3,seed,0)),1.0)+(.10 if i%2 else -.05)*(0<i<NU); e=max(.15,min(1,e)); row=[]
        for j in range(NT+1):
            t=t0+(t1-t0)*e*j/NT; p=at_(A,t).lerp(at_(B_,t),u); sag=math.sin(u*math.pi); row.append(bm.verts.new(p+V((0,0,-.35*sag))+V((n3(p,.5,seed),n3(p,.5,seed+3),n3(p,.5,seed+6)))*.45*sag))
        g_.append(row)
    for i in range(NU):
        for j in range(NT):
            c_=(g_[i][j].co+g_[i+1][j+1].co)/2
            if 0<i<NU-1 and 3<j<NT-1 and n3(c_,.8,seed+20)>.42: continue
            bm.faces.new((g_[i][j],g_[i+1][j],g_[i+1][j+1],g_[i][j+1]))
    if bm.verts: b.add(bm,(0,0,0),.7,lambda co_,n_:mix(mix(h("4a3a2a"),h("6e5840"),.5+n3(co_,.8)),h("33471f"),max(0,min(1,.35+1.6*n3(co_,.6,9)))))
for k in (1,-1):
    F_=FING[k]
    for i_,(t0,t1) in enumerate(((.10,.72),(.12,.80),(.14,.70))): rag(F_[i_],F_[i_+1],t0,t1,11*i_+5*k+7)
put("GiantGrow",b)
# ---- what hangs from it
b=Body([]); cnt=0
def hang(x,y,L):
    global cnt
    q=T.ray_cast(V((x,y,5)),V((0,0,1)),25)
    if q[0] and q[0].z-L>5.2: cnt+=1; strand(b,q[0]+V((0,0,.12)),L,300+cnt)
for i in range(20):
    s0=rr.uniform(5,S_SK-7); p=at(s0); o=dirs(s0)[1]; x=p+o*rr.uniform(-1,1)*float(RS(s0))*.95
    hang(x[0],x[1],rr.uniform(1.0,2.6))
for cc,_ in [x for x in LIMBS if len(x[0])>8]:
    for j in (4,):
        x=cc[j]
        if rr.random()<.4: hang(x[0],x[1],rr.uniform(.9,2.0))
for i in range(8): x=L3(rr.uniform(-3,12),rr.choice((1,-1))*rr.uniform(1.9,4.4),0); hang(x[0],x[1],rr.uniform(1.0,2.4))
for h_ in HORN:
    for j in (2,): x=L3(*h_[j]); q=T.ray_cast(V(x)-V((0,0,2.5)),V((0,0,1)),4); (strand(b,q[0]+V((0,0,.1)),rr.uniform(1.0,1.8),700+j) if q[0] else None)
put("GiantVines",b)
bpy.ops.object.select_all(action="SELECT"); bpy.ops.export_scene.gltf(filepath=OUT,export_format="GLB",use_selection=True,export_materials="NONE",export_vertex_color="ACTIVE",export_all_vertex_colors=False,export_active_vertex_color_when_no_material=True,export_animations=False,export_yup=True)
# ---- is it fit to walk on?
o=[o for o in MESH if o.name=="GiantBone"][0]; bm=bmesh.new(); bm.from_mesh(o.data); T=BVHTree.FromBMesh(bm); prt=[]; bad=[]; last={}
for i in range(0,int(LEN*4)):
    s0=i/4; p=at(s0); f,o=dirs(s0); hw=float(np.interp(s0,[0,5,12,S_PEL,S_NECK,S_SK-4,S_SK,S_SK+3,S_MOUTH,S_MOUTH+5,LEN],[.7,.95,1.3,1.9,1.8,1.6,3.0,2.2,1.9,1.6,.8]))
    room=2.4 if s0<S_SK-8 or s0>S_MOUTH+3 else (4.0 if abs(s0-S_SK)<1 else 2.4)
    for w in (-1,-.5,0,.5,1):
        e=V(tuple(p+o*w*hw)); q=T.ray_cast(e+V((0,0,1.2)),V((0,0,-1)),2.6); u=T.ray_cast(e+V((0,0,.5)),V((0,0,1)),room if abs(w)<.8 else 2.0)
        if not q[0]: bad.append("hole s%.1f w%+.1f"%(s0,w*hw)); last.pop(w,None); continue
        if u[0] and not (abs(w)==1 and S_SK-3<s0<S_SK+6): bad.append("low roof s%.1f w%+.1f %.1f"%(s0,w*hw,u[3]+.5))
        if w in last and abs(q[0].z-last[w])>.25: bad.append("step s%.1f w%+.1f %.2f"%(s0,w*hw,q[0].z-last[w]))
        last[w]=q[0].z
        if w==0 and i%8==0: prt.append(q[0])
print("PATH ["+", ".join("Vector3(%.1f, %.2f, %.1f)"%(p.x,p.z,-p.y) for p in prt)+"]")
print("CHAMBER (%.2f, %.2f, %.2f)"%(C0[0],C0[2],-C0[1]),"forward (%.3f, 0, %.3f)"%(SF[0],-SF[1])); print("WALK bad",len(bad),bad[:14])
print("lowest bone %.1f"%min(v.co.z for v in bm.verts))
for nm in ("hind","fore"):
    pp,s0,k=LEG[nm,1]; f,o=dirs(s0); up=np.array([0,0,1.0]); raw=[up3(pp[-1]+o*k*1.7,.05)]
    chain=pp[::-1]; rads=[.62,.68,.98,1.2]
    for i in range(3):
        a,e=chain[i],chain[i+1]; ax=(e-a)/np.linalg.norm(e-a); w=o*k*.85+up*.75; w=w-ax*(w@ax); w/=np.linalg.norm(w)
        for t in np.linspace(0,1,7)[1:]:
            c=a+(e-a)*t; hit=T.ray_cast(V(tuple(c+w*4)),V(tuple(-w)),4.5); raw.append((np.array(hit[0]) if hit[0] and (np.array(hit[0])-c)@w<1.9 else c+w*(rads[i]+.1))+w*.35)
    s1=4.0+VERT*(min(range(60),key=lambda n_:abs(4.0+VERT*(n_+.5)-s0))+.5)   # over the side of the back, between two spikes
    for l_ in (3.6,2.6,1.7,.6):
        hit=T.ray_cast(V(tuple(on(s1,k,l_,4.0))),V((0,0,-1)),9)
        if hit[0]: raw.append(np.array(hit[0])+(0,0,.12 if l_<2 else .3))
    raw=np.array(raw); le=np.concatenate([[0],np.cumsum(np.linalg.norm(np.diff(raw,axis=0),axis=1))]); n_=int(le[-1]/1.2)+1; L_=np.linspace(0,le[-1],n_+1); pt=np.stack([np.interp(L_,le,raw[:,i]) for i in range(3)],1)
    print("WING %s ["%nm+", ".join("Vector3(%.2f, %.2f, %.2f)"%(x[0],x[2],-x[1]) for x in pt)+"]"); print("WAY %s length %.1f, nearest bone along it: %s"%(nm,le[-1]," ".join("%.1f"%T.find_nearest(V(tuple((x+y)/2)))[3] for x,y in zip(pt,pt[1:]))))
# room for a brute (1.1 m round): a ball of that size along the way, to both sides of its middle
tight=[]
for i in range(0,int(LEN*4)):
    s0=i/4; o=dirs(s0)[1]; p=at(s0); wd=.6 if s0>S_MOUTH-3 and s0<LEN-2.5 else (.3 if s0>6 and s0<LEN-1.5 else 0)
    for l_ in (-wd,0,wd):
        for z_ in (1.35,1.8,2.2):
            c=V(tuple(p+o*l_+(0,0,z_))); q=T.find_nearest(c)
            if q[3]<1.1: tight.append("s%.1f side%+.1f up%.1f room%.2f at (%.1f, %.1f, %.1f)"%(s0,l_,z_,q[3],q[0].x,q[0].z,-q[0].y))
print("BRUTE tight",len(tight),tight[:12])
foot=[LEG["hind",1][0],LEG["fore",1][0]]; low=[v.co for v in bm.verts if v.co.z<8.8 and all(min((V((*(a+(b_-a)*t)[:2],0))-V((v.co.x,v.co.y,0))).length for a,b_ in zip(c,c[1:]) for t in np.linspace(0,1,9))>4.2 for c in foot)]
print("KING under 8.8 m, legs aside:",len(low),[tuple(round(x,1) for x in v) for v in low[:4]])
print("wing to the altar: %.1f"%min(math.hypot(p.x,p.y) for c in FING[INNER] for p in c)); print("done %.0fs"%(time.time()-T0))
