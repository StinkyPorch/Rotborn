"""What grows along the top of the cliffs, all the way round (2027-01-01): models/caverns/rim.glb.
Run: blender -b -P tools/blender/rim_growth.py
  RimShelf_a.._d  great bracket fungi, one over the other; they grow out of a wall: back at z=0, out along +z (the game's), 1 = the widest one's half width
  RimGrove_a.._c  tall thin-stemmed caps leaning out, standing on y=0, about 1 high
Colours as in shaders/cave_growth.gdshader: red cap, green gills and light, blue stem."""
import os
D=os.path.dirname(os.path.abspath(__file__)); exec(compile(open(os.path.join(D,"ring_caves.py")).read().split("\n# the floor of the cave")[0],"r","exec"))
OUT=os.path.join(D,"..","..","models","caverns","rim.glb")
src=open(os.path.join(D,"ring_caves.py")).read(); exec("MESH=[]\ndef put"+src.split("MESH=[]\ndef put")[1].split("\nbpy.ops.wm",1)[0])
bpy.ops.wm.read_factory_settings(use_empty=True)
CAP,GILL,STEM=(.95,0,0,0),(.42,.30,0,.5),(0,0,1,0)
def bracket(b,c,R,out,th,seed,NA=40):   # c: where it leaves the wall; Blender: out of the wall is -y
    bm=bmesh.new(); cols=[]; rows=[]; rs=np.array([0,.14,.28,.42,.55,.67,.78,.87,.94,.985,1.0,.985,.93,.80,.60,.38,.15,0]); n1=lambda x,o: float(vn(np.array([[x,o*.37,seed*1.7]]),1.0,1)[0])
    top=10
    for i,r in enumerate(rs):
        row=[]
        for j in range(NA+1):
            a=math.pi*(-.12+1.24*j/NA); lob=1+.16*n1(a*1.3+3,1)+.07*n1(a*4.1,2)+.03*n1(a*9,3); w=R*lob*(1+.03*math.sin(a*11+seed)*r)
            x=math.cos(a)*r*w; y=-math.sin(a)*r*w*out
            if i<=top: z=th*(1-r**2.4)*.9+th*.10*math.sin(r*17+seed+n1(a*2,5)*2)*(1-r)*1.4-th*.30*r*r*(1+.5*n1(a*2.2,4)); col=CAP
            else: z=-th*.30*r*r*(1+.5*n1(a*2.2,4))-th*(.18+.85*(1-r)**.8)*(1 if r<.98 else .35)+(.022*R*(1 if j%2 else -1) if .2<r<.82 else 0); col=GILL if r<.96 else (.95,.15,0,0)
            row.append(bm.verts.new((c[0]+x,c[1]+y+.12*R,c[2]+z))); cols.append(col)
        rows.append(row)
    for A,B_ in zip(rows,rows[1:]):
        for j in range(NA):
            try: bm.faces.new((A[j],B_[j],B_[j+1],A[j+1]))
            except ValueError: pass
    bm.normal_update(); b.parts.append((bm,cols))
def thread(b,p,L,r,seed):
    i0=len(b.parts); e=V(p)-V((0,0,L)); b.tube([V(p)+V((0,0,.05)),V(p)+V((.02*math.sin(seed),.02,-L*.5)),e],[r,r*.7,r*.5],(0,0,1),0,4,5); b.blob(tuple(e),r*2.2,(.4,.5,0),.5,(1,1,1.3),1)
rr=random.Random(21)
SETS=[[(0,0,0,1.0),(.45,0,-.62,.62),(-.55,0,-.95,.48),(-.1,0,.55,.42)],[(0,0,0,1.0),(-.62,0,.42,.66),(.5,0,-.5,.55)],[(0,0,0,1.0),(.7,0,.35,.55),(.95,0,-.25,.40),(-.7,0,-.45,.58),(-.2,0,-.9,.36)],[(0,0,0,1.0),(.15,0,-.55,.74),(-.05,0,-1.05,.5),(.2,0,-1.42,.3)]]
for k,st in enumerate(SETS):
    b=Body([])
    for j,(x,y,z,R) in enumerate(st):
        bracket(b,(x,y,z),R,rr.uniform(.72,.95),.20*R+.05,k*7+j,44 if j==0 else 30)
        for q in range(7 if j==0 else 4):
            a=rr.uniform(.5,2.6); rad=R*rr.uniform(.35,.8); thread(b,(x+math.cos(a)*rad,-math.sin(a)*rad*.8+.1*R,z-.16*R),rr.uniform(.18,.55)*R,.011,q)
    b.parts=[(bm,[(*(tuple(c)+(0,))[:3],(tuple(c)+(0,))[3]) for c in cs]) for bm,cs in b.parts]; put("RimShelf_"+"abcd"[k],b)
R_,G_,B_=(.95,0,0),(.35,1,0),(0,0,1)
for k in range(3):
    b=Body([])
    for j in range((6,5,7)[k]):
        H=rr.uniform(.35,1.0) if j else 1.0; a=rr.uniform(0,TAU); p=V((math.cos(a)*rr.uniform(.05,.42),math.sin(a)*.25,-.05)) if j else V((0,0,-.05)); lean=V((rr.uniform(-.25,.25),-rr.uniform(.05,.35),0))*H
        pts=[p,p+V((0,0,H*.35))+lean*.15,p+V((0,0,H*.72))+lean*.6,p+V((0,0,H))+lean]; b.tube(pts,[.045*H+.012,.030*H+.006,.024*H+.005,.026*H+.005],B_,0,9,14)
        R=H*rr.uniform(.22,.36); b.cap(pts[-1]-V((0,0,R*.25)),(pts[-1]-pts[-2]).normalized()+V((0,0,1)),R,.02,R_,G_,None,0,flat=rr.uniform(.45,.9),glow=1,n=22,frill=6)
        for q in range(5): a=TAU*q/5+j; e=pts[-1]+V((math.cos(a),math.sin(a),0))*R*.75-V((0,0,R*.1)); thread(b,tuple(e),rr.uniform(.06,.2),.004,q)
    b.parts=[(bm,[(*(tuple(c)+(0,))[:3],(tuple(c)+(0,))[3]) for c in cs]) for bm,cs in b.parts]; put("RimGrove_"+"abc"[k],b)
bpy.ops.object.select_all(action="SELECT"); bpy.ops.export_scene.gltf(filepath=OUT,export_format="GLB",use_selection=True,export_materials="NONE",export_vertex_color="ACTIVE",export_all_vertex_colors=False,export_active_vertex_color_when_no_material=True,export_animations=False,export_yup=True)
print("RIM",[(o.name,len(o.data.polygons),[round(x,2) for x in o.dimensions]) for o in MESH])
