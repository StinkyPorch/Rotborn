"""The ways down into the tunnels (2027-01-01): models/caverns/gate.glb.  Run: blender -b -P tools/blender/tunnel_gate.py
Made round one ramp, its middle at ground level: x across (the hole is 6 m wide), +z the end you walk in at (the ramp is
18 m long and drops 8.5 m), y up. Every ramp wears the same one (tunnels.gd _gateway). Meshes:
  GateRock   boulders and raw rock round the hole and down its walls, over the plain boxes that are solid
  GateRoot   two bundles of roots that grow out of the boulders and meet over the way in
  GateGrow   the great cap on top, shelves and little lights down the walls (red shade, green gills, blue stem)"""
import os
D=os.path.dirname(os.path.abspath(__file__)); exec(compile(open(os.path.join(D,"ring_caves.py")).read().split("\n# the floor of the cave")[0],"r","exec"))
OUT=os.path.join(D,"..","..","models","caverns","gate.glb")
src=open(os.path.join(D,"ring_caves.py")).read(); exec("BARK,BARKD"+src.split("\nBARK,BARKD",1)[1].split("\nbpy.ops.wm",1)[0])
bpy.ops.wm.read_factory_settings(use_empty=True)
rr=random.Random(8)
# in Blender's axes: x across, y = -z (so the way in is at y=-9), z up
def box(P,c,h_): q=np.abs(P-np.array(c))-np.array(h_); return np.linalg.norm(np.maximum(q,0),axis=1)+np.minimum(q.max(axis=1),0)
STONES=[]
for s in (-1,1):
    y=-9.6
    while y<9.6:
        r=rr.uniform(.62,1.25); STONES.append((s*rr.uniform(4.0,4.5),y,rr.uniform(-.15,.3),r,rr.uniform(.75,1.0))); y+=r*rr.uniform(1.05,1.5)
    for k in range(5): STONES.append((s*rr.uniform(3.9,5.6),-9.0+rr.uniform(-1.3,1.2),rr.uniform(-.2,.5),rr.uniform(.7,1.15),rr.uniform(.8,1.1)))
x=-3.4
while x<3.6: r=rr.uniform(.7,1.2); STONES.append((x,10.1+rr.uniform(-.1,.3),rr.uniform(0,.35),r,rr.uniform(.8,1.0))); x+=r*1.2
def rock(P):
    big=vn(P,.55,1); d=np.full(len(P),9.0)
    wob=.16*vn(P,1.1,2)+.10*np.abs(vn(P,2.6,3))
    for s in (-1,1):   # the walls, bulging in courses of raw rock
        ledge=.16*np.sin(P[:,2]*2.3+big*3.0+s)
        d=np.minimum(d,box(P,(s*3.72,0,-4.35),(.72,9.6,5.1))-.14-.5*np.clip(ledge,0,1)+wob*.8+.06)
    d=np.minimum(d,box(P,(0,9.75,-.25),(3.9,.50,.95))-.12+wob*.7)
    for x,y,z,r,f in STONES:
        q=(P-np.array((x,y,z)))/np.array((1.0,1.0,f)); d=smin(d,np.linalg.norm(q,axis=1)-r+wob*1.1,.16)
    # open: the way in, the way through, and nothing pokes out past 2.72 into it
    d=np.maximum(d,2.72+.18*vn(P,.9,5)-np.abs(P[:,0])) if False else np.where((np.abs(P[:,0])<2.95)&(P[:,1]<9.28),np.maximum(d,2.70+.16*vn(P,.9,5)-np.abs(P[:,0])),d)
    return np.maximum(d,-9.3-P[:,2])
r0=surface((-7.2,-11.4,-9.6),(7.2,11.9,2.2),.17,rock,.12)
T1=BVHTree.FromBMesh(r0); b=Body([]); b.parts=[(r0,[(.5,.5,.5,0)]*len(r0.verts))]; put("GateRock",b)
# the two bundles: wound strands from the boulders up and over
ARC=[(4.9,0,-.6),(4.55,0,1.2),(4.3,0,3.0),(3.9,0,4.6),(2.9,0,5.9),(1.5,0,6.65),(0,0,6.95)]
def arc(t,s):
    k=t*(len(ARC)-1); i=min(int(k),len(ARC)-2); f=k-i; a,b_=np.array(ARC[i]),np.array(ARC[i+1]); p=a+(b_-a)*f; return np.array((s*p[0],-9.35+.25*math.sin(t*5+s),p[2]))
LINES=[]
for s in (-1,1):
    for k in range(5):
        pts=[]; rs=[]
        for j in range(15):
            t=j/14; a=k*TAU/5+t*(4.6+.4*k)*s; w=.70*(1-t*.5); q=arc(t,s); tan=arc(min(t+.02,1),s)-arc(max(t-.02,0),s); tan/=np.linalg.norm(tan); u=np.cross(tan,(0,1,0)); u/=np.linalg.norm(u)
            pts.append(tuple(q+u*math.cos(a)*w+np.array((0,1,0))*math.sin(a)*w)); rs.append((.37+.07*(k%2))*(1-.62*t))
        LINES.append((smooth(pts,24),list(np.interp(np.linspace(0,1,24),np.linspace(0,1,15),rs))))
    for k in range(6):   # feet running out over the boulders and back along the rim
        a=rr.uniform(-.4,1.0) if k<3 else 2.2+.3*(k-3); L=rr.uniform(2.2,4.2); p=[(s*4.7,-9.35,1.5),(s*(4.9+.3*math.cos(a)),-9.35-.4*math.sin(a),.95)]
        dx,dy=(s*math.cos(a),-math.sin(a)) if k<3 else (s*.10*(k-3),1.0)
        for j in range(1,5):
            x_,y_=p[1][0]+dx*L*j/4+.2*math.sin(j*2+k),p[1][1]+dy*L*j/4+(0 if k<3 else .2); q=T1.ray_cast(V((x_,y_,4)),V((0,0,-1)),6); z=q[0].z if q[0] else 0.0; p.append((x_,y_,max(z,0.0)+.03))
        LINES.append((smooth(p,16),list(np.linspace(.30,.07,16))))
LO=[(min(p[0] for p in l)-.8,min(p[1] for p in l)-.8,min(p[2] for p in l)-.8) for l,_ in LINES]; HI=[(max(p[0] for p in l)+.8,max(p[1] for p in l)+.8,max(p[2] for p in l)+.8) for l,_ in LINES]
def roots(P):
    d=np.full(len(P),2.0)
    for (l,r),lo,hi in zip(LINES,LO,HI):
        m=np.all((P>lo)&(P<hi),axis=1)
        if m.any(): d[m]=smin(d[m],caps(P[m],l,r),.045)
    return d+.07*np.abs(vn(P*np.array([1,1,.5]),2.6,3))-.03+.04*vn(P,1.2,5)
w0=surface((-10.5,-14.2,-1),(10.5,-3.2,8.2),.105,roots,.15); T2=BVHTree.FromBMesh(w0); b=Body([]); b.parts=[(w0,paint_root(w0))]; put("GateRoot",b)
R_,G_,B_=(.95,0,0),(.35,1,0),(0,0,1)
b=Body([])
up=V((0,0,1))
b.cap(V((0,-9.5,7.25)),V((.06,-.20,1)),2.9,.05,R_,G_,None,0,flat=.42,glow=1,n=40,frill=9)      # the great cap over the way in
b.cap(V((-2.5,-9.9,6.3)),V((-.45,-.35,1)),1.25,.05,R_,G_,None,0,flat=.42,glow=1,n=26,frill=7); b.cap(V((2.9,-9.1,5.9)),V((.55,.1,1)),.95,.05,R_,G_,None,0,flat=.42,glow=1,n=24,frill=6)
for s in (-1,1):   # shelves up the bundles
    for k in range(9):
        z=.9+k*.55; x=s*float(np.interp(z,[p[2] for p in ARC],[p[0] for p in ARC])); a=rr.uniform(0,TAU); o=V((math.cos(a),math.sin(a),0)); q=T2.ray_cast(V((x,-9.35,z))+o*2.2,-o,2.4)
        if q[0]: b.cap(q[0]-o*.10,o*.45+up,rr.uniform(.26,.58),.04,R_,G_,None,0,flat=.4,glow=1 if k%2 else 0,n=16,frill=4)
    for k in range(20):   # and down the walls, thicker on the way down
        y=-7.6+k*.84+rr.uniform(-.3,.3); fl=-(y+9)/18*8.5; z=fl+rr.uniform(1.1,3.2)
        if z>-.2 and y>-4: z=rr.uniform(-1.4,-.3)
        q=T1.ray_cast(V((0,y,min(z,.4))),V((s,0,0)),5)
        if q[0]:
            o=V((-s,0,0)); r=rr.uniform(.22,.62)
            for j in range(rr.choice((1,2,3))): b.cap(q[0]+V((0,rr.uniform(-.3,.3)*j,-.26*j))-o*.08,o*.5+up,r*(1-.2*j),.04,R_,G_,None,0,flat=.4,glow=1,n=16,frill=4)
for k in range(16):   # little ones on the boulders
    x,y,z,r,f=rr.choice(STONES); a=rr.uniform(0,TAU); q=T1.ray_cast(V((x+math.cos(a)*r*.5,y+math.sin(a)*r*.5,4)),V((0,0,-1)),6)
    if q[0] and abs(q[0].x)>3.3:
        H=rr.uniform(.18,.5); t=q[0]+up*H; b.tube([q[0]-up*.1,q[0]+up*H*.5+V((.03,0,0)),t],[.05,.04,.035],B_,0,6,6); b.cap(t-up*.02,V((rr.uniform(-.2,.2),rr.uniform(-.2,.2),1)),H*.55,.02,R_,G_,None,0,flat=.6,glow=1,n=12,frill=0)
for k in range(11):   # drops of light hanging under the arch
    x=-2.2+k*.44+rr.uniform(-.1,.1); q=T2.ray_cast(V((x,-9.35,4.2)),up,4)
    if q[0]:
        L=rr.uniform(.35,1.15); e=q[0]-up*L; b.tube([q[0]+up*.1,e+V((.04,0,L*.5)),e],[.03,.018,.014],B_,0,5,8); b.cap(e,V((0,0,1)),.11,.02,(.3,1,0),(.35,1,0),None,0,flat=1.1,glow=1,n=10,frill=0)
b.parts=[(bm,[(*(tuple(c)+(0,))[:3],(tuple(c)+(0,))[3]) for c in cs]) for bm,cs in b.parts]
put("GateGrow",b)
for o in MESH:
    if o.name=="GateRock": pass
bpy.ops.object.select_all(action="SELECT"); bpy.ops.export_scene.gltf(filepath=OUT,export_format="GLB",use_selection=True,export_materials="NONE",export_vertex_color="ACTIVE",export_all_vertex_colors=False,export_active_vertex_color_when_no_material=True,export_animations=False,export_yup=True)
print("GATE ok",[(o.name,len(o.data.polygons),[round(x,1) for x in o.dimensions]) for o in MESH])
