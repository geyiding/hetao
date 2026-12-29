// Check the actual UMDL meshes on disk. At the end of the fresh cut the flesh
// must run into the solid nut, even at the narrowest and widest belly settings.
import fs from 'node:fs'
import assert from 'node:assert/strict'
function read(name) {
    const b=fs.readFileSync(new URL('../assets/Models/'+name+'.mdl',import.meta.url))
    assert.equal(b.toString('ascii',0,4),'UMDL')
    const n=b.readUInt32LE(8), start=24
    const pos=Array.from({length:n},(_,i)=>[0,4,8].map(k=>b.readFloatLE(start+32*i+k)))
    const p=start+32*n
    const idx=Array.from({length:b.readUInt32LE(p+4)},(_,i)=>b.readUInt16LE(p+12+i*2))
    return {pos,idx}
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
const pile=[.91,.84,1.02,.96,.94,1.02,.95,.95,.95]
for(let i=1;i<=9;i++){
    const mesh=read('Pit'+i)
    for(const breadth of [.90,1.005]) for(const [pattern,seed] of [[1,.12],[2,12.71],[3,42.83],[4,97.16]]){
        const points=mesh.pos.map(([x,y,z])=>{
            const twist=(.036+pattern*.017)*Math.sin(seed+y*(3.8+pattern))*Math.sin(3*x)
            const body=1+.032*Math.sin(seed*5+x*6)*Math.cos(6*y)+twist*.36
            return [x*body*.714,(y+.023*Math.sin(4*x*body+seed)*Math.sin(z*body*8))*.89/(pile[i-1]+.059),z*body*.714*breadth*1.045]
        })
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