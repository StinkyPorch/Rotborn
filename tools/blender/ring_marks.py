"""One great thing on each ledge that helps in a fight (2026-12-30, picked by the user): models/caverns/marks.glb, used by
ledge_marks.gd. Run:  blender -b -P tools/blender/ring_marks.py      Colours as in mini_bosses.py (alpha 1 glows)."""
import os
D=os.path.dirname(os.path.abspath(__file__)); exec(compile(open(os.path.join(D,"mini_bosses.py")).read().split("\nA=dict(")[0],"m","exec"))
def keep(b,name):
    vs=[]; fs=[]; cs=[]
    for bm,c in b.parts: o=len(vs); bm.verts.index_update(); bm.normal_update(); vs+=[(v.co.copy(),v.normal.copy()) for v in bm.verts]; fs+=[[o+v.index for v in f.verts] for f in bm.faces]; cs+=list(c)
    me=bpy.data.meshes.new(name); me.from_pydata([v for v,_ in vs],[],fs); big=bmesh.new(); big.from_mesh(me); tree=BVHTree.FromBMesh(big); big.free(); dirs=[V(d).normalized() for d in ((0,0,1),(1,0,.6),(-1,0,.6),(0,1,.6),(0,-1,.6))]; out=[]
    for (p,n),c in zip(vs,cs):
        o=sum(1 for d in dirs if (d+n*1.05).normalized().dot(n)>.05 and tree.ray_cast(p+n*.02,(d+n*1.05).normalized(),1.2)[0]); k=1-.62*o/len(dirs) if c[3]<.9 else 1; out+=[c[0]*k,c[1]*k,c[2]*k,c[3]]
    a=me.color_attributes.new("Color","FLOAT_COLOR","POINT"); a.data.foreach_set("color",[float(x) for x in out]); me.polygons.foreach_set("use_smooth",[True]*len(me.polygons)); me.materials.append(bpy.data.materials.new("m"))
    bpy.context.scene.collection.objects.link(bpy.data.objects.new(name,me)); print("MARK",name,len(vs))
Body.save=keep; bpy.ops.wm.read_factory_settings(use_empty=True)
def marks():   # one great thing in each quarter that works in a fight; round the origin, facing -Y (out over the map), metres
    ST=h("77715f"); BR=h("8a6a2c"); BK=h("5a3f2a"); rr=random.Random(2)
    b=Body([])   # 0 the drowned bell of the ruins
    for s in (1,-1): b.limb([(s*3.0,.2,0),(s*2.9,0,2.6),(s*2.2,0,5.2),(0,0,6.6)],[.85,.55,.5,.42],BK)
    for s in (1,-1): b.limb([(s*3.0,.2,0),(s*4.3,-.8,.1)],[.5,.12],BK); b.limb([(s*3.0,.2,0),(s*3.6,1.6,.1)],[.5,.12],BK); b.limb([(s*2.4,0,4.8),(s*3.7,.2,6.3),(s*3.9,.1,7.4)],[.32,.2,.05],BK)
    b.melt(.10,3,lambda p,n:.10*max(0,ridge((p.x,p.y,p.z*.35),1.6,3))-.04,lambda p,n,c:(mix(mix(c,tuple(x*.5 for x in c),.5+n3(p,1.5)),h("4f7a2a"),max(0,n.z-.3)*1.6),.0))
    b.save("MarkBell"); b=Body([]); M=Matrix.Translation((0,0,2.1)); b.lathe([(1.5,0),(1.72,-.12),(1.86,.02),(1.62,.45),(1.34,1.2),(1.2,2.1),(1.02,2.75),(.62,3.15),(0,3.28)],M,BR,.35,64,lambda co,no:mix(mix(h("a8812f"),h("3f7f68"),.5+n3(co,1.6)*1.3),h("5a3d14"),.5*(abs((co.z*2.2)%1-.5)<.07))); b.lathe([(1.5,0),(1.25,1.2),(1.1,2.1),(.5,2.9),(0,3)],M,h("1d1408"),0,48); b.blob((0,0,2.0),.42,BR,.35); b.tube([(0,0,2.1),(0,0,5)],[.08,.08],BR,.35)
    for k in range(8): a=k*TAU/8; p=V((math.cos(a)*1.36,math.sin(a)*1.36,3.35)); b.blob(p,.15,h("9dff6a"),1,(1,1,1.7),2)
    b.tube([(0,0,5.3),(0,0,6.5)],[.26,.2],BR,.35); b.save("MarkBellSwing")
    b=Body([])   # 1 the ember cap: a furnace grown out of the grove
    b.limb([(0,.2,0),(0,.1,1.5),(0,0,3.2),(0,0,4.6)],[2.0,1.75,1.25,.95],h("7a4a30"))
    for k in range(7): a=k*TAU/7+.3; b.limb([(math.cos(a)*1.4,math.sin(a)*1.4,.6),(math.cos(a)*2.7,math.sin(a)*2.7,.1)],[.55,.15],BK)
    def mouth(p): return max(0,1-V((p.x/.95,(p.y+1.7)/.9,(p.z-1.55)/1.05)).length)
    def cr(p): return max(0,1-abs(n3((p.x,p.y,p.z*.4),1.3,6))/.07)*(p.z>.5)
    b.melt(.10,3,lambda p,n:.10*ridge((p.x,p.y,p.z*.3),1.5,3)-.75*min(1,mouth(p)*2.2)-.06*cr(p),lambda p,n,c:((h("ff8a2a"),1.0) if mouth(p)>.22 else ((h("ff6a1a"),1.0) if cr(p)>.45 else (mix(c,h("24130c"),max(0,mouth(p)*5)+.4*n3(p,2)),0.0))))
    b.cap((0,0,3.9),(0,-.06,1),3.3,.5,h("b8371a"),h("ffb050"),None,14,h("ffdf9a"),.55,1,9,0,72)
    for x,y,z,r in ((2.5,-1.2,0,.8),(-2.7,-.9,0,1.0),(-2.0,1.8,0,.7),(2.3,1.6,0,1.1)): b.cap((x,y,z),(x*.06,y*.06,1),r,r*1.2,h("c4501f"),h("ffb050"),h("d9c4a0"),5,h("ffdf9a"),.7,1)
    b.save("MarkEmber")
    b=Body([])   # 2 the prism: a lens held by crystal claws
    def cry(p,d,L,r,col,a=.35):
        d=V(d).normalized(); u=d.orthogonal().normalized(); w=d.cross(u); bm=bmesh.new(); A=[[bm.verts.new(V(p)+d*t+(u*math.cos(j*TAU/6)+w*math.sin(j*TAU/6))*q) for j in range(6)] for t,q in ((-.3,r*.8),(L*.72,r))]; e=bm.verts.new(V(p)+d*L)
        for j in range(6): bm.faces.new((A[0][j],A[0][(j+1)%6],A[1][(j+1)%6],A[1][j])); bm.faces.new((A[1][j],A[1][(j+1)%6],e))
        bmesh.ops.split_edges(bm,edges=bm.edges); bm.normal_update(); b.add(bm,col,a,lambda co,no:mix(tuple(x*.55 for x in col),tuple(min(1,x*1.5+.05) for x in col),.4+.5*no.z+.35*no.x))
    C=[h("7a3fe0"),h("a05cff"),h("5a35c8")]
    b.ball((0,.2,.1),1.9,h("4a4152"),(1.3,1,.4)); b.melt(.12,3,lambda p,n:.15*n3(p,1.4))
    for k in range(12): a=math.pi*(-.12+1.24*k/11); o=V((math.cos(a),0,math.sin(a))); cry(V((0,0,3.7))+o*2.35,o+V((0,.12*(-1)**k,0)),1.5+.9*(k%2)+.4*rr.random(),.42,C[k%3])
    for x,L in ((-1.5,2.6),(1.5,2.9),(-2.3,1.5),(2.4,1.7),(0,1.2)): cry((x,.2,.2),(x*.18,.1,1),L,.5,C[int(abs(x))%3])
    b.tube([V((math.cos(i/24*TAU)*2.1,0,3.7+math.sin(i/24*TAU)*2.1)) for i in range(25)],[.26,.26],h("6b4fa0"),.35,10,72); b.blob((0,0,3.7),1.95,h("6a3fc0"),1,(1,.16,1),4); b.blob((0,-.30,3.7),1.1,h("a878ea"),1,(1,.14,1),3); b.blob((0,-.44,3.7),.42,h("e6d0ff"),1,(1,.2,1),3)
    for s in (1,-1): cry((s*1.0,0,1.0),(s*.35,0,1),1.6,.38,C[1])
    b.save("MarkPrism")
    b=Body([])   # 3 the dew lily: a pitcher that rains on those below
    b.limb([(0,1.4,0),(0,1.2,2.2),(0,.6,4.6),(0,-.7,5.9),(0,-2.0,5.5)],[.62,.42,.36,.32,.28],h("3f7a5a")); 
    for k in range(5): a=k*TAU/5; b.limb([(0,1.4,.3),(math.cos(a)*1.5,1.4+math.sin(a)*1.5,.08)],[.4,.12],h("2f5a48"))
    b.melt(.09,3,lambda p,n:.03*math.sin(math.atan2(p.y,p.x)*8),lambda p,n,c:(mix(c,h("6fd0a0"),.5*n3(p,1.5)+.2),.35))
    M=Matrix.Translation((0,-2.2,5.5))@Matrix.Rotation(math.pi+.25,4,"X"); W=lambda v,a,q:V((v.x*(1+.09*math.sin(a*6)*(v.z>1.4)*(v.z-1.4)),v.y*(1+.09*math.sin(a*6)*(v.z>1.4)*(v.z-1.4)),v.z))
    F=lambda co,no:mix(h("2f8fc0"),h("e6fbff"),max(0,(4.6-co.z)*.42)+.12*math.sin(math.atan2(co.y+2.2,co.x)*18)); b.lathe([(.2,-.1),(.55,.15),(.95,.9),(1.15,1.7),(1.75,2.45),(2.5,2.75)],M,h("3f9fd0"),.7,72,F,W); b.lathe([(.15,.2),(.8,.95),(1.02,1.75),(1.65,2.4),(2.5,2.76)],M,h("bff4ff"),.7,72,lambda co,no:mix(h("aef0ff"),h("ffffff"),.4+.4*math.sin(math.atan2(co.y+2.2,co.x)*18)),W)
    b.blob((0,-2.55,4.0),.55,h("8ff4ff"),1); 
    for k in range(5): a=k*TAU/5; c=V((math.cos(a)*.55,-2.75+math.sin(a)*.55,3.0)); b.tube([(0,-2.5,4.2),c+V((0,0,.6)),c],[.06,.05,.05],h("d8ffb0"),.35,6); b.blob(c,.14,h("d8ffb0"),1,sub=2)
    for a,L in ((.5,2.8),(2.5,3.1),(-1.0,2.2),(4.0,2.4)): o=V((math.cos(a),math.sin(a),0)); c=V((0,1.4,.3)); b.tube([c,c+o*L*.5+V((0,0,1.1)),c+o*L+V((0,0,.35))],[.12,.7,.04],h("3f8a5e"),.35,12,None,None,.16)
    b.lathe([(0,.10),(2.0,.12),(2.3,.2),(2.6,.06)],Matrix.Translation((0,-2.4,0)),h("4fd8f0"),.7,48); b.save("MarkLily")
marks(); bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=os.path.join(D,"..","..","models","caverns","marks.glb"),export_format="GLB",use_selection=True,export_materials="NONE",export_vertex_color="ACTIVE",export_all_vertex_colors=False,export_active_vertex_color_when_no_material=True,export_animations=False,export_yup=True)
