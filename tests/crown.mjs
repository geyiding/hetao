// Check the actual UMDL meshes on disk. At the end of the fresh cut the flesh
// must run into the solid nut, even at the narrowest and widest belly settings.
import fs from 'node:fs'
import assert from 'node:assert/strict'
import {inflateSync} from 'node:zlib'
const atlas=fs.readFileSync(new URL('../assets/Textures/ShellRelief.png',import.meta.url))
assert.equal(atlas.readUInt32BE(16),960)
assert.equal(atlas.readUInt32BE(20),1639)
// The sculptor emits a single unfiltered IDAT chunk.
const surface=inflateSync(atlas.subarray(41,-16))
assert.equal(surface.length,3841*1639)
function read(name) {
    const b=fs.readFileSync(new URL('../assets/Models/'+name+'.mdl',import.meta.url))
    assert.equal(b.toString('ascii',0,4),'UMDL')
    const n=b.readUInt32LE(8), start=24
    const pos=Array.from({length:n},(_,i)=>[0,4,8].map(k=>b.readFloatLE(start+32*i+k)))
    const p=start+32*n
    const idx=Array.from({length:b.readUInt32LE(p+4)},(_,i)=>b.readUInt16LE(p+12+i*2))
    const uv=Array.from({length:n},(_,i)=>[b.readFloatLE(start+32*i+24),b.readFloatLE(start+32*i+28)])
    return {pos,idx,uv}
}
const {sin,cos,min,max,floor,exp,hypot}=Math
function smooth(a,b,v){
    const x=min(1,max(0,(v-a)/(b-a)))
    return x*x*(3-2*x)
}
// Mirror Fruit.shader's displacement at the cut, including per-shell axes,
// restrained tip and shoulder changes, and the distance-to-suture mask.
function cutVertex(p,uv,box,id,pattern,mm,model,width){
    const [xl,xh,yl,yh,zl,zh]=box
    const col=Math.round(uv[0]*480)%240,row=Math.round(uv[1]*148)
    const base=3841*(149*(model-1)+row)+1+4*col
    const seam=surface[base]/255
    const scale=pattern===1?1:1+(surface[base+960*(pattern-1)]-128)/(480*hypot(...p))
    const span=Math.max(.01,hypot(p[0],p[2]))
    if(width>1)width=-.38*p[2]/span
    const spread=width*(uv[0]<.5?1:-1)*seam*.5*(1-smooth(.24,.80,seam))*smooth(.22,.56,span)/span
    p=[p[0]*scale-p[2]*spread,p[1]*scale,p[2]*scale+p[0]*spread]
    const variant=(id+1)%(model<=6?4:2),seed=id*.001
    const x=variant%2?xl+xh-p[0]:p[0],y=p[1],z=variant>=2?zl+zh-p[2]:p[2]
    const twist=.065*sin(seed+y*5.8)*sin(3*x)
    const body=1+.032*sin(seed*5+x*6)*cos(6*y)+twist*.36
    const side=smooth(.18,.62,seam)*(1-smooth(.65,.96,Math.abs(y)))
    const drift=side*.042*sin(4.8*y+seed*.97+3.4*z)
    let X=(x-z*drift)*body,Z=(z+x*drift)*body
    let Y=y+.057*side*sin(6.2*x+seed*.74+5.4*z)+.023*sin(4*X+seed)*sin(Z*8)
    const h=y/yh,shoulder=smooth(.12,.72,h),tip=1+floor(id/10)%3
    const lean=(id%10<3?2:id%10<7?1:0)*.071
    X+=lean*shoulder
    Y+=(2-tip)*.085*exp(-(x*x+z*z)*17)*shoulder-lean*x*smooth(.08,.48,h)
    X*=1+(tip-2)*.09*shoulder
    Z*=1+(tip-2)*.09*shoulder
    const limit=(a,b,l,r)=>min(r,max(l,a+(b-a)*smooth(.001,.17,min(a-l,r-a))))
    return [limit(x,X,xl,xh)*.714,limit(y,Y,yl,yh)*.89/(pile[model-1]+.059),limit(z,Z,zl,zh)*.714*mm*1.045]
}
const cap=read('Crown').pos
const ring=[]
for(let i=0;i<6;i++){
    const skin=read('Peel'+i).pos
    const lip=81*33
    for(let j=0;j<=32;j++){
        assert.deepEqual(skin[80*33+j],skin[lip+j])
        assert.deepEqual(skin[lip+j],cap[i*32+j])
        if(j<32)ring.push(skin[lip+16*33+j])
    }
}
let minimum=Infinity, checks=0
const pile=[.91,.84,1.02,.96,.94,1.02,.95,.95,.95,.95,.95]
for(let i=1;i<=11;i++){
    const mesh=read('Pit'+i)
    const bounds=[0,1,2].flatMap(k=>{
        const v=mesh.pos.map(p=>p[k])
        return [min(...v),max(...v)]
    })
    for(const breadth of [.90,1.005]) for(const [pattern,id] of [[1,123],[2,12712],[3,42833],[4,97162]]) for(const width of [-.34,0,.36,2]){
        const points=mesh.pos.map((p,j)=>cutVertex(p,mesh.uv[j],bounds,id,pattern,breadth,i,width))
        const height=ring.map(()=>-Infinity)
        for(let t=0;t<mesh.idx.length;t+=3){
            const a=points[mesh.idx[t]],b=points[mesh.idx[t+1]],c=points[mesh.idx[t+2]]
            if(Math.max(a[1],b[1],c[1])<.35)continue
            const u=b[0]-a[0],v=b[2]-a[2],w=c[0]-a[0],z=c[2]-a[2],area=u*z-v*w
            if(Math.abs(area)<1e-12)continue
            const xmin=Math.min(a[0],b[0],c[0]),xmax=Math.max(a[0],b[0],c[0])
            for(let j=0;j<ring.length;j++){
                if(ring[j][0]<xmin||ring[j][0]>xmax)continue
                const dx=ring[j][0]-a[0],dz=ring[j][2]-a[2]
                const s=(dx*z-dz*w)/area,r=(dz*u-dx*v)/area
                if(s>=0&&r>=0&&s+r<=1)height[j]=Math.max(height[j],a[1]*(1-r-s)+b[1]*s+c[1]*r)
            }
        }
        for(const [j,h] of height.entries()){
            const overlap=h-ring[j][1]
            assert.ok(overlap>.01,"disconnected lip at Pit"+i+" sector "+j)
            minimum=Math.min(minimum,overlap)
            checks++
        }
    }
}
console.log(checks+" crown contact samples passed; minimum penetration "+minimum.toFixed(4)+" model units")
