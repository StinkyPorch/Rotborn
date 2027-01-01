"""Old bone, as one tiling picture (2027-01-01) for shaders/bone.gdshader: textures/caverns/bone.png
r, g = which way the surface leans   b = how high   a = how clean (pores, cracks and grain are dark)
Run:  blender -b -P tools/blender/bone_skin.py"""
import os,numpy as np,bpy
N=1024; R=np.random.default_rng(4); f=np.fft.fftfreq(N)*N; FX,FY=np.meshgrid(f,f,indexing="xy")
def noise(lo,hi,ax=1.0,ay=1.0):   # only waves between these, longer one way with ax, ay
    k=np.hypot(FX*ax,FY*ay); m=np.exp(-((k-(lo+hi)/2)/((hi-lo)/2+1e-6))**2); x=np.real(np.fft.ifft2(np.fft.fft2(R.standard_normal((N,N)))*m)); return x/x.std()
def spots(n,r0,r1):   # round holes, wrapped round the edges
    h=np.zeros((N,N)); y,x=np.mgrid[0:N,0:N]
    for cx,cy,r in zip(R.random(n)*N,R.random(n)*N,r0+(r1-r0)*R.random(n)**3):
        m=int(r*2)+2; ix=(np.arange(int(cx)-m,int(cx)+m+1))%N; iy=(np.arange(int(cy)-m,int(cy)+m+1))%N
        dx=(ix-cx+N/2)%N-N/2; dy=((iy-cy+N/2)%N-N/2)/1.5; d=np.hypot(*np.meshgrid(dx,dy)); h[np.ix_(iy,ix)]=np.maximum(h[np.ix_(iy,ix)],np.clip(1.25-d/r,0,1)**.7)
    return h
ss=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
warp=noise(2,7)*9
def bend(a,k=1.0):
    y,x=np.mgrid[0:N,0:N]; return a[(y+(np.roll(warp,300,0)*k).astype(int))%N,(x+(warp*k).astype(int))%N]
grain=bend(noise(40,120,1,9)); fine=noise(120,260,1,3); lump=noise(3,12)
crk=bend(noise(3,11,1.3,.6),2); crack=np.clip(1-np.abs(crk)/.055,0,1)*ss(-.3,.6,noise(2,5)); hair=np.clip(1-np.abs(bend(noise(9,24,1.4,.5)))/.07,0,1)*ss(0,.9,noise(3,7))
dense=ss(-.2,1.1,noise(3,8)); pores=spots(2600,1.5,5)*(.35+.65*dense); pits=spots(70,7,17)
H=.20*lump+.12*grain+.05*fine-1.5*crack**.8-.55*hair-.8*pores-1.1*pits
dx=(np.roll(H,-1,1)-np.roll(H,1,1))*1.5; dy=(np.roll(H,-1,0)-np.roll(H,1,0))*1.5; l=np.sqrt(dx*dx+dy*dy+1)
clean=np.clip(.86+.05*grain+.03*fine+.05*lump-.75*crack-.35*hair-.42*pores-.34*pits,0,1)
px=np.stack([.5-.5*dx/l,.5-.5*dy/l,np.clip(.6+H*.18,0,1),clean],2).astype(np.float32)
i=bpy.data.images.new("bone",N,N,alpha=True); i.colorspace_settings.name="Non-Color"; i.alpha_mode="CHANNEL_PACKED"; i.pixels.foreach_set(px[::-1].ravel()); i.file_format="PNG"
i.filepath_raw=os.path.join(os.path.dirname(os.path.abspath(__file__)),"..","..","textures","caverns","bone.png"); i.save(); print("bone.png",px.mean((0,1)))
