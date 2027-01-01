"""The eye's tower, the altar (2027-01-01): a knot of roots that burst up through the floor and swallowed the old
watchtower. models/altar/EyeTower.glb.   Run:  blender -b -P tools/blender/eye_tower.py [-- fast]
Meshes: trunk, horns, roots, slabs, ring, stalks (all wear shaders/eye_tower.gdshader). The eye itself (1.9 m round
at (0, 16.2, 0), it turns all the way round) and the small ones on the stalks are made in the game.
Vertex colour: R shade, G veins (1 = the thread, below .6 = its light on the bark), B way from the ring (0) to the
eye (1), A old stone (1) or living root (0). UV: on roots round and along the strand, on stone (a number per piece,
1 = floor slab, 0 = tower). Here x is the game's x, y = -z of the game, z up; a "turn" of 0 is the front (+Z)."""
import bpy,bmesh,sys,os,math,random,time
import numpy as np, openvdb as vdb
from mathutils import Vector as V
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree
T0=time.time(); FAST="fast" in sys.argv; TAU=math.tau; D=os.path.dirname(os.path.abspath(__file__))
OUT=os.path.join(D,"..","..","models","altar","EyeTower.glb"); rr=random.Random(21)
EYE=np.array([0,0,16.2]); CLEAR=2.38
say=lambda *a:print("[%3.0fs]"%(time.time()-T0),*a,flush=True)
A_=lambda *a:np.array(a,float)
def out(t): return A_(math.sin(t),-math.cos(t),0)          # the way a turn looks
def pol(t,r,z): return A_(math.sin(t)*r,-math.cos(t)*r,z)
def sst(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
unit=lambda v:v/max(np.linalg.norm(v),1e-9)
# ---- noise, distances
R0=np.random.default_rng(4).random((32,32,32)).astype(np.float32)
def vn(P,f,o=0):
    q=np.asarray(P)*f+o*7.3; i=np.floor(q).astype(int); t=q-i; t=t*t*(3-2*t); i%=32; j=(i+1)%32
    x0,y0,z0=i.T; x1,y1,z1=j.T; u,v,w=t.T; L=lambda a,b,k:a+(b-a)*k
    return L(L(L(R0[x0,y0,z0],R0[x1,y0,z0],u),L(R0[x0,y1,z0],R0[x1,y1,z0],u),v),L(L(R0[x0,y0,z1],R0[x1,y0,z1],u),L(R0[x0,y1,z1],R0[x1,y1,z1],u),v),w)*2-1
def n1(x,o=0): x=np.atleast_1d(np.asarray(x,float)); return vn(np.stack([x,np.full_like(x,o*.37+.5),np.full_like(x,o*.71+.5)],1),1.0,o)
def smin(a,b,k): h=np.clip(.5+.5*(b-a)/k,0,1); return b+(a-b)*h-k*h*(1-h)
def even(q,n): l=np.concatenate([[0],np.cumsum(np.linalg.norm(np.diff(q,axis=0),axis=1))]); return np.stack([np.interp(np.linspace(0,l[-1],n),l,q[:,k]) for k in range(q.shape[1])],1)
def curve(pts,n):   # a soft line through points, evenly spaced
    p=[np.array(x,float) for x in pts]; p=[2*p[0]-p[1]]+p+[2*p[-1]-p[-2]]; o=[]
    for a,b,c,d in zip(p,p[1:],p[2:],p[3:]):
        for t in np.linspace(0,1,12,endpoint=False): o.append(.5*(2*b+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3))
    return even(np.array(o+[p[-2]]),n)
def soften(p,n=3):
    p=np.array(p,float)
    for _ in range(n): p[1:-1]=(p[:-2]+2*p[1:-1]+p[2:])/4
    return p
class Strand:
    """A root: a line with a thickness, and a frame carried along it so that its skin has a round and an along."""
    def __init__(s,pts,rad,lobes=5,amp=.16,seed=0):
        s.c=np.array(pts,float); n=len(s.c); s.r=np.array(rad,float) if np.ndim(rad) else np.full(n,float(rad)); s.lobes=lobes; s.amp=amp; s.seed=seed
        s.l=np.concatenate([[0],np.cumsum(np.linalg.norm(np.diff(s.c,axis=0),axis=1))]); t=np.gradient(s.c,axis=0); s.t=t/np.linalg.norm(t,axis=1)[:,None]
        x=unit(np.cross(s.t[0],A_(.3,.2,.93) if abs(s.t[0][2])<.8 else A_(1,0,0))); X=[]
        for q in s.t: x=unit(x-q*(x@q)); X.append(x)
        s.x=np.array(X); s.y=np.cross(s.t,s.x); s.tiles=max(1,round(TAU*float(s.r.max())/1.3))
    def near(s,P,pad=.7):   # distance to the skin, how far along, the angle round it, the thickness there
        d=np.full(len(P),9.0); L=np.zeros(len(P)); A=np.zeros(len(P)); R=np.ones(len(P)); m0=s.r.max()+pad
        box=np.nonzero(np.all((P>s.c.min(0)-m0)&(P<s.c.max(0)+m0),axis=1))[0]
        if not len(box): return d,L,A,R
        Q=P[box]
        for i in range(len(s.c)-1):
            a,b=s.c[i],s.c[i+1]; m=max(s.r[i],s.r[i+1])+pad; k=np.nonzero(np.all((Q>np.minimum(a,b)-m)&(Q<np.maximum(a,b)+m),axis=1))[0]
            if not len(k): continue
            e=b-a; p=Q[k]; t=np.clip(((p-a)@e)/(e@e),0,1); q=p-a-t[:,None]*e; r=s.r[i]+(s.r[i+1]-s.r[i])*t; x=np.linalg.norm(q,axis=1)-r
            g=box[k]; w=x<d[g]; g=g[w]; t=t[w]; q=q[w]; d[g]=x[w]; L[g]=s.l[i]+(s.l[i+1]-s.l[i])*t; R[g]=r[w]
            f=lambda M:np.einsum("ij,ij->i",q,M[i]+(M[i+1]-M[i])*t[:,None]); A[g]=np.arctan2(f(s.y),f(s.x))
        return d,L,A,R
    def sdf(s,P):
        d,L,A,R=s.near(P); k=d<.65
        if k.any():   # sinews: rounded strips with sharp creases between
            a,l=A[k],L[k]; h1=np.abs(np.cos(a*s.lobes/2+1.9*n1(l*.45,s.seed)+.6*np.sin(a+s.seed)))**.75; h2=np.abs(np.cos(a*(s.lobes+2)/2+2.3*n1(l*.6,s.seed+9)+2))**.75
            d[k]-=np.minimum(R[k],.9)*s.amp*(h1*.7+h2*.45-.62+.35*n1(l*1.3,s.seed+4))
        return d
# ---- collecting the meshes
class Body:
    def __init__(s): s.v=[]; s.n=[]; s.uv=[]; s.a=[]; s.g=[]
    def add(s,tri,nor,uv,a=0.,g=0.):   # triangles (k,3,3), normals the same, uv (k,3,2)
        k=len(tri); s.v.append(np.asarray(tri,float)); s.n.append(np.asarray(nor,float)); s.uv.append(np.array(uv,float)); s.a.append(np.full((k,3),float(a))); s.g.append(np.full((k,3),float(g)))
    def done(s): s.v,s.n,s.uv,s.a,s.g=[np.concatenate(x) for x in (s.v,s.n,s.uv,s.a,s.g)]
BODY={k:Body() for k in ("trunk","horns","roots","slabs","ring","stalks")}
def grid(b,G,N,U):   # a skin over rows of points, its faces turned the way the normals look
    T=[];M=[];W=[]
    for i in range(len(G)-1):
        for j in range(len(G[0])-1):
            q=[(i,j),(i,j+1),(i+1,j+1),(i+1,j)]
            for f in ((0,1,2),(0,2,3)):
                tr=[G[q[e]] for e in f]; nn=[N[q[e]] for e in f]; uu=[U[q[e]] for e in f]; cr=np.cross(tr[1]-tr[0],tr[2]-tr[0])
                if np.linalg.norm(cr)<2e-6: continue
                if cr@(nn[0]+nn[1]+nn[2])<0: tr,nn,uu=tr[::-1],nn[::-1],uu[::-1]
                T.append(tr); M.append(nn); W.append(uu)
    return b.add(T,M,W)
def sweep(b,s,seg=7):   # a strand as a plain skin; for thin ones
    n=len(s.c); an=np.linspace(0,TAU,seg+1); wob=1+s.amp*np.stack([n1(s.l/max(s.r.max(),.05)*.35+7*j,s.seed+3) for j in list(range(seg))+[0]],1)
    dr=np.cos(an)[None,:,None]*s.x[:,None]+np.sin(an)[None,:,None]*s.y[:,None]; p=s.c[:,None]+dr*(s.r[:,None]*wob)[:,:,None]; nr=dr-s.t[:,None]*np.gradient(s.r,s.l)[:,None,None]; nr/=np.linalg.norm(nr,axis=2)[:,:,None]
    grid(b,p,nr,np.stack([np.broadcast_to(an/TAU*s.tiles,(n,seg+1)),np.broadcast_to(s.l[:,None]/3.2,(n,seg+1))],2))
def thorn(b,p,d,L,r,lean,seg=6):
    d=unit(d); lean=unit(lean); c=[p-d*.12*L]+[p+d*L*t+lean*L*.42*t*t for t in (.0,.3,.62,1)]; sweep(b,Strand(c,[r*1.25,r,r*.66,r*.36,.004],3,.1,rr.randint(0,99)),seg)
def hard(b,bm,kind):   # chiselled: every face its own
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces); bmesh.ops.triangulate(bm,faces=bm.faces)
    if bm.calc_volume(signed=True)<0: bmesh.ops.reverse_faces(bm,faces=bm.faces)   # (recalc alone left some inside out)
    bm.normal_update(); rid=rr.random()
    T=[[tuple(v.co) for v in f.verts] for f in bm.faces]; N=[[tuple(f.normal)]*3 for f in bm.faces]; b.add(T,N,np.broadcast_to([rid,kind],(len(T),3,2)),1.); bm.free()
def block(b,c,X,Y,Z,size,bev=.045,chip=.03,kind=0.):   # a worked stone: X along, Y out, Z up
    bm=bmesh.new(); bmesh.ops.create_cube(bm,size=1)
    for v in bm.verts: v.co=V(tuple(v.co[k]*size[k]+rr.uniform(-chip,chip) for k in range(3)))
    bmesh.ops.bevel(bm,geom=bm.edges[:],offset=bev,segments=1,affect="EDGES")
    for v in bm.verts: v.co=V(tuple(np.array(c)+X*v.co.x+Y*v.co.y+Z*v.co.z))
    hard(b,bm,kind)
def slab(b,c,rad,th,nrm,spin,kind=1.,sides=None,bev=.05):   # a broken plate of the floor, its rim ragged
    n=sides or rr.choice((5,6,7)); z=unit(np.array(nrm,float)); x=unit(np.cross(z,A_(math.cos(spin),math.sin(spin),.1))); y=np.cross(z,x); bm=bmesh.new(); up=[]; lo=[]
    for i in range(n):
        t=(i+rr.uniform(-.28,.28))*TAU/n; r=rad*rr.uniform(.72,1.12); o=x*math.cos(t)*r+y*math.sin(t)*r*.78; up.append(bm.verts.new(tuple(c+o+z*th*rr.uniform(.36,.56)))); lo.append(bm.verts.new(tuple(c+o*rr.uniform(.8,1.02)-z*th*.5)))
    bm.faces.new(up); bm.faces.new(lo[::-1]); [bm.faces.new((lo[i],lo[(i+1)%n],up[(i+1)%n],up[i])) for i in range(n)]
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces); bmesh.ops.bevel(bm,geom=[e for e in bm.edges if e.calc_face_angle(0)>.5],offset=bev,segments=1,affect="EDGES"); hard(b,bm,kind)
def skin(f,lo,hi,vox,tris,cut=.3,whole=False):   # the surface where f is 0, thinned out to so many triangles
    n=[int((b-a)/vox)+1 for a,b in zip(lo,hi)]; ax=[a+np.arange(k)*vox for a,k in zip(lo,n)]; P=np.stack(np.meshgrid(*ax,indexing="ij"),-1).reshape(-1,3)
    F=np.concatenate([f(P[i:i+300000]) for i in range(0,len(P),300000)]).reshape(n).astype(np.float32); F=np.clip(F,-.6,.6)
    g=vdb.FloatGrid(background=.6); g.copyFromArray(F); v,t,q=g.convertToPolygons(isovalue=0.0,adaptivity=0.0); v=v*vox+np.array(lo)
    me=bpy.data.meshes.new("s"); me.from_pydata(v.tolist(),[],[list(x)[::-1] for x in q]+[list(x)[::-1] for x in t]); bm=bmesh.new(); bm.from_mesh(me)
    if whole:   # the biggest piece only: nothing floats
        seen=set(); best=[]
        for v0 in bm.verts:
            if v0 in seen: continue
            st=[v0]; seen.add(v0); isl=[]
            while st:
                x=st.pop(); isl.append(x)
                for e in x.link_edges:
                    y=e.other_vert(x)
                    if y not in seen: seen.add(y); st.append(y)
            if len(isl)>len(best): best=isl
        bmesh.ops.delete(bm,geom=list(set(bm.verts)-set(best)),context="VERTS")
    bmesh.ops.delete(bm,geom=[x for x in bm.verts if x.co.z<-cut],context="VERTS")
    bmesh.ops.smooth_vert(bm,verts=bm.verts,factor=.25,use_axis_x=True,use_axis_y=True,use_axis_z=True); bm.normal_update()
    c=np.array([tuple(x.co) for x in bm.verts][::97]); nn=np.array([tuple(x.normal) for x in bm.verts][::97])
    if (f(c+nn*.06)-f(c-nn*.06)).mean()<0: bmesh.ops.reverse_faces(bm,faces=bm.faces)
    bm.to_mesh(me); bm.free(); ob=bpy.data.objects.new("s",me); bpy.context.scene.collection.objects.link(ob); had=sum(len(p.vertices)-2 for p in me.polygons)
    m=ob.modifiers.new("d","DECIMATE"); m.ratio=min(1,tris/had); m.use_collapse_triangulate=True; me2=bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get())); bpy.data.objects.remove(ob); say("skin",had,"->",len(me2.polygons))
    vs=np.array([tuple(x.co) for x in me2.vertices]); no=np.array([tuple(x.vector) for x in me2.vertex_normals]); return vs,no,np.array([tuple(p.vertices) for p in me2.polygons])
def skin_uv(strands,vs,fs):   # every face belongs to the strand it lies on
    c=vs[fs].mean(1); best=np.full(len(c),8.0); sid=np.full(len(c),-1); p=vs[fs]; uv=np.zeros((len(fs),3,2))
    for i,s in enumerate(strands): d=s.near(c,.9)[0]; k=d<best; best[k]=d[k]; sid[k]=i
    for i,s in enumerate(strands):
        k=np.nonzero(sid==i)[0]
        if not len(k): continue
        d,L,A,R=s.near(p[k].reshape(-1,3),2.5); L=L.reshape(-1,3); A=A.reshape(-1,3); A=A[:,:1]+(A-A[:,:1]+math.pi)%TAU-math.pi; uv[k,:,0]=A/TAU*s.tiles; uv[k,:,1]=L/3.2
    k=sid<0; uv[k]=p[k][:,:,:2]*.4; return uv
# ================= the trunk and the horns, one growth =================
env=lambda z:np.interp(z,[-.5,0,.6,2,4,6.5,9,11,12.5,14],[3.15,3.05,2.82,2.58,2.36,2.06,1.74,1.52,1.55,2.3])   # how far out it reaches
def axis(z): k=sst(1,4,z)*(1-sst(10,13,z)); a=np.clip(z,0,13)/13*TAU; return np.stack([.30*np.sin(a)*k,.24*np.sin(a*1.4+1)*k],-1)   # it sways a little
# where the old tower shows, the roots bend aside: turn, height, half width (rad), half height
GAPS=[(0.0,1.3,.50,1.6),(.10,7.0,.50,1.05),(1.75,3.9,.55,1.5),(-1.45,5.2,.52,1.6),(3.0,6.6,.55,1.6),(-2.5,2.7,.42,1.1),(1.55,9.0,.45,.9)]
def aside(t,z,k=1.0):
    for g,gz,hw,hh in GAPS: d=(t-g+math.pi)%TAU-math.pi; w=math.exp(-abs((z-gz)/hh)**3)*hw*k; t=g+d*(1-w/math.pi)+w*d/math.sqrt(d*d+.03)
    return t
HT=1.68; S=[]; HC={}   # the horns stand a little behind the middle; S all strands, HC the middle of each horn
HORN={1:[(1.12,12.3),(1.9,13.15),(2.85,14.2),(3.35,15.7),(3.42,17.2),(3.05,18.8),(2.25,20.2),(1.15,21.15)],-1:[(1.12,12.3),(1.9,13.1),(2.9,14.1),(3.45,15.5),(3.55,16.9),(3.3,18.3),(2.65,19.6),(1.7,20.45)]}
def up_trunk(e,tg,tw,w,off,seed):
    o=[]; r=[]
    for q in np.arange(-.45,12.31,.3):
        t=aside(e+(tg-e)*float(sst(7.5,12.5,q))-tw*(1-q/12.5),q); rs=.285*env(q)*w*(1+.16*float(n1(q*.7,seed)[0])); p=pol(t,env(q)-rs*1.08+off*float(n1(q*.55,seed+3)[0]),q); p[:2]+=axis(q); o.append(p); r.append(rs)
    return o,r
W=[1.0,1.22,.82,1.12,.9,1.25,.86,1.1,.95]; TG=[HT-.42,HT,HT+.40,math.pi-.45,math.pi+.05,math.pi+.5,TAU-HT-.40,TAU-HT,TAU-HT+.42]
for i in range(9):
    p,r=up_trunk(.35+i*TAU/9,TG[i],2.3,W[i],.17,i*5+1); j=i%3
    if i<3 or i>5:
        sg=1 if i<3 else -1; c=curve([A_(*(out(HT*sg)*q[0])[:2],q[1]) for q in HORN[sg]],30); u=np.linspace(0,1,30); c[:,1]-=.6*u**2   # the tips lean forward
        T=np.gradient(c,axis=0); T/=np.linalg.norm(T,axis=1)[:,None]; sd=out(HT*sg+math.pi/2); ou=np.cross(T,sd); ou/=np.linalg.norm(ou,axis=1)[:,None]
        if j==1: q=c; rq=np.interp(u,[0,.25,.5,.8,1],[.56,.64,.50,.27,.03]); HC[sg]=(c,sd)
        else:
            ph=(0 if j==0 else math.pi)+u*5.2; of=np.interp(u,[0,.3,.7,1],[.52,.54,.36,.12])[:,None]; q=c+(sd*np.cos(ph)[:,None]+ou*np.sin(ph)[:,None])*of; rq=np.interp(u,[0,.3,.6,1],[.42,.34,.23,.06])
            if j==2:   # this one leaves the horn and becomes a prong of its own
                q=q[:20]; rq=rq[:20]; d=unit(unit(q[-1]-q[-3])+out(HT*sg+.25*sg)*1.1+A_(0,0,.4)); q=np.concatenate([q,[q[-1]+d*t+A_(0,0,.25*t*t) for t in (.35,.7,1.05,1.4)]]); rq=np.concatenate([rq,[.22,.17,.10,.02]])
    else:   # short ones behind: they end below the eye's middle, so it shows from the back too
        t=TG[i]; top=(16.5,15.7,16.2)[i-3]; q=curve([pol(t,1.3,12.5),pol(t,2.15,13.3),pol(t,2.85,14.3),pol(t,3.15,15.1),pol(t,3.05,top)],14); rq=np.interp(np.linspace(0,1,14),[0,.35,.75,1],[.46,.38,.20,.02])
    P_=soften(list(p)+list(q)[1:]); r=np.concatenate([r,rq[1:]]); r[1:-1]=(r[:-2]+2*r[1:-1]+r[2:])/4; S.append(Strand(P_,r,5+i%3,.21,i*3+1))
for i,(a,tw,z1,w) in enumerate(((.9,-2.9,11.6,.36),(2.7,-2.4,12.0,.42),(4.3,-3.2,10.6,.34),(5.5,-2.0,11.9,.38))):   # binders, wound the other way over the rest
    c=[]; r=[]
    for q in np.arange(-.4,z1,.28): rs=w*(1.05-.045*q)*(1+.2*float(n1(q*.8,i+50)[0])); p=pol(aside(a-tw*q/12.0,q,.55),env(q)-rs*.45-.03+.14*math.sin(q*1.7+i*2)-.5*float(sst(z1-1.2,z1,q)),q); p[:2]+=axis(q); c.append(p); r.append(rs*(1-.6*float(sst(z1-1.5,z1,q))))
    S.append(Strand(soften(c),r,4,.14,60+i))
for i,t in enumerate((.28,-.34,.95,-.98)): S.append(Strand(curve([pol(t,1.0,11.4),pol(t*1.1,1.5,12.5),pol(t*1.15,2.15,13.3),pol(t*1.2,2.66,14.05),pol(t*1.2,2.86,14.55+.2*abs(t))],12),np.linspace(.42,.07,12),4,.15,80+i))   # hold the cup in front
KNOTS=[(2.3,2.0,.50),(-.75,3.9,.42),(.75,5.4,.36),(-2.0,8.2,.36),(2.5,9.6,.32),(-.6,10.4,.28)]   # turn, height, size: a healed wound, hollow in the middle
def cup(P):   # the flesh the eye sits in
    q=P-EYE; rho=np.linalg.norm(q,axis=1); t=np.arctan2(q[:,0],-q[:,1]); el=np.arcsin(np.clip(q[:,2]/np.maximum(rho,1e-6),-1,1))
    lip=-.93-.05*np.cos(t)+.06*np.sin(t*5+1)+.05*np.sin(t*9); dn=lip-el; th=.24+.30*sst(0,.5,dn)+.12*np.abs(np.cos(t*8+1.5*np.sin(el*3)))*sst(0,.2,dn); d=np.maximum(np.abs(rho-CLEAR-th/2)-th/2,(el-lip)*rho*.8)
    return smin(d,np.hypot(rho-CLEAR-.16,(el-lip)*rho)-.16-.05*np.cos(t*14),.12)
WT=GAPS[1][0]; WIN=pol(WT,float(env(GAPS[1][1]))*.845+.06,GAPS[1][1]); WIN[:2]+=axis(GAPS[1][1])
def tower(P):
    d=np.full(len(P),9.0); x,y,z=P.T; ax=axis(z); tc=np.arctan2(x-ax[:,0],-(y-ax[:,1]))+.11*z; ins=np.hypot(x-ax[:,0],y-ax[:,1])-env(z)*(.60+.13*np.abs(np.cos(tc*5.5+1.3*vn(P*A_(.3,.3,1),.5,2)))**.7)+.08*vn(P,1.3,2); d=np.minimum(d,np.maximum(ins,z-13.8))
    for s in S: d=smin(d,s.sdf(P),.08)
    m=(z>12.5)&(z<16); d[m]=smin(d[m],cup(P[m]),.28)
    for t,h,s in KNOTS:
        c=pol(t,env(h)-.18,h); c[:2]+=axis(h); k=np.linalg.norm(P-c,axis=1)<s*3.2
        if not k.any(): continue
        q=P[k]-c; v=q@out(t); w=np.hypot(q@out(t+math.pi/2),q[:,2]*.72); d[k]=smin(d[k],np.hypot(w-s*.95,v-.02)-s*.34,.22); d[k]=np.maximum(d[k],-(np.sqrt((w/(s*.66))**2+(v/(s*2.0))**2)-1)*s*.5)
    arch=np.where(z<2.05,np.abs(x),np.hypot(x,z-2.05))-.78; d=np.maximum(d,-np.maximum(arch,y+1.05)); d=np.maximum(d,-np.maximum(np.maximum(arch-.42,y+2.30),z-3.5))    # the doorway, and room for its frame
    q=P-WIN; w=q@out(WT+math.pi/2); v=q@out(WT); h=np.where(q[:,2]<.45,np.abs(w),np.hypot(w,q[:,2]-.45)); d=np.maximum(d,-np.maximum(np.maximum(h-.38,-.80-q[:,2]),-.85-v)); d=np.maximum(d,-np.maximum(np.maximum(h-.78,-1.10-q[:,2]),-.05-v))   # the window
    d=d+.035*vn(P,2.6,5)+.05*vn(P,.9,6); k=(z>.45)&(z<12.1); d[k]=np.maximum(d[k],np.hypot(x,y)[k]-2.96)
    return np.maximum(d,CLEAR-np.linalg.norm(P-EYE,axis=1))
vs,no,fs=skin(tower,(-4.9,-4.9,-.4),(4.9,4.9,21.7),.16 if FAST else .095,19500,.3,True); uv=skin_uv(S,vs,fs); BT=BVHTree.FromPolygons(vs.tolist(),fs.tolist())
p=vs[fs]-EYE; k=(np.abs(np.linalg.norm(p,axis=2).mean(1)-CLEAR)<.12)|((np.linalg.norm(p,axis=2).mean(1)<CLEAR+.7)&(np.min([s.near(p.mean(1)+EYE)[0] for s in S],axis=0)>.06)); t=np.arctan2(p[k][:,:,0],-p[k][:,:,1]); t=t[:,:1]+(t-t[:,:1]+math.pi)%TAU-math.pi; uv[k]=np.stack([t/TAU*9,np.arcsin(np.clip(p[k][:,:,2]/np.linalg.norm(p[k],axis=2),-1,1))*.8],2)   # the cup: folds that run up to its lip
hi=vs[fs][:,:,2].mean(1)>12.6
for k,m in (("trunk",~hi),("horns",hi)): BODY[k].add(vs[fs[m]],no[fs[m]],uv[m])
# ---- thorns, sinews
def hit(p,d,far=6): q=BT.ray_cast(V(tuple(p)),V(tuple(unit(d))),far); return np.array(q[0]) if q[0] else None
for sg in (1,-1):
    c,sd=HC[sg]; o=out(HT*sg)
    for j,i in enumerate((6,9,12,15,18,21,24)):
        w=o+sd*rr.uniform(-.75,.75); t=unit(c[i+1]-c[i-1]); w=unit(w-t*(w@t)); q=hit(c[i]+w*3,-w)
        if q is not None: thorn(BODY["horns"],q,w*.9+t*.55,[.8,1.15,.95,1.25,.85,.75,.5][j]*(1 if sg>0 else .9),.17-.012*j,t)
    for j,i in enumerate((11,17,22)):   # a few small ones in front
        w=A_(0,-1,0)+o*.5; t=unit(c[i+1]-c[i-1]); w=unit(w-t*(w@t)); q=hit(c[i]+w*3,-w)
        if q is not None: thorn(BODY["horns"],q,w+t*.7,.5-.06*j,.10,t)
for i in range(34):   # broken spurs up the trunk
    z=rr.uniform(3.6,12.0); t=rr.uniform(0,TAU); q=hit(pol(t,4.2,z),-out(t)); L=rr.uniform(.35,.95); t2=t+rr.uniform(-.5,.5)
    if q is None or abs((t+math.pi)%TAU-math.pi)<.5 and z<9: continue
    L=min(L,(2.9-math.hypot(*q[:2]))*.95)
    if L>.25: thorn(BODY["trunk"],q,out(t2)*.8+A_(0,0,.6),L,.07+.09*L,A_(0,0,1))
for z,mid,r in ((16.7,-.12,.085),(18.1,.25,.06)):   # two sinews behind the eye, from horn to horn
    a,b=[HC[sg][0][np.argmin(abs(HC[sg][0][:,2]-z))]-EYE for sg in (1,-1)]; u=np.linspace(0,1,22); k=np.sin(u*math.pi); a0=math.atan2(a[0],-a[1]); a1=math.atan2(b[0],-b[1])%TAU; ra=np.hypot(a[0],a[1])*(1-u)+np.hypot(b[0],b[1])*u; ra=ra+(2.72-ra)*k**.5
    sweep(BODY["horns"],Strand([EYE+out(a0+(a1-a0)*x)*g+A_(0,0,a[2]*(1-x)+b[2]*x+mid*s_+.07*math.sin(x*17+z)) for x,g,s_ in zip(u,ra,k)],r*(1+1.1*np.abs(2*u-1)**4),3,.25,int(z*10)),6)
# ---- what is left of the old tower
H=.44
def wall(t,z,push,turn,tip): r=float(env(z))*.845+push; c=pol(t,r,z); c[:2]+=axis(z); Y=out(t+turn); Z=unit(A_(0,0,1)+out(t+math.pi/2)*tip); X=unit(np.cross(Y,Z)); block(BODY["trunk"],c,X,Y,np.cross(X,Y),(.72,.52,H-.035),.04,.025)
for n_,(g,gz,hw,hh) in enumerate(GAPS[1:]):
    for k in range(int((gz-hh*1.15)/H),int((gz+hh*1.15)/H)+1):
        z=(k+.5)*H; u=(z-gz)/(hh*1.2); re=float(env(z))*.845; half=(hw+.16)*math.sqrt(max(0,1-u*u))*re; n=max(1,round(2*half/.74))+k%2
        for i in range(n):
            s=(i-(n-1)/2)*.76; e=max(abs(s)/max(half,.1),abs(u))>.8
            if n_==0 and abs(s)<.66 and abs(z-gz-.05)<.95: continue        # the window
            if rr.random()<.10+.25*e: continue
            wall(g+s/re,z,rr.uniform(-.05,.05)+.06*e*rr.random(),rr.uniform(-.06,.06),rr.uniform(-.05,.05)+.10*e*rr.uniform(-1,1))
def frame(c,Y,parts):   # stones set round an opening: across, up, width, height, turned
    X=np.cross(A_(0,0,1),Y)
    for x,z,w,h,a in parts: q=X*math.cos(a)+A_(0,0,1)*math.sin(a); block(BODY["trunk"],c+X*x+A_(0,0,z),q,Y,np.cross(q,Y),(w,.62,h),.05,.03)
ji=lambda v:rr.uniform(-v,v)
frame(WIN,out(WT),[(-.50,-.62,.26,.44,.03),(-.49,-.15,.27,.44,-.02),(-.50,.32,.25,.42,.04),(.50,-.60,.26,.46,0),(.52,-.10,.26,.46,-.05),(.03,-.95,1.45,.24,.03)]+[(.52*math.cos(a),.50+.50*math.sin(a),.34,.28,a+math.pi/2+ji(.1)) for a in (2.75,2.15,1.5,.95)])
frame(A_(0,-2.47,0),A_(0,-1,0),[(sg*(.97+ji(.03)),.24+k*.43,.40,.41,ji(.03)) for sg in (1,-1) for k in range(5) if not (sg==1 and k==4)]+[(.98*math.cos(a),2.16+.98*math.sin(a),.44,.42,a+math.pi/2+ji(.08)) for a in (2.95,2.5,2.05,1.6,1.12)])
def rootlet(b,pts,r,n,seg,sd): u=np.linspace(0,1,n); s=Strand(curve(pts,n),np.interp(u,[0,.15,.7,1],[r*1.15,r,r*.72,r*.35])*(1+.18*n1(u*6,sd)),3,.22,sd); sweep(b,s,seg); return s
# (the last ones hang in the window)
for q,r_,sd_ in (((-.75,.75),(-.30,.25),(.05,-.35),(.42,-1.05)),.075,11),(((.70,.55),(.25,.15),(-.25,-.55),(-.62,-.85)),.055,12): rootlet(BODY["trunk"],[WIN+out(WT+math.pi/2)*x+A_(0,0,z)+out(WT)*(.34-.75*abs(x)**3) for x,z in q],r_,12,5,sd_)
CHOKE=[rootlet(BODY["trunk"],[A_(*p) for p in q],r,16,sg,sd) for q,r,sg,sd in (   # across the doorway
 (((-1.5,-1.95,3.9),(-1.2,-2.5,3.3),(-.75,-2.72,2.6),(.05,-2.66,1.7),(.55,-2.72,.9),(1.0,-2.72,-.2)),.17,7,1),(((1.5,-1.8,3.5),(1.15,-2.5,2.9),(.62,-2.62,2.35),(.28,-2.45,1.3),(-.35,-2.5,.5),(-.6,-2.75,-.25)),.13,6,2),
 (((.35,-1.8,3.9),(.28,-2.4,3.45),(.18,-2.55,2.9),(-.18,-2.3,2.0),(-.42,-2.2,1.0),(-.3,-2.2,-.2)),.10,5,3),(((-1.5,-2.0,1.6),(-1.1,-2.55,1.45),(-.7,-2.62,1.25),(.1,-2.4,1.05),(.8,-2.55,1.45),(1.5,-1.9,2.1)),.09,5,4))]
# ================= the roots over the floor =================
RS=[]; RW=[]
for i,(t,R,r,bend) in enumerate([(.62,12.5,.50,.25),(1.25,9.3,.42,-.3),(1.85,14.6,.54,.35),(2.55,10.4,.46,-.25),(3.2,13.2,.50,.3),(3.95,9.6,.42,.3),(4.5,14.2,.54,-.35),(5.1,10.6,.44,.25),(5.68,12.0,.48,-.2)]):   # turn, how far, thick, bent
    n=int(R/.38); u=np.linspace(0,1,n); c=[]; q=[]
    for x in u:
        ra=2.35+(R-2.35)*x; w=.16*math.sin(ra*.95+i*1.7)*float(sst(3,6,ra))+.08*math.sin(ra*2.1+i); a=t+bend*x*x+w*(.5 if i in (0,8) else 1); th=r*(1.12-.80*x)*(1+.15*float(n1(ra*.8,i+30)[0])); wave=math.sin(ra*(.95+.06*i)+i*2.3)
        low=.26-th*1.12+(-.20+.20*wave)*float(sst(3.3,4.6,ra)); far=.40-th+.42*wave if ra<R-2 else .2-th; z=low+(far-low)*float(sst(7.6,9.4,ra)); z+=(1.05-z)*float(1-sst(2.35,3.35,ra)); c.append(pol(a,ra,z-float(sst(.86,1.0,x)))); q.append(th)
    s=Strand(soften(c,2),q,5,.15,i+200); RS.append(s); RW.append(s)
    for f,sg,L in ((.40+.05*(i%3),1 if i%2 else -1,2.9+.5*(i%3)),(.66,-1 if i%2 else 1,2.3)):   # forks, never into the way in
        if i==0: sg=1
        if i==8: sg=-1
        j=int(f*n); a0=math.atan2(c[j][0],-c[j][1]); dr=unit(out(a0)*.8+out(a0+sg*math.pi/2)*.75); m=int(L/.32); k=np.linspace(0,1,m); p=np.array([c[j]+dr*L*x+out(a0)*.5*x*x+A_(0,0,.10*math.sin(x*7+i)-.55*x**2.2) for x in k]); th=q[j]*.66*(1-.72*k)
        ra=np.hypot(p[:,0],p[:,1]); p[:,2]=np.where(ra<8.4,np.minimum(p[:,2],.24-th*1.1),p[:,2]); RS.append(Strand(soften(p,1),th,4,.14,i*2+300))
def rootfield(P):
    d=np.full(len(P),9.0)
    for s in RS: d=smin(d,s.sdf(P),.12)
    d=d+.03*vn(P,2.3,5); ra=np.hypot(P[:,0],P[:,1]); return np.where((ra>3.25)&(ra<8.0),np.maximum(d,P[:,2]-.335),d)
v2,n2,f2=skin(rootfield,(-15.4,-15.4,-.42),(15.4,15.4,1.75),.17 if FAST else .10,8200,.17); BODY["roots"].add(v2[f2],n2[f2],skin_uv(RS,v2,f2)); BR=BVHTree.FromPolygons(v2.tolist(),f2.tolist())
# ================= the heaved floor =================
def soil(P):
    ra=np.hypot(P[:,0],P[:,1]); t=np.arctan2(P[:,0],-P[:,1]); Q=P*A_(1,1,0); h=(.46+.30*vn(Q,.8,3)+.16*vn(Q,2.4,4))*(1-.72*np.exp(-(t/.42)**2))*np.interp(ra,[2.3,3.0,3.7,4.7,5.2],[1.15,1.0,.55,.02,-.35])
    return np.maximum((P[:,2]-h+.05*np.abs(vn(P,3.3,8)))*.8,np.maximum(2.2-ra,ra-5.15))
v3,n3_,f3=skin(soil,(-5.3,-5.3,-.25),(5.3,5.3,1.2),.16 if FAST else .11,3000,.06); BODY["slabs"].add(v3[f3],n3_[f3],v3[f3][:,:,:2]*.5,.35)
tilt=lambda t,ti:A_(0,0,1)*math.cos(ti)+out(t)*math.sin(ti); t=.50
while t<TAU-.48:
    R=rr.uniform(3.35,3.75); sz=rr.uniform(.62,.95); ti=rr.uniform(.45,.95); slab(BODY["slabs"],pol(t,R,min(.9-sz*.85*math.sin(ti)-.14,.38)+rr.uniform(-.08,0)),sz,rr.uniform(.22,.32),tilt(t+ji(.25),ti),rr.uniform(0,6)); t+=sz*1.45/R+rr.uniform(.02,.16)
t=.42
while t<TAU-.40: R=rr.uniform(4.25,4.55); sz=rr.uniform(.32,.62); ti=rr.uniform(.12,.42); slab(BODY["slabs"],pol(t,R,.02+sz*.30*math.sin(ti)),sz,.2,tilt(t+ji(.5),ti),rr.uniform(0,6),bev=.04); t+=sz*1.5/R+rr.uniform(.05,.30)   # an outer row, hardly lifted
for i in range(26): t=rr.uniform(.35,TAU-.35); s=rr.uniform(.09,.22); R=rr.uniform(3.0,5.0); slab(BODY["slabs"],pol(t,R,max(.02,.55-.27*(R-2.6))),s,s*.8,A_(ji(1),ji(1),1),rr.uniform(0,6),rr.choice((0.,1.)),5,.025)
for t,R,w,z,a in ((-.17,3.05,.95,.10,.05),(.20,3.1,.8,.08,-.12),(.02,3.55,1.25,.03,.16)): Y=out(t); X=unit(np.cross(Y,A_(a*.5,0,1))); block(BODY["slabs"],pol(t,R,z),X,Y,np.cross(X,Y),(w,.52,.24),.05,.04)   # its steps
for t,R,a in ((.75,4.0,.5),(-.9,3.9,1.1),(2.2,4.4,.3),(-2.4,4.2,2.0),(.55,4.75,.9)): X=unit(A_(math.cos(a),math.sin(a),ji(.3))); Y=unit(np.cross(A_(0,0,1),X)); block(BODY["slabs"],pol(t,R,.16 if R>4.3 else .34),X,Y,np.cross(X,Y),(.66,.42,.38),.045,.035)   # bricks that fell
# ================= the torn ring =================
t=.05; RL=[]
while t<TAU-.05:
    if rr.random()<.20: t+=rr.uniform(.12,.30); continue
    R=6.6+.20*math.sin(t*3+1)+ji(.10); sz=rr.uniform(.16,.40); ti=rr.uniform(.15,.60); slab(BODY["ring"],pol(t,R,.20-sz*.80*math.sin(ti)-.07),sz,.15,tilt(t+ji(.8)+(math.pi if rr.random()<.3 else 0),ti),rr.uniform(0,6),1.,rr.choice((4,5,6)),.03)
    if rr.random()<.5: s=rr.uniform(.06,.12); slab(BODY["ring"],pol(t+ji(.05),R+rr.choice((-.28,.28)),.03),s,s,A_(ji(.6),ji(.6),1),0,1.,4,.015)
    t+=sz*1.7/R+rr.uniform(0,.09)
t=.2
while t<TAU-.2:   # loops of thin root, in and out of the ground
    L=rr.uniform(.35,.75); n=max(9,int(L*6.6/.28)); u=np.linspace(0,1,n); hp=rr.choice((1,2,2)); r=rr.uniform(.045,.075); s=Strand([pol(t+L*x,6.58+.20*math.sin(x*7+t*5)+.1*math.sin(t*3),-.10+(.26-r)*abs(math.sin(x*math.pi*hp))**.7) for x in u],r*(1-.35*u),3,.2,int(t*40)); sweep(BODY["ring"],s,5); RL.append(s); t+=L*rr.uniform(.75,1.35)
# ================= the stalks =================
TIPS=[]; SEAT=.17; ST=((.72,5.2,1.25,.5),(1.58,5.55,.95,-.4),(2.9,5.0,1.6,.45),(4.25,5.45,1.1,-.5),(5.52,4.95,1.45,-.35))
for i,(t,R,hg,lean) in enumerate(ST):
    o=out(t); sd=out(t+math.pi/2)*(1 if lean>0 else -1); b0=pol(t,R,0); tip=b0+A_(0,0,hg)+o*.10; look=unit(o+A_(0,0,.22)+sd*.15); u=np.linspace(0,1,20)
    c=curve([b0+A_(0,0,-.2),b0+sd*.20+A_(0,0,hg*.28),b0-o*.16+sd*.12+A_(0,0,hg*.66),b0-o*.38-sd*.06+A_(0,0,hg*.96),b0-o*.30-sd*.04+A_(0,0,hg*1.12),tip-look*.17],20); s=Strand(c,np.interp(u,[0,.15,.6,.9,1],[.17,.115,.075,.07,.12]),3,.2,i+400); sweep(BODY["stalks"],s,8); TIPS.append((tip,look,s))
    x=unit(np.cross(look,A_(0,0,1))); y=np.cross(x,look); an=np.linspace(0,TAU,13); pr=[(-.21,.03,0),(-.19,.12,0),(-.10,.195,0),(.03,.232,0),(.085,.222,0),(.085,.195,1),(.02,.19,1),(-.09,.155,1),(-.165,.06,1),(-.175,0.0,1)]   # along, round, inside
    ring_=lambda a:x*math.cos(a)+y*math.sin(a); G=np.array([[tip+look*(z+(.030*math.cos(a*5+i) if 2<k<7 else 0))+ring_(a)*r for a in an] for k,(z,r,_) in enumerate(pr)]); N=np.array([[unit((-(G[k,j]-tip) if inn else ring_(a)*.8+look*(-.8 if k<2 else -.2 if k<3 else .5*(k==4)))+1e-6) for j,a in enumerate(an)] for k,(z,r,inn) in enumerate(pr)])
    grid(BODY["stalks"],G,N,np.array([[(j/12,k*.05) for j in range(13)] for k in range(len(pr))]))
    for k in range(4): a=rr.uniform(0,TAU); j=4+k*3; w=s.x[j]*math.cos(a)+s.y[j]*math.sin(a); thorn(BODY["stalks"],s.c[j]+w*s.r[j]*.8,w+A_(0,0,.6),.15,.03,A_(0,0,1),4)
    for k in range(3): a=t+k*2.1+i; rootlet(BODY["stalks"],[b0+A_(0,0,.20),b0+out(a)*.16+A_(0,0,.09),b0+out(a)*.36+A_(0,0,.04),b0+out(a+.3)*.62+A_(0,0,-.08)],.06,7,5,k+i*3)
# ================= the veins =================
VP=[]   # points on them, for the light they throw on the bark
def strip(b,p,n,w):   # a raised thread lying on the skin
    p=np.array(p); n=np.array(n); w=np.array(w); s=np.cross(np.gradient(p,axis=0),n); s/=np.maximum(np.linalg.norm(s,axis=1),1e-9)[:,None]
    G=np.stack([p-s*w[:,None]-n*.03,p+n*(w*.45+.014)[:,None],p+s*w[:,None]-n*.03],1); N=np.stack([n-s*.8,n,n+s*.8],1); grid(b,G,N,np.zeros(G.shape[:2]+(2,))); b.g[-1][:]=1; VP.extend(p)
def sample(s,l): i=np.interp(l,s.l,np.arange(len(s.l))); return [np.stack([np.interp(i,np.arange(len(M)),M[:,k]) for k in range(3)],1) for M in (s.c,s.x,s.y)]+[np.interp(l,s.l,s.r)]
def vein(tree,s,l0,l1,w0,w1,pref,names,sd,kids=True,drift=0.,a0=None):
    l=np.arange(l0,l1,.21); u=np.linspace(0,1,len(l)); c,X,Y,r=sample(s,l); o=pref(c); a=np.unwrap(np.arctan2((o*Y).sum(1),(o*X).sum(1))) if a0 is None else np.interp(l,*a0)
    a=a+(.75*n1(l*.55,sd)+.28*n1(l*1.9,sd+1))*(1 if a0 is None else np.minimum(1,u*3))+drift*u**.7; p=[]
    for q in c+(X*np.cos(a)[:,None]+Y*np.sin(a)[:,None])*(r*1.12+.12)[:,None]:
        h=tree.find_nearest(V(tuple(q)),1.2)
        if h[0] is None: break
        p.append(tuple(h[0]))
    if len(p)<5: return
    k=[tree.find_nearest(V(tuple(q)),1.2) for q in soften(p,2)]; p=np.array([tuple(x[0]) for x in k]); n=soften([tuple(x[1]) for x in k],1); m=len(p); w=(w0+(w1-w0)*u[:m])*(.9+.45*n1(l[:m]*1.1,sd+2)); w[-1]=.004
    if len(names)==2:
        cut=int(np.argmax(p[:,2]>12.6)) if p[-1,2]>12.6 else m
        for nm,sl in ((names[0],slice(0,min(cut+1,m))),(names[1],slice(cut,m))):
            if len(p[sl])>2: strip(BODY[nm],p[sl],n[sl],w[sl])
    else: strip(BODY[names[0]],p,n,w)
    if kids:   # side threads, turn about
        t=l0+rr.uniform(.4,1.2); sg=1
        while t<l1-1.0: vein(tree,s,t,t+min(rr.uniform(1.0,2.6),l1-t),np.interp(t,[l0,l1],[w0,w1])*.55,.006,pref,names,rr.randint(0,999),False,sg*rr.uniform(.8,1.7),(l[:m],a[:m])); sg=-sg; t+=rr.uniform(.9,2.0)
def away(c): o=c.copy(); o[:,:2]-=axis(c[:,2]); o[:,2]=0; k=c[:,2]>13.5; o[k]=(c-EYE)[k]*.25+A_(0,-1.2,0)*np.sign(.5-(c[k,1:2]>1.5)); return o
up=lambda c:np.tile(A_(0,0,1.),(len(c),1)); TH=("trunk","horns")
for i in range(9): vein(BT,S[i],.55,S[i].l[-1]*(.93 if i in (1,7) else .8),.040,.012,away,TH,i*11+1)
for i in (9,12): vein(BT,S[i],.8,S[i].l[-1]*.8,.022,.008,away,TH,i*11+1,False)
for i in range(13,17): vein(BT,S[i],.3,S[i].l[-1]*.9,.024,.010,away,TH,i*7,False)
for i,s in enumerate(RW): l=float(s.l[np.argmin(abs(np.hypot(s.c[:,0],s.c[:,1])-6.85))]); vein(BR,s,.1,l+.15,.034,.022,up,("roots",),i*7+500); vein(BR,s,l,s.l[-1]*.86,.022,.007,up,("roots",),i*7+600,False)
def thin(name,s,w,sd,pref,l0=.12,l1=.95):   # on the thin ones: straight on their skin
    l=np.arange(l0*s.l[-1],l1*s.l[-1],.12)
    if len(l)<4: return
    c,X,Y,r=sample(s,l); o=pref(c); a=np.unwrap(np.arctan2((o*Y).sum(1),(o*X).sum(1)))+.6*n1(l*1.5,sd); n=X*np.cos(a)[:,None]+Y*np.sin(a)[:,None]; strip(BODY[name],c+n*(r*1.03)[:,None],n,w*np.linspace(1,.5,len(l)))
thin("trunk",CHOKE[0],.022,1,lambda c:np.tile(A_(.2,-1,.2),(len(c),1)),.05)
for i,s in enumerate(RL): thin("ring",s,.016,i,up)
for i,x in enumerate(TIPS): thin("stalks",x[2],.014,i,lambda c:np.tile(out(ST[i][0])+A_(.3,0,.2),(len(c),1)),.1,.97)
t=.1
while t<TAU-.1: L=rr.uniform(.25,.6); m=int(L*6.6/.15); u=np.linspace(0,1,m); th=t+L*u; strip(BODY["ring"],[pol(a,6.6+.2*math.sin(a*3+1)+.16*float(n1(a*5.9,7)[0])+.07*float(n1(a*19.8,8)[0]),.035) for a in th],np.tile(A_(0,0,1),(m,1)),.022*np.sin(u*math.pi)**.5*(.7+.5*n1(th*9,3))+.003); t+=L+rr.uniform(.02,.16)
say("veins",len(VP))
# ================= shade, light, colour =================
for b in BODY.values(): b.done()
AV=np.concatenate([b.v[b.g[:,0]<.9] for b in BODY.values()]).reshape(-1,3); AL=BVHTree.FromPolygons(AV.tolist(),np.arange(len(AV)).reshape(-1,3).tolist()); KD=KDTree(len(VP)); [KD.insert(V(tuple(p)),i) for i,p in enumerate(VP)]; KD.balance()
ND=26; DIR=[V((math.cos(TAU*i/1.618034)*math.sqrt(1-z*z),math.sin(TAU*i/1.618034)*math.sqrt(1-z*z),z)) for i in range(ND) for z in (1-(2*i+1)/ND,)]
def way(p): ra=np.hypot(p[:,0],p[:,1]); z=p[:,2]; g=np.clip((6.6-ra)/3.6,0,1)*.25; u=np.clip(z/13.8,0,1)*.65+.25; return np.where(z>13.8,.9+.1*np.clip((z-13.8)/3.5,0,1),g+(np.maximum(u,g)-g)*sst(.2,1.1,z)*(ra<4.8))
tot=0
for nm,b in BODY.items():
    P=b.v.reshape(-1,3); N=b.n.reshape(-1,3); N=N/np.maximum(np.linalg.norm(N,axis=1),1e-9)[:,None]; vg=b.g.reshape(-1)>.9
    _,ix,inv=np.unique(np.round(np.concatenate([P,N*.5],1),3),axis=0,return_index=True,return_inverse=True); inv=inv.ravel(); ao=np.ones(len(ix)); li=np.zeros(len(ix))
    for k,i in enumerate(ix):
        if vg[i]: continue
        n=V(tuple(N[i])); p=V(tuple(P[i]))+n*.035; w=o=0
        for d in DIR:
            c=d.dot(n)
            if c<.12: continue
            w+=c
            if d.z<-.15 and p.z<-1.2*d.z: o+=c*.6; continue
            h=AL.ray_cast(p,d,1.7)
            if h[0]: o+=c*(1-.55*(h[3]/1.7))
        ao[k]=min(1,(1-o/max(w,1e-6))*1.12)**1.15; li[k]=.55*math.exp(-KD.find(V(tuple(P[i])))[2]/.17)
    q=P-WIN; v=q@out(WT); k=(np.abs(q@out(WT+math.pi/2))<.42)&(np.abs(q[:,2])<.95)&(v<-.28)&(v>-1.0)&(b.a.reshape(-1)<.5) if nm=="trunk" else np.zeros(len(P),bool); g=np.where(k,.70,0.); k=(np.abs(P[:,0])<.85)&(P[:,2]<3.0)&(P[:,1]>-1.75)&(P[:,1]<-.9)&(b.a.reshape(-1)<.5); g=np.maximum(g,np.where(k&(nm=="trunk"),.42,0.))   # a light is still on in the window, a glow deep in the doorway and embers in the hollows
    for t,h,s in KNOTS if nm=="trunk" else (): c=pol(t,env(h)-.18,h); c[:2]+=axis(h); q=P-c; r=np.linalg.norm(q,axis=1); g=np.maximum(g,.5*np.clip(1.3-r/(s*.75),0,1)*(q@out(t)<s*.1))
    li=np.maximum(li[inv],g); col=np.stack([ao[inv],np.where(vg,1,li),way(P),b.a.reshape(-1)],1); uv=b.uv.reshape(-1,2)
    _,ix,inv=np.unique(np.round(np.concatenate([P,N*.3,uv,col[:,1:]],1),3),axis=0,return_index=True,return_inverse=True); F=inv.ravel().reshape(-1,3); F=F[(F[:,0]!=F[:,1])&(F[:,1]!=F[:,2])&(F[:,0]!=F[:,2])]
    me=bpy.data.meshes.new(nm); me.from_pydata(P[ix].tolist(),[],F.tolist()); me.polygons.foreach_set("use_smooth",[True]*len(F)); ca=me.color_attributes.new("Color","FLOAT_COLOR","POINT"); ca.data.foreach_set("color",col[ix].ravel()); me.color_attributes.active_color=ca
    ul=me.uv_layers.new(name="UVMap"); ul.data.foreach_set("uv",uv[ix][F.ravel()].ravel()); me.normals_split_custom_set(N[ix][F.ravel()].tolist()); ob=bpy.data.objects.new(nm,me); bpy.context.scene.collection.objects.link(ob); tot+=len(F); say(nm,len(F),"triangles",len(ix),"points")
    if nm in TH:
        k=(P[:,2]>.5)&(P[:,2]<12); q=P-EYE; rho=np.linalg.norm(q,axis=1); say("  eye %.2f"%rho.min(),"reach %.2f"%max([0,*np.hypot(P[k,0],P[k,1])]),"top %.1f"%P[:,2].max(),"flesh up to %.1f"%max([0,*P[rho<2.5][:,2]]))
    if nm in ("ring","slabs"): say("  height %.2f"%P[:,2].max())
    if nm=="roots": ra=np.hypot(P[:,0],P[:,1]); k=(ra>3.3)&(ra<8); say("  low part %.2f"%P[k,2].max(),"way in free to %.0f"%np.degrees(np.abs(np.arctan2(P[:,0],-P[:,1])))[(P[:,2]>0)&(ra>3.2)].min())
bpy.ops.object.select_all(action="DESELECT"); [bpy.data.objects[n].select_set(True) for n in BODY]
bpy.ops.export_scene.gltf(filepath=OUT,export_format="GLB",use_selection=True,export_materials="NONE",export_vertex_color="ACTIVE",export_all_vertex_colors=False,export_active_vertex_color_when_no_material=True,export_animations=False,export_yup=True)
say("total",tot)
print("# where the small eyes sit and the way they look (the game's axes; an eye of %.2f m fits)\nconst STALKS := ["%SEAT+", ".join("[Vector3(%.3f, %.3f, %.3f), Vector3(%.3f, %.3f, %.3f)]"%(p[0],p[2],-p[1],q[0],q[2],-q[1]) for p,q,_ in TIPS)+"]")
