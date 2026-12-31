"""The caves, root lookouts and vines of the upper ring (2026-12-30, picked by the user): models/caverns/caves.glb.
Run:  blender -b -P tools/blender/ring_caves.py
One corner is made (between the north and the east ledge) on the map's own coordinates; ring_caves.gd turns it for
the other three. Points below are the game's (x, up, z). Meshes:
  CaveRock   the cave: wears the cliffs' own material          CaveRoot   the great root out of it and the lookout
  CaveGrowA/B  caps on the first and the second side (red: shade, green: gills and glow, blue: stem)
  CaveVines  what hangs down (alpha: how far down the strand, for the sway)   CaveClimb  the vine you can climb
  CaveStrand0-2  single strands for the ledges' rims
Prints the way through the cave and out along the root: PATH in ring_caves.gd."""
import os,sys,math,random
import numpy as np, openvdb as vdb
D=os.path.dirname(os.path.abspath(__file__)); exec(compile(open(os.path.join(D,"mini_bosses.py")).read().split("\nA=dict(")[0],"m","exec"))
OUT=os.path.join(D,"..","..","models","caverns","caves.glb")
def G(p): return (p[0],-p[2],p[1])
R0=np.random.default_rng(4).random((32,32,32)).astype(np.float32)
def vn(P,f,o=0):
    q=P*f+o*7.3; i=np.floor(q).astype(int); t=q-i; t=t*t*(3-2*t); i%=32; j=(i+1)%32; g=lambda a,b,c:R0[a,b,c]
    x0,y0,z0=i.T; x1,y1,z1=j.T; u,v,w=t.T; L=lambda a,b,k:a+(b-a)*k
    return L(L(L(g(x0,y0,z0),g(x1,y0,z0),u),L(g(x0,y1,z0),g(x1,y1,z0),u),v),L(L(g(x0,y0,z1),g(x1,y0,z1),u),L(g(x0,y1,z1),g(x1,y1,z1),u),v),w)*2-1
def caps(P,pts,rs):
    d=np.full(len(P),1e9)
    for a,b,r,s in zip(pts,pts[1:],rs,rs[1:]):
        a=np.array(a);e=np.array(b)-a; t=np.clip(((P-a)@e)/(e@e),0,1); d=np.minimum(d,np.linalg.norm(P-a-t[:,None]*e,axis=1)-(r+(s-r)*t))
    return d
def smin(a,b,k): h_=np.clip(.5+.5*(b-a)/k,0,1); return b+(a-b)*h_-k*h_*(1-h_)
def smooth(pts,n): return [tuple(p) for p in curve([V(p) for p in pts],n)]
def surface(lo,hi,vox,f,fine=.08):
    n=[int((h_-l)/vox)+1 for l,h_ in zip(lo,hi)]; ax=[l+np.arange(k)*vox for l,k in zip(lo,n)]
    P=np.stack(np.meshgrid(*ax,indexing="ij"),-1).reshape(-1,3); out=np.concatenate([f(P[i:i+400000]) for i in range(0,len(P),400000)]).reshape(n).astype(np.float32)
    g=vdb.FloatGrid(background=2.0); g.copyFromArray(np.clip(out,-2,2)); v,t,q=g.convertToPolygons(isovalue=0.0,adaptivity=fine); v=v*vox+np.array(lo)
    bm=bmesh.new(); V_=[bm.verts.new(p) for p in v]
    for c in list(q)+list(t):
        try: bm.faces.new([V_[i] for i in c][::-1])
        except ValueError: pass
    bm.normal_update(); k=[f_ for f_ in bm.faces][:400]; c=np.array([tuple(x.calc_center_median()) for x in k]); nn=np.array([tuple(x.normal) for x in k])
    if (f(c+nn*.15)-f(c-nn*.15)).mean()<0: bmesh.ops.reverse_faces(bm,faces=bm.faces); bm.normal_update()
    return bm
# the floor of the cave: level with the ledges at both ends, highest in the corner; the same both ways round
HALF=[(8.5,13,-61.4),(13.4,13,-55.7),(21,13,-53.2),(30,14,-53),(39,15,-52.5)]
F=HALF+[(47,15.6,-47)]+[(-z,y,-x) for x,y,z in HALF[::-1]]
fl=np.array([G(p) for p in smooth(F,51)]); m=len(fl); ce=[(p[0],p[1],p[2]+1.75) for p in fl]
near=lambda x,z:int(np.argmin(np.hypot(fl[:,0]-x,fl[:,1]+z)))
C=np.array(ce)
def side(i): d=C[min(i+1,m-1)]-C[max(i-1,0)]; o=np.array([d[1],-d[0],0]); o/=np.linalg.norm(o); return o if o@np.array([C[i][0],C[i][1],0])>0 else -o   # away from the map's middle
WIN=[(near(21,-53.2),2.3,0),(near(31.5,-53),1.9,.45),(near(47,-47),2.5,0),(near(53,-31.5),1.9,.45),(near(53.2,-21),2.3,0)]
win=[(C[i],-side(i),r,s) for i,r,s in WIN]
ROOT=[(47.3,15.05,-47.3),(43.4,15.0,-43.0),(39.6,14.7,-40.4),(36.6,14.1,-36.2),(33.6,13.6,-33.6)]; rt=smooth(ROOT,15); rg=[G(p) for p in rt]; NEST=(32.2,-32.2); TOPN=14.0; rr=random.Random(3)
hull=[3.5+.5*math.sin(i*.5) for i in range(m)]
teeth_=[(C[i],L) for i,L in ((14,2.2),(18,3.4),(23,1.6),(29,2.4),(34,3.6),(38,2.0))]
back=[tuple(C[i]+side(i)*3.6+(0,0,-1.6+.8*math.sin(i*.9))) for i in range(m)]; low=[tuple(C[i]+side(i)*5.0+(0,0,-4.6)) for i in range(m)]
AN=np.arctan2(fl[:,0],fl[:,1]); od=np.argsort(AN); floor_at=lambda P:np.interp(np.arctan2(P[:,0],P[:,1]),AN[od],fl[:,2][od])
ends=[(C[0]-(C[2]-C[0])*2.2,C[3]),(C[-4],C[-1]+(C[-1]-C[-3])*2.2)]
def cave(P,rough=1.0):
    wob=vn(P,.28,1)*.75+rough*(vn(P,.8,2)*.30+np.abs(vn(P,1.9,3))*.22+np.abs(vn(P*np.array([1,1,.35]),.55,9))*.9-.35)
    d=caps(P,ce,hull); d=smin(d,caps(P,back,[4.3+.9*math.sin(i*.7) for i in range(m)]),1.6); d=smin(d,caps(P,low,[3.2+1.0*math.sin(i*.55+1) for i in range(m)]),2.5)
    for c,L in teeth_: d=smin(d,caps(P,[c-(0,0,2),c-(0,0,2+L)],[2.0,.25]),1.2)
    d=d+wob; fz=floor_at(P); t=np.maximum(caps(P,ce,[2.45]*m)+vn(P,.7,6)*.28*rough,fz-P[:,2]); d=np.maximum(d,-t)
    for a_,b_ in ends: d=np.maximum(d,-np.maximum(caps(P,[tuple(a_),tuple(b_)],[2.9,2.45]),fz-P[:,2]))
    for c,o,r,sill in win: w=caps(P,[tuple(c+(0,0,.15)),tuple(c+o*7+(0,0,.15))],[r,r*1.3])+vn(P,.9,7)*.3*rough; d=np.maximum(d,-np.maximum(w,fz+sill-P[:,2]))
    return d
def root(P,rough=1.0):   # one great root, others wound round it, flat along its back; at its end it curls into a bowl
    n=len(rg); d=caps(P,rg,[2.1-1.0*(i/(n-1)) for i in range(n)]); top=np.interp(-(P[:,0]+P[:,1])*.7071,[-(p[0]+p[1])*.7071 for p in rg],[p[2]+.55 for p in rg])
    for k in range(4):
        w=[]
        for i in range(n): a=k*TAU/4+i*.55; q=np.array(rg[i]); q=q+np.array([.7071,-.7071,0])*math.cos(a)*1.25+np.array([0,0,1])*(math.sin(a)*1.0-.55); w.append(tuple(q))
        d=smin(d,caps(P,w,[.62-.2*i/(n-1) for i in range(n)]),.25)
    c=np.array([NEST[0],-NEST[1],TOPN-.1]); q=(P-c)/np.array([3.3,3.3,1.7]); d=smin(d,(np.linalg.norm(q,axis=1)-1)*1.7,.8); far=np.linalg.norm(P[:,:2]-c[:2],axis=1); k=np.clip((far-2.6)/4.0,0,1); top=TOPN+(np.maximum(top,TOPN)-TOPN)*k*k*(3-2*k)
    d=d+rough*(.16*np.abs(vn(P*np.array([1,1,.5]),2.0,3))-.10+.10*vn(P,.7,5)); return np.maximum(d,P[:,2]-top-.03*rough*vn(P,1.5,8))
BARK,BARKD,MOSS=(np.array(h(x)) for x in ("6e5238","2e2118","46602a"))
def paint_root(bm):
    co=np.array([tuple(x.co) for x in bm.verts]); no=np.array([tuple(x.normal) for x in bm.verts]); g=np.clip(.5+.8*vn(co*np.array([1,1,.45]),2.4,2)+.3*no[:,2],0,1)[:,None]; c=BARKD+(BARK-BARKD)*g; k=(np.clip((no[:,2]-.55)*2+vn(co,.9,5)*1.3,0,1)*.9)[:,None]; c=c*(1-k)+MOSS*(.7+.5*vn(co,2.6,8))[:,None]*k
    return [(*x,.0) for x in c]
MESH=[]
def put(name,b):
    big=bmesh.new(); L=big.verts.layers.float_color.new("Color") if False else None; cols=[]; me=bpy.data.meshes.new(name); vs=[]; fs=[]
    for bm,c in b.parts:
        o=len(vs); bm.verts.index_update(); vs+=[tuple(v.co) for v in bm.verts]; fs+=[[o+v.index for v in f.verts] for f in bm.faces]; cols+=list(c)
    me.from_pydata(vs,[],fs); a=me.color_attributes.new("Color","FLOAT_COLOR","POINT"); a.data.foreach_set("color",[float(x) for c in cols for x in c]); me.polygons.foreach_set("use_smooth",[True]*len(me.polygons)); me.materials.append(bpy.data.materials.new("m"))
    o=bpy.data.objects.new(name,me); bpy.context.scene.collection.objects.link(o); print("CAVE",name,len(vs)); MESH.append(o)
bpy.ops.wm.read_factory_settings(use_empty=True)
rock=surface((4,4,6),(68,68,24),.32,cave); T1=BVHTree.FromBMesh(rock); b=Body([]); b.parts=[(rock,[(.5,.5,.5,0)]*len(rock.verts))]; put("CaveRock",b)
wood=surface((26,26,8),(52,52,19),.16,root,.15); T2=BVHTree.FromBMesh(wood); b=Body([]); b.parts=[(wood,paint_root(wood))]
for k in range(9):   # the rim of the lookout: root ends curling up round it, open towards the cave and over the vine
    a=TAU*(k+.5)/9; u=V((math.cos(a),math.sin(a),0)); f_=u.dot(V((.7071,.7071,0)))
    if abs(f_)>.86: continue
    p=V((NEST[0],-NEST[1],TOPN-.5)); b.tube([p+u*2.6,p+u*3.5+V((0,0,.4)),p+u*3.6+V((0,0,1.1+.5*rr.random())),p+u*(2.9)+V((0,0,1.7+.7*rr.random()))],[.34,.28,.17,.04],h("6e5238"),0,9,26,lambda co,no:mix(h("7a5c3e"),h("35261a"),.5+.8*n3(co,3)))
put("CaveRoot",b)
# caps: shade in red, gills in green, stems in blue
R_,G_,B_=(.95,0,0),(.35,1,0),(0,0,1)
for sd in (0,1):
    b=Body([])
    for k in range(60):
        i=rr.randrange(3,m-3)
        if (i>=m//2)!=bool(sd): continue
        a=rr.uniform(0,TAU); o=V(side(i)); u=o*math.cos(a)+V((0,0,math.sin(a))); u.z=min(max(u.z,-.10),.75); q=T1.ray_cast(V(ce[i]),u.normalized(),3.6)
        if q[0]: r=rr.uniform(.22,.60); b.cap(q[0]-u.normalized()*r*.35,V((0,0,1))-u.normalized()*.25,r,.03,R_,G_,None,0,flat=.45,glow=1,n=14,frill=4)
    for c,o,r,_ in win:
        for k in range(7):
            a=rr.uniform(-.5,3.6); s=V((-o[1],o[0],0)); q=T1.ray_cast(V(c)+V(o)*8+s*math.cos(a)*(r+.8)+V((0,0,math.sin(a)*(r+.75))),-V(o),10)
            if q[0] and (q[0].x>q[0].y)==bool(sd): b.cap(q[0]-V(o)*.1,V(o)*.4+V((0,0,1)),rr.uniform(.45,1.05),.05,R_,G_,None,3,(1,.35,0),flat=.4,glow=0,n=18,frill=5)
    put("CaveGrow"+"AB"[sd],b)
VI,VD,LF,LL=h("4c5a2a"),h("26301a"),h("4f7f2c"),h("8fb84a")
def strand(b,p,L,seed,r=.055,leaf=.36,every=.26):
    q=random.Random(seed); n=max(4,int(L/.9)); pts=[V(p)+V((.12*math.sin(j*1.3+seed),.12*math.cos(j*1.7+seed),-L*j/n)) for j in range(n+1)]; at=lambda z:max(0,min(1,(p[2]-z)/9.0))
    i0=len(b.parts); b.tube([V(p)+V((0,0,.25))]+pts[1:],[r,r*.9,r*.5],VI,.0,5,n*2)
    bm=bmesh.new(); cols=[]; z=.3; a=q.random()*TAU
    while z<L:
        a+=2.4+q.random()*.6; f=z/L*n; j=min(int(f),n-1); c=pts[j].lerp(pts[j+1],f-j); u=V((math.cos(a),math.sin(a),-.55)).normalized(); w=V((-math.sin(a),math.cos(a),0)); s=leaf*q.uniform(.7,1.25)*(1-.45*z/L); t=q.random()
        k=[bm.verts.new(x) for x in (c,c+u*s*.55+w*s*.42+V((0,0,-.05)),c+u*s*1.25+V((0,0,-s*.25)),c+u*s*.55-w*s*.42+V((0,0,-.05)),c+u*s*.6+V((0,0,.05)))]
        for x,y in ((0,1),(1,2),(2,3),(3,0)): bm.faces.new((k[4],k[x],k[y]))
        g=mix(LF,LL,t); cols+=[tuple(x*.55 for x in g),g,tuple(min(1,x*1.15) for x in g),g,tuple(x*.9 for x in g)]; z+=every*q.uniform(.6,1.3)
    b.parts.append((bm,[(*c,0) for c in cols]))
    for x in range(i0,len(b.parts)): bm,c=b.parts[x]; b.parts[x]=(bm,[(*k_[:3],at(v.co.z)) for v,k_ in zip(bm.verts,c)])
b=Body([]); N=0
for c,o,r,_ in win:   # curtains round the openings: thick at the sides, short over the way in
    s=V((-o[1],o[0],0))
    for k in range(21):
        x=(k-10)/10*(r+2.6); best=None   # (from where the rock bulges out furthest, so it hangs clear of it)
        for j in range(8):
            q=T1.ray_cast(V(c)+V(o)*9+s*x+V((0,0,r+1.6-j*(.25 if abs(x)<r else .4))),-V(o),11)
            if q[0] and (best is None or (q[0]-best).dot(V(o))>.12): best=q[0]
        if best: N+=1; strand(b,best+V(o)*.12,(rr.uniform(.5,1.2) if abs(x)<r*.9 else rr.uniform(2.6,7.0)),N)
for k in range(34):   # under the root and the lookout
    i=rr.uniform(3,14); p=V(rg[int(i)]) if k<14 else V((NEST[0],-NEST[1],TOPN)); a=rr.uniform(0,TAU); p=p+V((math.cos(a),math.sin(a),0))*(rr.uniform(.6,1.3) if k<14 else rr.uniform(1.6,2.9)); q=T2.ray_cast(V((p.x,p.y,6)),V((0,0,1)),14)
    if q[0]: N+=1; strand(b,q[0]+V((0,0,.1)),rr.uniform(1.5,5.5),N)
for k in range(46):   # and from the cave's belly
    i=rr.randrange(6,m-6); p=C[i]-side(i)*rr.uniform(1.5,3.0); q=T1.ray_cast(V((p[0],p[1],3)),V((0,0,1)),14)
    if q[0]: N+=1; strand(b,q[0]+V((0,0,.1)),rr.uniform(1.2,4.5),N)
put("CaveVines",b)
b=Body([])   # the one you climb: three stems wound together, over the lookout's lip and down to the floor
c=V((NEST[0]-2.62,-NEST[1]-2.62,0)); inw=V((.7071,.7071,0)); print("CLIMB",tuple(c))
for k in range(3):
    pts=[]
    for j in range(40): z=TOPN+.12-(TOPN+.1)*j/39; a=j*.62+k*TAU/3; pts.append(c+V((math.cos(a)*.17,math.sin(a)*.17,z)))
    b.tube([c+inw*(1.9+.3*k)+V((-.5+.5*k,.5-.5*k,TOPN-.12)),c+inw*1.0+V((0,0,TOPN+.12))]+pts,[.10]+[.15]*8+[.12],mix(h("6b7a35"),h("4c5a2a"),k/2),0,8,90,lambda co,no:mix(h("7d8c40"),h("39451f"),.5+.7*n3(co,3)))
strand(b,c+V((0,0,TOPN)),TOPN-.4,901,.03,.36,.20); strand(b,c+V((.1,-.1,TOPN-.2)),TOPN-1.4,902,.03,.30,.26)
b.parts=[(bm,[(*k_[:3],0) for k_ in c_]) for bm,c_ in b.parts]
put("CaveClimb",b)
for k,L in enumerate((2.4,4.0,5.6)): b=Body([]); strand(b,V((0,0,0)),L,50+k); strand(b,V((.35,.1,0)),L*.6,60+k); put("CaveStrand%d"%k,b)
bpy.ops.object.select_all(action="SELECT"); bpy.ops.export_scene.gltf(filepath=OUT,export_format="GLB",use_selection=True,export_materials="NONE",export_vertex_color="ACTIVE",export_all_vertex_colors=False,export_active_vertex_color_when_no_material=True,export_animations=False,export_yup=True)
print("PATH ["+", ".join("Vector3(%.1f, %.1f, %.1f)"%(p[0],p[2],-p[1]) for p in fl[::2])+"]"); print("ROOT ["+", ".join("Vector3(%.1f, %.1f, %.1f)"%(p[0],p[1]+.55,p[2]) for p in rt[3::3])+"]")
# is there room to walk, and is it closed underfoot?
bad=[]
for i in range(1,m-1):
    p=V(fl[i])+V((0,0,.9)); q=T1.ray_cast(p,V((0,0,-1)),1.4); r_=T1.ray_cast(p,V((0,0,1)),2.0)
    if not q[0] or r_[0]: bad.append(i)
print("WALK bad",bad)
