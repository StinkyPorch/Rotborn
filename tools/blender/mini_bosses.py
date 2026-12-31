"""Five mini bosses with bodies and bones of their own (2026-12-30, picked by the user): models/enemies/mini_<name>.glb.
Run:  blender -b -P tools/blender/mini_bosses.py -- [brute matron bile maw prophet]
Metres, Z up, facing -Y. Corner colour alpha: 0 matte, .35 shiny, .7 moss or cloth, 1 glow (shaders/mini_boss.gdshader).
The bones are moved by mini_rig.gd: a skin follows the bones nearest to it, a piece set on it goes along whole."""
import bpy, bmesh, sys, os, math, random
from mathutils import Vector as V, Matrix, noise
from mathutils.bvhtree import BVHTree
OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),"..","..","models","enemies"); TAU=math.tau
def h(s): return tuple((int(s[i:i+2],16)/255)**2.2 for i in (0,2,4))
def n3(p,f,s=0): return noise.noise(V((p[0]*f+s,p[1]*f-s*1.7,p[2]*f+s*.6)))
def ridge(p,f,s=0): return 1-abs(n3(p,f,s))*2
def lerp(a,b,t): return a+(b-a)*t
def mix(a,b,t): t=max(0,min(1,t)); return tuple(x+(y-x)*t for x,y in zip(a,b))
def curve(pts,n):
    P=[V(p) for p in pts]; g=lambda i:P[max(0,min(len(P)-1,i))]; out=[]
    for i in range(n+1):
        t=i/n*(len(P)-1); k=min(int(t),len(P)-2); f=t-k; a,b,c,d=g(k-1),g(k),g(k+1),g(k+2)
        out.append(.5*(2*b+(c-a)*f+(2*a-5*b+4*c-d)*f*f+(3*b-a-3*c+d)*f**3))
    return out
class Body:
    def __init__(s,bones): s.soft=[]; s.parts=[]; s.how=[]; s.on=None; s.bones=bones
    def ball(s,c,r,col,sq=(1,1,1)): s.soft.append((V(c),V(c),r,r,col,V(sq)))
    def limb(s,pts,rs,col,n=None):
        q=curve(pts,n or (len(pts)-1)*4); m=len(q)-1; R=lambda t:(lambda x,k:lerp(rs[k],rs[min(k+1,len(rs)-1)],x-k))(t*(len(rs)-1),min(int(t*(len(rs)-1)),len(rs)-1))
        for i in range(m): s.soft.append((q[i],q[i+1],R(i/m),R((i+1)/m),col,V((1,1,1))))
    def melt(s,vox=.035,smooth=5,disp=None,paint=None,a=0.0):
        b=bmesh.new()
        for p,q,r0,r1,c,sq in s.soft:
            t=bmesh.new()
            for o,r in ((p,r0),(q,r1)): bmesh.ops.create_icosphere(t,subdivisions=2,radius=1,matrix=Matrix.Translation(o)@Matrix.Diagonal((r*sq.x,r*sq.y,r*sq.z,1)))
            if (p-q).length>1e-4:
                e=bmesh.ops.convex_hull(t,input=t.verts); bmesh.ops.delete(t,geom=list({v for v in e["geom_interior"] if isinstance(v,bmesh.types.BMVert)}),context="VERTS")
            me=bpy.data.meshes.new("t"); t.to_mesh(me); t.free(); b.from_mesh(me); bpy.data.meshes.remove(me)
        me=bpy.data.meshes.new("g"); b.to_mesh(me); b.free(); o=bpy.data.objects.new("g",me); bpy.context.scene.collection.objects.link(o)
        m=o.modifiers.new("r","REMESH"); m.mode="VOXEL"; m.voxel_size=vox; m=o.modifiers.new("s","SMOOTH"); m.factor=.5; m.iterations=smooth
        e=o.evaluated_get(bpy.context.evaluated_depsgraph_get()); bm=bmesh.new(); bm.from_mesh(e.to_mesh()); bpy.data.objects.remove(o); bm.normal_update()
        def near(p):
            W=[]; 
            for A,B,r0,r1,c,sq in s.soft:
                d=B-A; t=0 if d.length_squared<1e-9 else max(0,min(1,(p-A).dot(d)/d.length_squared)); W.append(((p-A-d*t).length-lerp(r0,r1,t)*max(sq),c))
            m0=min(w for w,_ in W); T=0; out=[0,0,0]
            for w,c in W:
                if w-m0<.12: k=math.exp(-(w-m0)/.03); T+=k; out=[x+y*k for x,y in zip(out,c)]
            return tuple(x/T for x in out)
        cols=[]
        for v in bm.verts:
            c=near(v.co); al=a; n=v.normal.copy()
            if paint:
                r=paint(v.co,n,c); c,al=r if len(r)==2 else (r,a)
            cols.append((*c,al))
        if disp:
            D=[disp(v.co,v.normal) for v in bm.verts]; N=[v.normal.copy() for v in bm.verts]
            for v,d,n in zip(bm.verts,D,N): v.co+=n*d
        bm.normal_update(); s.parts.append((bm,cols)); s.how.append(None); s.soft=[]; s.bvh=BVHTree.FromBMesh(bm); return bm
    def add(s,bm,col,a=0.0,fn=None):
        bm.verts.ensure_lookup_table(); k=[v.co for v in bm.verts][:8]; s.how.append(s.on if s.on else sum(k,V())/len(k)); bm.normal_update(); s.parts.append((bm,[((*fn(v.co,v.normal),a) if fn else (*col,a)) for v in bm.verts]))
    def tube(s,pts,rs,col,a=0.0,seg=8,n=None,fn=None,sq=1):
        q=curve(pts,n or (len(pts)-1)*5); m=len(q)-1; b=bmesh.new(); rg=[]; up=V((0,0,1))
        for i,p in enumerate(q):
            d=(q[min(i+1,m)]-q[max(i-1,0)]).normalized(); x=d.cross(up); x=x.normalized() if x.length>.05 else d.cross(V((1,0,0))).normalized(); y=x.cross(d); t=i/m*(len(rs)-1); k=min(int(t),len(rs)-1); r=lerp(rs[k],rs[min(k+1,len(rs)-1)],t-k)
            rg.append([b.verts.new(p+x*math.cos(j*TAU/seg)*r+y*math.sin(j*TAU/seg)*r*sq) for j in range(seg)])
        for A,B in zip(rg,rg[1:]):
            for j in range(seg): b.faces.new((A[j],A[(j+1)%seg],B[(j+1)%seg],B[j]))
        b.faces.new(rg[0][::-1]); b.faces.new(rg[-1]); bmesh.ops.recalc_face_normals(b,faces=b.faces); s.add(b,col,a,fn)
    def lathe(s,prof,M,col,a=0.0,n=36,fn=None,warp=None):
        b=bmesh.new(); rg=[]
        for r,z in prof: rg.append([b.verts.new(M@(warp(V((math.cos(j*TAU/n)*r,math.sin(j*TAU/n)*r,z)),j*TAU/n,r) if warp else V((math.cos(j*TAU/n)*r,math.sin(j*TAU/n)*r,z)))) for j in range(n)])
        for A,B in zip(rg,rg[1:]):
            for j in range(n): b.faces.new((A[j],A[(j+1)%n],B[(j+1)%n],B[j]))
        bmesh.ops.remove_doubles(b,verts=b.verts,dist=1e-4); bmesh.ops.recalc_face_normals(b,faces=b.faces); s.add(b,col,a,fn)
    def blob(s,c,r,col,a=0.0,sq=(1,1,1),sub=3,R=None):
        b=bmesh.new(); bmesh.ops.create_icosphere(b,subdivisions=sub,radius=1,matrix=Matrix.Translation(V(c))@(R or Matrix())@Matrix.Diagonal((r*sq[0],r*sq[1],r*sq[2],1))); s.add(b,col,a)
    def out(s,p,d,lift=0):
        """the skin outwards from p along d"""
        d=V(d).normalized(); q=s.bvh.ray_cast(V(p)+d*6,-d); return (q[0]+d*lift,q[1]) if q[0] else (V(p),d)
    def cap(s,p,d,r,l,top,under,stem=None,spots=0,spot=(.8,.75,.6),flat=.55,glow=0,frill=0,seed=0,n=36):
        d=V(d).normalized(); M=Matrix.Translation(V(p))@V((0,0,1)).rotation_difference(d).to_matrix().to_4x4()
        w=(lambda v,a,q:V((v.x,v.y,v.z+math.sin(a*frill+seed)*r*.05*(q/r)**3))) if frill else None
        if stem: s.lathe([(r*.3,-.05),(r*.2,l*.4),(r*.24,l)],M,stem,.0,12)
        G=lambda co,no:mix(under,tuple(x*.45 for x in under),.5+.5*math.cos(math.atan2((M.inverted()@co).y,(M.inverted()@co).x)*n/2))
        s.lathe([(r*.2,l+r*.06),(r*.6,l-r*.02),(r*.98,l-r*.10)],M,under,glow,n*2,G,w)
        T=lambda co,no:mix(top,tuple(min(1,x*1.7+.02) for x in top),max(0,((M.inverted()@co).xy.length/r-.72)*2.4)+.25*n3(co,5/r*.3,seed))
        s.lathe([(r*.98,l-r*.10),(r*1.03,l-r*.02),(r*.98,l+r*.12),(r*.82,l+r*flat*.55),(r*.55,l+r*flat*.85),(r*.25,l+r*flat*.98),(0,l+r*flat)],M,top,.35,n,T,w)
        for k in range(spots):
            a=k*2.4+seed; q=.2+.6*((k*3+1)%7)/7; s.blob(M@V((math.cos(a)*r*q,math.sin(a)*r*q,l+r*flat*math.sqrt(max(0,1-q*q*.92)))),r*(.13 if k%2 else .09),spot,.35,(1,1,.5),2,V((0,0,1)).rotation_difference(d).to_matrix().to_4x4())
    def save(s,name):
        big=bmesh.new(); allc=[]; s.count=[(None,len(c)) for _,c in s.parts]
        for bm,c in s.parts:
            me=bpy.data.meshes.new("p"); bm.to_mesh(me); big.from_mesh(me); allc+=c; bpy.data.meshes.remove(me); bm.free()
        big.normal_update(); big.verts.ensure_lookup_table(); tree=BVHTree.FromBMesh(big); dirs=[V(d).normalized() for d in ((0,0,1),(1,0,.6),(-1,0,.6),(0,1,.6),(0,-1,.6),(.6,.6,-.3),(-.6,-.6,-.3))]
        L=[]
        for v,c in zip(big.verts,allc):
            o=0
            for d in dirs:
                e=(d+v.normal*1.05).normalized()
                if e.dot(v.normal)>.05 and tree.ray_cast(v.co+v.normal*.012,e,.55)[0]: o+=1
            k=1-.62*o/len(dirs) if c[3]<.9 else 1; L.append((c[0]*k,c[1]*k,c[2]*k,c[3]))
        own=[]
        for (bm,c),how in zip(s.count,s.how): own+=[how]*c
        me=bpy.data.meshes.new(name); big.to_mesh(me); big.free(); ca=me.color_attributes.new("Color","FLOAT_COLOR","POINT")
        ca.data.foreach_set("color",[x for c in L for x in c]); me.polygons.foreach_set("use_smooth",[True]*len(me.polygons)); me.materials.append(bpy.data.materials.new("m"))
        o=bpy.data.objects.new(name,me); bpy.context.scene.collection.objects.link(o)
        arm=bpy.data.armatures.new("Bones"); ao=bpy.data.objects.new("Bones",arm); bpy.context.scene.collection.objects.link(ao); bpy.context.view_layer.objects.active=ao; bpy.ops.object.mode_set(mode="EDIT")
        for n,par,a,e,r in s.bones:
            b=arm.edit_bones.new(n); b.head=V(a); b.tail=V(a)+V((0,0,.2))
            if par: b.parent=arm.edit_bones[par]
        bpy.ops.object.mode_set(mode="OBJECT"); G=[o.vertex_groups.new(name=b[0]) for b in s.bones]; ix={b[0]:k for k,b in enumerate(s.bones)}; memo={}
        def near(p):
            ds=[]
            for k,(n,_,a,e,r) in enumerate(s.bones):
                if r<=0 or (n.endswith("_l") and p.x<-.02) or (n.endswith("_r") and p.x>.02): continue
                a=V(a); d=V(e)-a; t=max(0,min(1,(p-a).dot(d)/max(d.length_squared,1e-9))); ds.append(((p-a-d*t).length/r,k))
            ds.sort(); ds=ds[:3]; w=[1/max(x,.05)**4 for x,_ in ds]; T=sum(w); return [(k,x/T) for x,(_,k) in zip(w,ds) if x/T>.03]
        for v,h_ in zip(me.vertices,own):
            if isinstance(h_,str): W=[(ix[h_],1.0)]
            elif h_ is None: W=near(v.co)
            else:
                q=h_.freeze() if not h_.is_frozen else h_; W=memo.get(q) or memo.setdefault(q,near(q))
            for k,x in W: G[k].add([v.index],x,"REPLACE")
        o.parent=ao; o.modifiers.new("Armature","ARMATURE").object=ao; bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); ao.select_set(True)
        bpy.ops.export_scene.gltf(filepath=os.path.join(OUT,"mini_"+name+".glb"),export_format="GLB",use_selection=True,export_materials="NONE",export_skins=True,export_def_bones=False,export_vertex_color="ACTIVE",export_all_vertex_colors=False,export_active_vertex_color_when_no_material=True,export_animations=False,export_yup=True)
        print("MINI",name,len(me.vertices),"tall %.2f"%max(v.co.z for v in me.vertices))
def teeth(b,pts,l,r,col,d=None,j=.25,seed=1):
    rr=random.Random(seed)
    for p,dr in pts:
        k=l*(1+rr.uniform(-j,j)); p=V(p); dr=V(dr).normalized(); b.tube([p-dr*k*.25,p+dr*k*.45,p+dr*k+(d or V((0,0,0)))*k*.35],[r,r*.72,r*.05],col,.35,7,6,lambda co,no:mix(h("8a6a45"),col,((co-p).dot(dr)/k)*1.6))
def claws(b,c,dirs,l,r,col):
    for d in dirs: d=V(d).normalized(); p=V(c); b.tube([p,p+d*l*.6,p+d*l+V((0,0,-l*.35))],[r,r*.75,r*.08],col,.35,8,6)

def brute():   # a walking stump: fists like boulders, a furnace in the chest, shelves of fungus down the back
    b=Body([("pelvis",None,(0,.05,.95),(0,.05,1.15),.42),("chest","pelvis",(0,.1,1.3),(0,.15,1.95),.62),("head","chest",(0,-.3,1.98),(0,-.65,2.0),.30),("jaw","head",(0,-.45,1.86),(0,-.8,1.72),.17),("arm_l","chest",(0.82,0.06,1.95),(1.18,-0.04,1.4),0.34),("arm_r","chest",(-0.82,0.06,1.95),(-1.18,-0.04,1.4),0.34),("fore_l","arm_l",(1.2,-0.05,1.35),(1.27,-0.45,0.45),0.4),("fore_r","arm_r",(-1.2,-0.05,1.35),(-1.27,-0.45,0.45),0.4),("thigh_l","pelvis",(0.3,0.05,0.95),(0.44,-0.05,0.58),0.24),("thigh_r","pelvis",(-0.3,0.05,0.95),(-0.44,-0.05,0.58),0.24),("shin_l","thigh_l",(0.44,-0.06,0.55),(0.46,0,0.1),0.24),("shin_r","thigh_r",(-0.44,-0.06,0.55),(-0.46,0,0.1),0.24)]); BK=h("4a3325"); BL=h("6d4c34"); ST=h("55524f"); HOT=h("ff7a1e")
    b.ball((0,.05,1.05),.42,BK,(1.2,.95,.9)); b.ball((0,-.02,1.62),.62,BK,(1.35,.95,.95)); b.ball((0,.28,2.0),.5,BK,(1.45,.95,.8))
    for s in (1,-1):
        b.limb([(s*.3,.05,.95),(s*.44,-.06,.55),(s*.46,.02,.12)],[.27,.2,.22],BK); b.ball((s*.47,-.12,.1),.2,BL,(1,1.35,.5))
        b.ball((s*.82,.06,1.95),.36,BL); b.limb([(s*.85,.03,1.9),(s*1.22,-.05,1.35),(s*1.25,-.32,.75)],[.28,.24,.36],BK); b.ball((s*1.27,-.4,.48),.40 if s>0 else .5,ST,(.95,1.05,.95))
        for k in range(3): b.ball((s*(1.08+k*.17),-.72,.42+.03*k),.14,ST,(.9,1.1,1.1))
    b.ball((0,-.52,2.0),.33,BL,(1.05,1,.85)); b.ball((0,-.72,1.78),.25,BL,(1.35,.95,.6))
    b.limb([(-.32,-.74,2.14),(0,-.84,2.08),(.32,-.74,2.14)],[.07,.1,.07],BK)
    def chest(p): return max(0,1-V(((p.x)/.42,(p.y+.62)/.30,(p.z-1.42)/.36)).length)
    def glow(p): return max(0,1-abs(n3((p.x,p.y,p.z*.55),3.1,6))/.055)*(max(0,min(1,chest(p)*3))+ .8*(abs(p.x)>1.0)*(p.z<1.0))
    def paint(p,n,c):
        g=glow(p); 
        if g>.35: return mix(h("c03a08"),HOT,g),1.0
        k=ridge((p.x,p.y,p.z*.25),7,2); c=mix(tuple(x*.55 for x in c),tuple(x*1.35 for x in c),k*.5+.25+.3*n3(p,2,3)); m=max(0,n.z-.35)*1.6*(n3(p,2.4,9)>-.1)*(p.z>1.2)
        return mix(c,h("4d6b24"),m),(.7 if m>.5 else 0.0)
    b.melt(.036,4,lambda p,n:.055*max(0,ridge((p.x,p.y,p.z*.22),6,2))**2*(abs(p.x)<1.05 or p.z>1)+.03*n3(p,4,5)-.05*glow(p)-.02,paint)
    b.on="head"
    for s in (1,-1): b.blob((s*.15,-.835,2.0),.062,h("ffd35a"),1,(1.25,.7,.7)); b.tube([(s*.26,-.86,1.76),(s*.36,-1.06,1.82),(s*.34,-1.10,2.12)],[.075,.06,.008],h("d9c9a0"),.35,10)
    b.on="jaw"
    teeth(b,[((x*.075,-.945+abs(x)*.012,1.80),(0,-.15,1)) for x in range(-2,3)],.11,.036,h("d9c9a0"))
    b.on="chest"; rr=random.Random(4)
    for x,z,r in ((0,2.42,.44),(-.5,2.25,.32),(.52,2.2,.34),(-.2,1.95,.36),(.32,1.75,.30),(-.45,1.65,.26)):
        p,n=b.out((x,.1,z-.2),(x*.25,.8,.55)); b.cap(p-n*.1,(n.x*.35,n.y*.25+.12,1),r,.0,h("c4541c"),h("e9c98d"),None,0,flat=.32,frill=5,seed=x*9)
    for s,x,z in ((1,.95,2.25),(-1,-.98,2.27)):
        for k in range(3): b.tube([(x+k*.1*s-.1*s,.05+.1*k,z-.08),(x+s*(.08+.12*k),.08+.12*k,z+.28-.05*k),(x+s*(.24+.14*k),.02+.1*k,z+.5-.09*k)],[.085,.055,.006],h("6d5a45"),0,7)
    b.save("brute")

def matron():   # a queen of toadstools: a gown of gills, a veil, a great frilled hat and long quiet arms
    b=Body([("pelvis",None,(0,.05,1.1),(0,.05,1.25),.35),("skirt","pelvis",(0,.05,1.0),(0,.05,.05),.75),("chest","pelvis",(0,0,1.6),(0,-.03,2.05),.30),("head","chest",(0,-.1,2.25),(0,-.12,2.5),.24),("hat","head",(0,-.1,2.55),(0,-.1,3),0),("orb","chest",(0,-1,1.72),(0,-1,1.8),0),("arm_l","chest",(0.32,-0.02,2.02),(0.7,-0.02,1.65),0.12),("arm_r","chest",(-0.32,-0.02,2.02),(-0.7,-0.02,1.65),0.12),("fore_l","arm_l",(0.72,-0.02,1.62),(0.72,-0.9,1.62),0.1),("fore_r","arm_r",(-0.72,-0.02,1.62),(-0.72,-0.9,1.62),0.1)]); SK=h("d9cfae"); GN=h("7d1f4d"); PINK=h("e85a9a"); GL=h("d6ff5a")
    b.limb([(0,.05,1.1),(0,0,1.6),(0,-.05,2.0),(0,-.08,2.25)],[.30,.24,.30,.12],SK); b.ball((0,-.12,2.42),.24,SK,(.95,.95,1.15))
    for s in (1,-1):
        b.ball((s*.32,-.02,2.02),.15,SK); b.limb([(s*.32,-.02,2.02),(s*.72,-.02,1.62),(s*.78,-.48,1.5),(s*.72,-.72,1.62)],[.12,.085,.07,.05],SK)
        for k in range(4): b.limb([(s*(.72+.03*(k-1.5)),-.72,1.62),(s*(.72+.10*(k-1.5)),-.90,1.66),(s*(.72+.13*(k-1.5)),-1.02,1.56)],[.04,.03,.014],SK,4)
    def paint(p,n,c):
        k=.5+.5*math.sin(math.atan2(p.y,p.x)*22); c=mix(c,h("a07a86"),.35*k*(p.z<2.2)); return mix(c,h("8a2f55"),max(0,min(1,(abs(p.x)-.55)*2.2))),0.0
    b.melt(.026,4,lambda p,n:.012*n3(p,9),paint)
    for i,(z,r,f,c) in enumerate(((1.62,.62,6,PINK),(1.3,.86,8,GN),(.86,1.10,10,h("5c1640")))):   # three tiers of a gown, gills under each hem
        w=lambda v,a,q,f=f,r=r,i=i:V((v.x*(1+.05*math.sin(a*f)*(q/r)**2),v.y*(1+.05*math.sin(a*f)*(q/r)**2),v.z+math.sin(a*f+1)*.055*(q/r)**2))
        M=Matrix.Translation((0,.05,z)); T=lambda co,no,r=r,c=c,f=f:mix(tuple(x*.7 for x in c),mix(c,h("ffc2d8"),.45),max(0,(V((co.x,co.y-.05)).length/r-.6)*2.2)+.15*math.sin(math.atan2(co.y-.05,co.x)*f*4))
        b.on=None; b.lathe([(.2,.18),(r*.45,.12),(r*.75,-.12),(r*.95,-.42),(r,-.56),(r*.96,-.57),(r*.7,-.3),(r*.35,-.02),(.2,.05)],M,c,.7,96,T,w); b.how[-1]=None
    b.lathe([(.86,.42),(.98,.12),(1.08,.02),(.6,.01)],Matrix.Translation((0,.05,0)),h("3d1030"),.7,72,None,lambda v,a,q:V((v.x*(1+.05*math.sin(a*11)),v.y*(1+.05*math.sin(a*11)),v.z))); b.how[-1]=None
    b.on="hat"
    b.cap((0,-.04,2.52),(0,-.10,1),.98,.10,h("b3204f"),h("f2c7a0"),None,11,h("ffe9c8"),.62,0,9,0,64)
    b.cap((.1,.1,3.1),(.25,.2,1),.30,.1,h("d63a6a"),h("f2c7a0"),h("e6d9b8"),4,h("ffe9c8"),.7)
    for k in range(26):   # a veil of glowing threads from the rim
        a=k*TAU/26
        if abs(math.sin(a)+1)<.16: continue
        x,y=math.cos(a)*.84,math.sin(a)*.84-.13; l=.5+.28*math.sin(k*2.7); b.tube([(x,y,2.58),(x*1.02,y*1.02,2.58-l*.5),(x*.98,y*.98,2.58-l)],[.009,.007,.005],h("ffd9e6"),.7,5); b.blob((x*.98,y*.98,2.56-l),.032,GL,1,sub=2)
    b.on="head"
    for s in (1,-1): b.blob((s*.09,-.335,2.44),.042,GL,1,(1.35,.5,.75),2)
    b.tube([(-.05,-.355,2.29),(0,-.365,2.275),(.05,-.355,2.29)],[.008,.014,.008],h("6a1c38"),.35,6)
    b.on="orb"; b.blob((0,-1.0,1.72),.17,GL,1); 
    for k in range(3): a=k*TAU/3; b.tube([(0,-1.0,1.72)]+[V((math.cos(a+t*.8)*.24,-1.0+math.sin(a+t*.8)*.24,1.62+t*.05)) for t in range(5)],[.02,.016,.004],PINK,.35,6)
    b.save("matron")

def bile():   # a toad as wide as a cart, her young ones glowing in sacs on her back
    b=Body([("pelvis",None,(0,.45,.8),(0,.6,.85),.85),("chest","pelvis",(0,.05,.85),(0,-.2,.85),.72),("head","chest",(0,-.3,1.12),(0,-.85,1.3),.52),("jaw","chest",(0,-.25,.8),(0,-1.0,.72),.42),("sacs","pelvis",(0,.3,1.5),(0,.3,1.7),0),("arm_l","chest",(0.75,-0.42,0.85),(1.08,-0.6,0.58),0.24),("arm_r","chest",(-0.75,-0.42,0.85),(-1.08,-0.6,0.58),0.24),("fore_l","arm_l",(1.1,-0.62,0.55),(1.02,-1.2,0.06),0.17),("fore_r","arm_r",(-1.1,-0.62,0.55),(-1.02,-1.2,0.06),0.17),("thigh_l","pelvis",(0.98,0.55,0.8),(1.25,0.2,0.45),0.36),("thigh_r","pelvis",(-0.98,0.55,0.8),(-1.25,0.2,0.45),0.36),("shin_l","thigh_l",(1.3,0.1,0.4),(1.3,-0.45,0.06),0.18),("shin_r","thigh_r",(-1.3,0.1,0.4),(-1.3,-0.45,0.06),0.18)]); SK=h("5f6b2a"); BL=h("c9b977"); DK=h("39431c"); GL=h("c8ff2e")
    b.ball((0,.25,.95),.95,SK,(1.12,1.1,.82)); b.ball((0,-.35,.72),.80,BL,(1.15,.9,.72)); b.ball((0,-.62,1.25),.58,SK,(1.35,.95,.62)); b.limb([(-.72,-.72,1.12),(0,-1.16,1.08),(.72,-.72,1.12)],[.16,.19,.16],SK,8); b.limb([(-.70,-.62,.88),(0,-1.06,.80),(.70,-.62,.88)],[.18,.24,.18],BL,8)
    for s in (1,-1):
        b.ball((s*.48,-.70,1.62),.21,SK); b.ball((s*.98,.55,.72),.46,SK,(.72,1.15,.95)); b.limb([(s*1.1,.75,.62),(s*1.32,.1,.42),(s*1.22,.35,.12),(s*1.3,-.2,.08)],[.26,.18,.14,.1],SK)
        b.limb([(s*.75,-.42,.85),(s*1.12,-.62,.55),(s*1.02,-.95,.10)],[.24,.17,.14],SK)
        for k in range(3): a=(k-1)*.5; b.limb([(s*1.02,-.95,.09),(s*1.02+math.sin(a)*.3,-.95-math.cos(a)*.32,.06)],[.085,.07],DK,3); b.limb([(s*1.3,-.2,.08),(s*1.3+math.sin(a)*.32,-.2-math.cos(a)*.34,.05)],[.08,.065],DK,3)
    def paint(p,n,c):
        sp=n3(p,3.2,4); c=mix(c,DK,(sp>.12)*.65*(n.z>-.1)*(p.z>.75)); wet=(p.y<-.95 and .93<p.z<1.03 and abs(p.x)<.85); return (h("4d1420") if wet else mix(tuple(x*.7 for x in c),tuple(x*1.25 for x in c),.5+n3(p,5,2))),.35
    b.melt(.034,5,lambda p,n:.05*max(0,n3(p,6.5,1)-.12)*(p.z>.8)+.012*n3(p,14)-.05*(p.y<-.9 and .945<p.z<1.015 and abs(p.x)<.8),paint)
    b.on="head"
    for s in (1,-1): b.blob((s*.50,-.83,1.68),.145,h("ffb52a"),.35); b.blob((s*.505,-.965,1.69),.055,h("100a06"),.35,(1.5,.35,.75),2); b.tube([(s*.31,-.86,1.76),(s*.5,-.93,1.83),(s*.68,-.80,1.76)],[.04,.06,.04],SK,.35,8)
    b.on="sacs"
    for i,(x,y,r) in enumerate(((0,.35,.36),(-.46,.2,.27),(.48,.24,.29),(.2,.85,.27),(-.27,.82,.30),(.0,-.12,.2),(-.72,.6,.21),(.74,.66,.22),(-.25,-.02,.14),(.3,-.05,.15))):
        p,n=b.out((x,y,.9),(x*.35,(y-.2)*.35,1)); c=p+n*r*.45; b.blob(c,r,mix(GL,h("7fae1a"),.25),1); 
        for k in range(6): a=k*TAU/6; u=n.orthogonal().normalized(); w=n.cross(u); d=u*math.cos(a)+w*math.sin(a); b.tube([c+d*r*.98-n*r*.62,c+d*r*.98+n*r*.12,c+d*r*.62+n*r*.80],[.035*r/.3,.022*r/.3,.006],DK,.35,6)
        b.blob(c+V((.02,-.03,.02)),r*.45,h("3d5a10"),0); b.lathe([(r*.72,-.02),(r*1.12,.03),(r*.98,.12)],Matrix.Translation(p-n*.03)@V((0,0,1)).rotation_difference(n).to_matrix().to_4x4(),SK,.35,20)
    b.on="head"
    for x,l in ((-.42,.26),(-.18,.4),(.12,.3),(.38,.46)): y=-1.17+abs(x)*.42; b.tube([(x,y,.95),(x,y-.03,.95-l*.5),(x,y-.02,.95-l)],[.03,.014,.026],GL,1,7)
    b.save("bile")

def maw():   # a worm of the deep: four jaws that open like a flower, ring within ring of teeth
    b=Body([("pelvis",None,(0,1.3,-.1),(0,1.12,.5),.7),("s1","pelvis",(0,1.1,.6),(0,.85,1.15),.7),("s2","s1",(0,.8,1.25),(0,.5,1.7),.65),("s3","s2",(0,.42,1.8),(0,0,2.15),.6),("head","s3",(0,-.1,2.2),(0,-.65,2.18),.6),("p0","head",(0,-.75,2.2),(0,-1,2.2),0),("p1","head",(0,-.75,2.2),(0,-1,2.2),0),("p2","head",(0,-.75,2.2),(0,-1,2.2),0),("p3","head",(0,-.75,2.2),(0,-1,2.2),0),("hole",None,(0,1.3,0),(0,1.3,.1),0)]); SK=h("6b3b2c"); PL=h("4d3a33"); FL=h("c23a35"); BO=h("eadcb4"); GL=h("ff9a2a")
    path=[(0,1.3,-.3),(0,1.05,.7),(0,.55,1.65),(0,-.1,2.2),(0,-.72,2.18)]; q=curve(path,26); b.limb(path,[.80,.74,.66,.58,.50],SK,26)
    b.melt(.04,4,lambda p,n:.012*n3(p,9),lambda p,n,c:(mix(c,h("c98a5e"),max(0,-n.z*.8-n.y*.5)*.9+.2*n3(p,4)),.35))
    def ring(i,r0): return q[i],(q[min(i+1,26)]-q[max(i-1,0)]).normalized(),r0
    for i in range(1,25,2):   # armour rings
        p,d,_=ring(i,0); r=lerp(.86,.55,i/26); M=Matrix.Translation(p)@V((0,0,1)).rotation_difference(d).to_matrix().to_4x4()
        b.lathe([(r*.86,-.05),(r*1.10,-.06),(r*1.13,.0),(r*1.02,.10),(r*.88,.16)],M,PL,.35,40,lambda co,no:mix(tuple(x*.8 for x in PL),h("9a7a62"),.35+n3(co,6)),lambda v,a,z:v*(1+.05*math.sin(a*5+i)))
        for k in range(5):
            a=math.pi*(.15+.7*k/4); u=M.to_3x3()@V((math.cos(a),0,0))+M.to_3x3()@V((0,math.sin(a)*(1 if (M.to_3x3()@V((0,1,0))).z>0 else -1),0)); c=p+u*r*1.05; b.tube([c,c+u*.13-d*.07,c+u*.2-d*.2],[.06,.04,.005],BO if k%2 else PL,.35,7,5)
    p=q[26]; d=(q[26]-q[25]).normalized(); X=d.cross(V((0,0,1))).normalized(); Y=X.cross(d); 
    for k in range(4):   # petals
        a=k*TAU/4+TAU/8; o=X*math.cos(a)+Y*math.sin(a); s=d.cross(o); bm=bmesh.new(); bi=bmesh.new(); G=[];H=[]; N,M_=16,12
        for i in range(N+1):
            t=i/N; c=p+o*(.30+.62*math.sin(t*1.45))+d*(-.05+.95*t-.35*t*t); wd=.47*math.sin(math.pi*min(1,.30+.70*t))**.7*(1-t**5); nn=(o*math.cos(t*1.3)-d*math.sin(t*1.3)); 
            G.append([bm.verts.new(c+s*wd*(2*j/M_-1)+nn*(.09*(1-(2*j/M_-1)**2))) for j in range(M_+1)]); H.append([bi.verts.new(c+s*wd*(2*j/M_-1)*.99-nn*(.035+.045*(1-(2*j/M_-1)**2)*(1+.35*math.sin(t*22)))) for j in range(M_+1)])
        for g,m in ((G,bm),(H,bi)):
            for i in range(N):
                for j in range(M_): m.faces.new((g[i][j],g[i+1][j],g[i+1][j+1],g[i][j+1]))
        bm.normal_update(); bi.normal_update()
        if sum(f.normal.dot(o) for f in bm.faces)<0: bmesh.ops.reverse_faces(bm,faces=bm.faces)
        if sum(f.normal.dot(-o+d*.4) for f in bi.faces)<0: bmesh.ops.reverse_faces(bi,faces=bi.faces)
        pts=[]
        for e in (0,M_):
            for i in range(3,N,2): pts.append((G[i][e].co.copy(),(d*.55-o*.55+s*(.35 if e else -.35))))
        pts.append((G[N][M_//2].co.copy(),d*.7-o*.5))
        mid=[H[i][M_//2].co.copy() for i in range(2,N,2)]
        b.on="p%d"%k; b.add(bm,SK,.35,lambda co,no:mix(SK,h("3a2018"),.4+n3(co,5))); b.add(bi,FL,.35,lambda co,no:mix(FL,h("ff7a5a"),.35+n3(co,7)))
        teeth(b,pts,.20,.038,BO,seed=k); teeth(b,[(m,(d*.6-o)) for m in mid],.09,.025,BO,seed=k+9)
        b.blob(p+o*.60-d*.12,.07,GL,1)
    b.on="head"
    for j,(r,z) in enumerate(((.40,.02),(.29,-.16),(.19,-.32))):
        teeth(b,[(p+(X*math.cos(a)+Y*math.sin(a))*r+d*z,(-(X*math.cos(a)+Y*math.sin(a))+d*.55)) for a in [i*TAU/(16-j*3) for i in range(16-j*3)]],.17-.02*j,.036,BO,seed=j)
    M=Matrix.Translation(p)@V((0,0,1)).rotation_difference(d).to_matrix().to_4x4(); b.lathe([(.47,.0),(.42,.03),(.36,-.08),(.24,-.24),(.13,-.42)],M,FL,.35,40,lambda co,no:mix(h("5a0f14"),FL,((co-p).dot(d)+.3)*2.5)); b.blob(p-d*.42,.17,GL,1)
    b.on="hole"; rr=random.Random(3)
    for k in range(34): a=k*2.4; r=rr.uniform(.85,1.35); s=rr.uniform(.12,.30); b.blob((math.cos(a)*r,1.3+math.sin(a)*r*.9,.02),s,mix(h("4a3728"),h("6e5a48"),rr.random()),0,(1,rr.uniform(.7,1.1),rr.uniform(.6,1.1)),1)
    b.save("maw")

def prophet():   # tall, floating, faceless: a hood that is a pale cap, robes that end in roots, a ring of bone behind
    b=Body([("pelvis",None,(0,0,1.3),(0,0,1.5),.4),("skirt","pelvis",(0,.05,1.0),(0,.15,.1),.6),("chest","pelvis",(0,0,1.9),(0,0,2.3),.36),("head","chest",(0,0,2.55),(0,-.03,2.95),.26),("halo","chest",(0,.42,2.62),(0,.42,2.7),0),("arm_l","chest",(0.3,-0.02,2.32),(0.62,-0.09,2),0.2),("arm_r","chest",(-0.3,-0.02,2.32),(-0.62,-0.09,2),0.2),("fore_l","arm_l",(0.66,-0.1,1.98),(0.95,-0.6,2),0.22),("fore_r","arm_r",(-0.66,-0.1,1.98),(-0.95,-0.6,2),0.22)]); RB=h("9c8cc4"); DK=h("2f2352"); PU=h("6a3fb8"); GL=h("b48cff"); BO=h("e2c98a"); GO=h("d9a441"); TE=h("3f8f94"); rr=random.Random(5)
    w=lambda f,k,z0:lambda v,a,q:V((v.x*(1+k*math.sin(a*f)*max(0,min(1,(z0-v.z)/1.4))),v.y*(1+k*math.sin(a*f)*max(0,min(1,(z0-v.z)/1.4)))+.25*max(0,(1.6-v.z))**1.5*.3,v.z))
    F=lambda c0,c1:lambda co,no:mix(c0,c1,(2.2-co.z)*.55+.22*math.sin(math.atan2(co.y,co.x)*9)+.2*n3(co,3))
    b.lathe([(.12,2.72),(.27,2.55),(.36,2.25),(.33,1.9),(.42,1.45),(.55,1.0),(.66,.62),(.60,.60),(.45,.95),(.2,1.3)],Matrix(),RB,.7,72,lambda co,no:(GO if abs(co.z-.69-.02*math.sin(math.atan2(co.y,co.x)*9))<.035 or abs(co.z-1.50)<.028 else (TE if .73<co.z<.86 or abs(co.z-1.58)<.05 else F(h("bcaedb"),h("6f5aa8"))(co,no))),w(9,.12,1.9)); b.how[-1]=None
    for s in (1,-1): b.tube([(s*.09,-.31,2.42),(s*.11,-.37,2.0),(s*.10,-.43,1.5),(s*.13,-.60,.80)],[.05,.055,.05,.06],PU,.7,8,sq=.35); b.how[-1]=None; b.tube([(s*.145,-.31,2.42),(s*.165,-.365,2.0),(s*.15,-.43,1.5),(s*.19,-.59,.80)],[.012,.014,.012,.014],GO,.35,6); b.how[-1]=None
    b.blob((0,-.40,1.98),.075,GL,1,(1,.5,1.3),2); b.lathe([(.36,-.03),(.42,0),(.36,.03)],Matrix.Translation((0,0,1.93)),GO,.35,40)
    b.lathe([(.30,1.98),(.40,1.5),(.50,1.05),(.52,.35),(.44,.34),(.3,.9)],Matrix.Translation((0,.02,0)),DK,.7,60,F(DK,h("1c1330")),w(7,.18,1.8)); b.how[-1]=None
    for k in range(9): a=k*TAU/9+.2; x,y=math.cos(a)*.34,math.sin(a)*.34+.12; b.tube([(x,y,.75),(x*1.25,y*1.2+.05,.35),(x*.9+.1*math.sin(k),y+.18,.08),(x*1.3,y+.35,.12)],[.05,.04,.025,.004],mix(DK,h("8a74b8"),.4),0,7)
    for s in (1,-1):   # wide sleeves, long thin hands held open
        A=[V((s*.30,-.02,2.32)),V((s*.66,-.10,1.98)),V((s*.92,-.42,1.98))]; q=curve(A,16); bm=bmesh.new(); rg=[]
        for i,p in enumerate(q):
            t=i/16; d=(q[min(i+1,16)]-q[max(i-1,0)]).normalized(); x=d.cross(V((0,0,1))).normalized(); y=x.cross(d); r=.13+.10*t; rg.append([bm.verts.new(p+x*math.cos(j*TAU/28)*r+y*math.sin(j*TAU/28)*r*(1+ (2.6*t**2 if math.sin(j*TAU/28)*y.z<0 else 0))) for j in range(28)])
        for P,Q in zip(rg,rg[1:]):
            for j in range(28): bm.faces.new((P[j],P[(j+1)%28],Q[(j+1)%28],Q[j]))
        bmesh.ops.recalc_face_normals(bm,faces=bm.faces); b.add(bm,RB,.7,lambda co,no:mix(h("b8a9d9"),h("5c429c"),(abs(co.x)-.50)*1.9+.25*n3(co,5))); b.how[-1]=None; b.tube([v.co.copy() for v in rg[16]]+[rg[16][0].co.copy()],[.022,.022],GO,.35,6,56); bl=bmesh.new()
        c=q[16]; dd=(q[16]-q[14]).normalized(); vs=[bl.verts.new(v.co-dd*.05) for v in []]; bl.free()
        b.blob(c-dd*.10-V((0,0,.14)),.17,h("150c26"),0,(1,.7,1.5),2)
        b.tube([c-dd*.1,c+dd*.16],[.05,.04],BO,.35,9)
        for k in range(4): e=dd*.32+V((s*(k-1.5)*.075,0,.10+.03*k)); g=c+dd*.16; b.tube([g,g+e*.55+V((0,0,.05)),g+e],[.026,.019,.004],BO,.35,7)
        b.blob(c+dd*.42+V((0,0,.24)),.085,GL,1); b.tube([c+dd*.42+V((0,0,.34)),c+dd*.40+V((.02,0,.46)),c+dd*.42+V((0,0,.6))],[.045,.025,.002],GL,1,7)
    b.on="head"; b.lathe([(.18,2.60),(.27,2.72),(.275,2.92),(.22,3.05)],Matrix.Translation((0,-.04,0)),h("120a20"),0,32)   # the dark under the hood, and one light in it
    b.blob((0,-.285,2.84),.066,h("e9d8ff"),1,(.55,.6,1.7)); 
    for s in (1,-1): b.blob((s*.12,-.275,2.80),.026,GL,1,(.7,.6,1.4),2)
    b.on="head"; b.cap((0,-.02,2.90),(0,-.16,1),.62,.02,h("9c86d0"),h("a07fe0"),None,12,h("e9dcb8"),1.05,0,7,1,56); b.lathe([(.62,.0),(.665,.02),(.655,.06),(.61,.07)],Matrix.Translation((0,-.02,2.90))@V((0,0,1)).rotation_difference(V((0,-.16,1))).to_matrix().to_4x4(),GO,.35,56)
    b.on="halo"
    for k in range(11): a=math.pi*(-.18+1.36*k/10); r=.98; c=V((math.cos(a)*r,.42,2.62+math.sin(a)*r)); o=V((math.cos(a),0,math.sin(a))); b.tube([c-o*.10,c+o*.16,c+o*(.36+.16*(k==5)+.06*(k%2))],[.05,.05,.004],BO,.35,8); b.blob(c-o*.13,.038,GL,1,sub=2)
    b.tube([V((math.cos(math.pi*(-.24+1.48*i/12))*.94,.42,2.62+math.sin(math.pi*(-.24+1.48*i/12))*.94)) for i in range(13)],[.012,.045,.052,.045,.012],BO,.35,10,60)
    b.on="skirt"
    for k in range(6): a=k*TAU/6+.5; b.blob((math.cos(a)*.8,math.sin(a)*.8+.1,.25+.1*(k%3)),.028,GL,1,sub=2)
    b.save("prophet")

A=dict(brute=brute,matron=matron,bile=bile,maw=maw,prophet=prophet)
for k in (sys.argv[sys.argv.index("--")+1:] or A): bpy.ops.wm.read_factory_settings(use_empty=True); A[k]()
