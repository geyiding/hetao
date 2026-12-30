// Run with node tests/shells.mjs after sculpt.mjs and profiles.mjs.
// Read the exported shells, independently of the sculptor's grid resolution.
import fs from 'node:fs'
import assert from 'node:assert/strict'
import {inflateSync} from 'node:zlib'

const read=path=>fs.readFileSync(new URL('../'+path,import.meta.url))
const lua=read('scripts/Walnut/Profiles.lua').toString('utf8')
const profiles=Array.from(lua.matchAll(/bounds\s*=\s*\{([^}]+)\}/g),m=>m[1].split(',').map(Number))
assert.equal(profiles.length,11,'Expected a profile for each of Pit1..11')
const data=inflateSync(read('assets/Textures/ShellRelief.png').subarray(41,-16))
assert.equal(data.length,3841*149*11)

const sub=(a,b)=>[a[0]-b[0],a[1]-b[1],a[2]-b[2]]
const cross=(a,b)=>[a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]]
const dot=(a,b)=>a[0]*b[0]+a[1]*b[1]+a[2]*b[2]
const norm=v=>Math.sqrt(dot(v,v))
const seamEps=2e-6, normalEps=2e-4, maskEps=2e-5
const profileEps=5.01e-6 // profiles.mjs rounds to five decimal places

function inspect(name,profile,tolerance=profileEps){
    function fail(message){ throw new Error(name+' '+message) }
    const b=read('assets/Models/'+name+'.mdl')
    if(b.length<36 || b.toString('ascii',0,4)!=='UMDL' || b.readUInt32LE(4)!==1 ||
       b.readUInt32LE(12)!==11) fail('expected one UMDL position/normal/UV vertex buffer')
    const count=b.readUInt32LE(8), ib=24+count*32
    if(count<12 || ib+12>b.length || b.readUInt32LE(ib)!==1) fail('missing index buffer after '+count+' vertices')
    const size=b.readUInt32LE(ib+8), ni=b.readUInt32LE(ib+4), start=ib+12
    if(![2,4].includes(size) || ni<12 || ni%3 || start+size*ni>b.length)
        fail('invalid index buffer with '+ni+' indices of '+size+' bytes')
    const v=[],lo=Array(8).fill(Infinity),hi=Array(8).fill(-Infinity)
    for(let i=0;i<count;i++){
        const p=[]
        for(let k=0;k<8;k++){
            const x=b.readFloatLE(24+32*i+4*k)
            if(!Number.isFinite(x)) fail('nonfinite vertex '+i+' component '+k)
            if(k>=6 && (x<0 || x>1)) fail('vertex '+i+' UV.'+(k===6?'x':'y')+' outside [0,1] at '+x)
            p.push(x)
            lo[k]=Math.min(x,lo[k])
            hi[k]=Math.max(x,hi[k])
        }
        const n=p.slice(3,6)
        if(Math.abs(norm(n)-1)>normalEps) fail('vertex '+i+' normal length '+norm(n))
        if(dot(p,n)<-seamEps) fail('inward vertex normal at '+i+' projection '+dot(p,n))
        v.push(p)
    }
    if(hi[6]-lo[6]<1e-4) fail('constant relief address in UV.x')
    const span=[0,1,2].map(k=>hi[k]-lo[k])
    const scale=Math.max(...span)
    if(Math.min(...span)<1e-6) fail('collapsed bounds '+span)

    // Each pole is a row of coincident samples. Merge the two sides of the
    // longitude seam and the poles before testing each directed edge.
    const stride=v.findIndex(p=>norm(sub(p,v[0]))>seamEps)
    if(stride<4 || count%stride) fail('cannot infer ring width from pole row of '+stride+' vertices')
    const model=Number(name.split('Pit')[1])-1
    const deltas=[0,0,0,0,0,0]
    let samples=0
    for(let id=0;id<count;id++){
        const p=v[id],col=Math.round(p[6]*480)%240,row=Math.round(p[7]*148)
        const j=Math.floor(id/stride),i=id%stride
        const step=240/(stride-1)
        assert.equal(row,j*step)
        assert.equal(col,row===0||row===148?0:i*step%240)
        const ptr=(149*model+row)*3841+1+col*4
        const offset=[0,1,2,3].map(k=>k?data[ptr+960*k]-128:0)
        if(data[ptr]<40) assert(offset.every(x=>Math.abs(x)<=1),name+' changed its main seam')
        if(row<45 || row>98 || data[ptr]<110) continue
        let slot=0
        for(let a=0;a<4;a++)for(let b=a+1;b<4;b++) deltas[slot++]+=Math.abs(offset[a]-offset[b])
        samples++
    }
    assert(samples>0 && deltas.every(d=>d/samples>8),name+' insufficient change between grain profiles')
    function checkJoin(a,b){
        for(let k=0;k<8;k++){
            const tol=k<3?seamEps:k<6?normalEps:maskEps
            if(Math.abs(v[a][k]-v[b][k])>tol)
                fail('seam vertices '+a+'/'+b+' component '+k+' differs by '+Math.abs(v[a][k]-v[b][k]))
        }
    }
    const weld=[]
    for(let row=0;row<count;row+=stride){
        for(let col=0;col<stride;col++){
            const i=row+col
            const duplicate=!row || row===count-stride || col===stride-1
            if(duplicate && col) checkJoin(row,i)
            weld.push(duplicate?row:i)
        }
    }
    const edges=new Map()
    function edge(a,b,t){
        const key=Math.min(a,b)*count+Math.max(a,b)
        const previous=edges.get(key)
        const direction=a<b?1:-1
        if(previous===undefined) edges.set(key,direction*(t+1))
        else if(!previous) fail('non-manifold edge '+a+'/'+b+' at face '+t)
        else if(Math.sign(previous)===direction)
            fail('winding mismatch on edge '+a+'/'+b+' between faces '+(Math.abs(previous)-1)+' and '+t)
        else edges.set(key,0)
    }
    const index=k=>b.readUIntLE(start+size*k,size)
    let minProjection=Infinity
    for(let k=0;k<ni;k+=3){
        const i=index(k),j=index(k+1),l=index(k+2),t=k/3
        if(i>=count || j>=count || l>=count) fail('face '+t+' has indices '+[i,j,l]+' for '+count+' vertices')
        const a=v[i],ab=sub(v[j],a),ac=sub(v[l],a),n=cross(ab,ac)
        const area2=norm(n)
        if(area2<=1e-12*scale*scale) fail('degenerate face '+t+' at vertices '+[i,j,l]+' double area '+area2)
        // The sculptor parameterizes the shell radially. Allow nearly vertical
        // groove walls. A smooth vertex normal can disagree with a steep facet.
        const projection=dot(a,n)/area2
        if(projection< -seamEps) fail('inverted face '+t+' at vertices '+[i,j,l]+' projection '+projection)
        minProjection=Math.min(minProjection,projection)
        edge(weld[i],weld[j],t)
        edge(weld[j],weld[l],t)
        edge(weld[l],weld[i],t)
    }
    for(const [key,tag] of edges) if(tag)
        fail('open edge '+Math.floor(key/count)+'/'+(key%count)+' at face '+(Math.abs(tag)-1))
    const bounds=[lo[0],hi[0],lo[1],hi[1],lo[2],hi[2]]
    for(const [k,x] of bounds.entries()) if(!(Math.abs(x-profile[k])<=tolerance))
        fail('Profiles.lua bounds['+(k+1)+'] is '+profile[k]+', mesh gives '+x+' (run node devtools/profiles.mjs)')
    console.log(name,span.map(x=>x.toFixed(4)).join(' x '),count,'vertices',ni/3,'triangles',
        'min grain delta',(Math.min(...deltas)/samples/480).toFixed(4),'min projection',minProjection.toFixed(4))
    return {vertices:count,faces:ni/3}
}

let vertices=0,faces=0
for(const [i,profile] of profiles.entries()){
    const stats=inspect('Pit'+(i+1),profile)
    vertices+=stats.vertices
    faces+=stats.faces
}
console.log('PASS',profiles.length,'closed shells,',vertices,'vertices,',faces,'triangles')
// The grid displays the small pieces at a nominal radius of 27 logical pixels.
// Downsampling may cost one-and-a-half pixels at a silhouette extremum.
let small=0
for(const [i,profile] of profiles.entries()){
    const stats=inspect('DrawerPit'+(i+1),profile,1.5/27)
    assert(stats.faces<=6000,'Unexpectedly dense drawer model '+(i+1))
    small+=stats.faces
}
console.log('PASS',profiles.length,'closed drawer models,',small,'triangles')
