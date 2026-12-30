// Run after sculpt.mjs. Build closed, full-sphere meshes for 34–54 px thumbnails.
// The display, calipers and opening stages keep the original Pit meshes.
import fs from 'node:fs'
import assert from 'node:assert/strict'

const model=name=>new URL('../assets/Models/'+name+'.mdl',import.meta.url)
const W=60,H=37,N=(W+1)*(H+1)
const indices=[]
for(let j=0;j<H;j++) for(let i=0;i<W;i++){
    const a=j*(W+1)+i,b=a+W+1
    if(j>0) indices.push(a,b,a+1)
    if(j<H-1) indices.push(a+1,b,b+1)
}
const kernel=[1,4,6,4,1]
function build(name){
    const src=fs.readFileSync(model(name))
    const count=src.readUInt32LE(8),ib=24+32*count
    assert(src.toString('ascii',0,4)==='UMDL' && src.readUInt32LE(4)===1 && src.readUInt32LE(12)===11,
        name+' requires a single position/normal/UV buffer')
    const ni=src.readUInt32LE(ib+4),tail=ib+12+2*ni
    assert(src.readUInt32LE(ib+8)===2 && tail+80===src.length && src.readUInt32LE(tail+32)===ni,
        name+' unexpected index buffer or geometry layout')
    const v=Array.from({length:count},(_,i)=>Array.from({length:8},(_,k)=>src.readFloatLE(24+i*32+k*4)))
    const stride=v.findIndex(p=>Math.hypot(p[0]-v[0][0],p[1]-v[0][1],p[2]-v[0][2])>1e-6)
    const w=stride-1,h=count/stride-1
    assert(w>=W && h>=H && Number.isInteger(h) && ni===6*w*(h-1),name+' invalid longitude grid')
    const sample=(i,j)=>v[Math.max(0,Math.min(h,j))*stride+(i+w)%w]
    function filter(i,j){
        const p=sample(i,j)
        if(j===0 || j===h) return sample(0,j)
        const out=[0,0,0,0,0,0,p[6],p[7]]
        let sum=0
        // Wrap longitude and keep the centre's exact atlas address.
        for(let y=-2;y<=2;y++) for(let x=-2;x<=2;x++){
            const q=sample(i+x,j+y)
            const weight=kernel[x+2]*kernel[y+2]
            for(let k=0;k<6;k++) out[k]+=weight*q[k]
            sum+=weight
        }
        for(let k=0;k<6;k++){
            const centre=k<3 ? .48 : .13
            out[k]=centre*p[k]+(1-centre)*out[k]/sum
        }
        const len=Math.hypot(out[3],out[4],out[5])
        assert(len>1e-6,name+' cancelling normals at '+i+','+j)
        for(let k=3;k<6;k++) out[k]/=len
        return out
    }
    const destIB=24+32*N,destTail=destIB+12+2*indices.length
    const dst=Buffer.alloc(destTail+80)
    src.copy(dst,0,0,24)
    dst.writeUInt32LE(N,8)
    for(let j=0;j<=H;j++) for(let i=0;i<=W;i++){
        const point=filter(Math.round(i*w/W),Math.round(j*h/H))
        const offset=24+32*(j*(W+1)+i)
        for(let k=0;k<8;k++) dst.writeFloatLE(point[k],offset+4*k)
    }
    // Preserve the sculptor's geometry flags and conservative animation bounds.
    src.copy(dst,destIB,ib,ib+12)
    dst.writeUInt32LE(indices.length,destIB+4)
    indices.forEach((id,k)=>dst.writeUInt16LE(id,destIB+12+2*k))
    src.copy(dst,destTail,tail)
    dst.writeUInt32LE(indices.length,destTail+32)
    fs.writeFileSync(model('Drawer'+name),dst)
    console.log('Drawer'+name,ni/3,'->',indices.length/3,'triangles,',dst.length,'bytes')
}
for(let i=1;i<=11;i++) build('Pit'+i)
