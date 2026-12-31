// Offline deterministic sculptor. Urho UMDL position/normal + a two-channel relief mask.
// The visible folds, side ridge, base, tip and peel cuts are actual surface geometry.
import fs from 'node:fs'
import {deflateSync,crc32} from 'node:zlib'
import {fileURLToPath} from 'node:url'
const dir=fileURLToPath(new URL('../assets/Models/', import.meta.url))
fs.mkdirSync(dir,{recursive:true})
const {sin,cos,sqrt,abs,pow,PI,min,max,floor,exp,hypot}=Math, TAU=PI*2
const sat=x=>min(1,max(0,x)), sq=x=>x*x, bell=x=>exp(-x*x)
const mix=(a,b,k)=>a+(b-a)*k
const smooth=x=>{x=sat(x);return x*x*(3-2*x)}
const sub=(a,b)=>[a[0]-b[0],a[1]-b[1],a[2]-b[2]]
const cross=(a,b)=>[a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]]
function unit(a){let d=hypot(...a)||1;return a.map(x=>x/d)}
function hash(x,y,z){
  let h=Math.imul(x,1619)^Math.imul(y,31337)^Math.imul(z,6971)
  h=Math.imul(h^(h>>>15),2246822519)
  h=Math.imul(h^(h>>>13),3266489917)
  return ((h^(h>>>16))>>>0)/2147483648-1
}
function noise(x,y,z){
  let i=floor(x), j=floor(y), k=floor(z)
  x-=i;y-=j;z-=k
  x=x*x*(3-2*x);y=y*y*(3-2*y);z=z*z*(3-2*z)
  const slice=l=>mix(mix(hash(i,j,l),hash(i+1,j,l),x),mix(hash(i,j+1,l),hash(i+1,j+1,l),x),y)
  return mix(slice(k),slice(k+1),z)
}
class Mesh {
  data=[]; tris=[]
  grid(w,h,fn,flip=false,shell=false){
    let base=this.data.length/8
    // Shell normals and visibility must use the final discrete surface. Reuse
    // identical samples on the back meridian instead of evaluating the noise twice.
    const grid=shell?roundFolds(Array.from({length:h+1},(_,j)=>Array.from({length:w},(_,i)=>fn(i/w,j/h))),w,h):null
    for(let j=0;j<=h;j++)for(let i=0;i<=w;i++){
      const u=i/w,v=j/h, p=shell?grid[j][i%w]:fn(u,v)
      // Sample the actual span of a shell facet. Infinitesimal normals on a
      // folded surface used to flip inside a single triangle, producing thorns
      // of light. Both copies of the meridian must share their tangents.
      const du=shell?1/w:.00017, dv=shell?1/h:.00017
      let a=shell?sub(grid[j][(i+1)%w],grid[j][(i+w-1)%w]):sub(fn(min(1,u+du),v),fn(max(0,u-du),v))
      let b=shell?sub(grid[min(h,j+1)][i%w],grid[max(0,j-1)][i%w]):sub(fn(u,min(1,v+dv)),fn(u,max(0,v-dv)))
      let n=unit(flip?cross(b,a):cross(a,b))
      if(shell&&(j===0||j===h))n=[0,j===0?-1:1,0]
      if(hypot(...n)<.01)n=unit(p.slice(0,3))
      const shade=shell?visibility(grid,w,h,i%w,j,p,n):p[3]
      this.data.push(...p.slice(0,3),...n,shade||0,p[4]||0)
      if(i<w&&j<h){
        let t=base+i+j*(w+1),f=t+w+1
        // Only one triangle spans each wedge at the two collapsed poles.
        if(!shell||j>0)this.tris.push(...(flip?[t,f,t+1]:[t,t+1,f]))
        if(!shell||j<h-1)this.tris.push(...(flip?[t+1,f,f+1]:[t+1,f+1,f]))
      }
    }
  }
  save(name){
    const nv=this.data.length/8, ni=this.tris.length
    if(nv>65535)throw Error('Too many vertices')
    let bytes=Buffer.alloc(512+nv*32+ni*2), off=4
    bytes.write('UMDL')
    const U=(...xs)=>xs.forEach(x=>{bytes.writeUInt32LE(x,off);off+=4})
    const F=(...xs)=>xs.forEach(x=>{bytes.writeFloatLE(x,off);off+=4})
    U(1,nv,11,0,0)
    this.data.forEach(x=>F(x))
    U(1,ni,2)
    this.tris.forEach(x=>{bytes.writeUInt16LE(x,off);off+=2})
    U(1,0,1);F(0);U(0,0,0,0,ni)
    U(0,0);F(-1.6,-1.6,-1.6,1.6,1.6,1.6,0,0,0)
    const output=dir+name+'.mdl'
    fs.writeFileSync(output+'.tmp',bytes.subarray(0,off))
    fs.renameSync(output+'.tmp',output)
  }
}
// Round the tips of narrow folds like the rolled edges in a natural shell.
// Filter only radial relief, so the deep troughs, side seam and tip keep
// their positions. Longitude wraps at the seam, the poles stay welded.
function roundFolds(grid,w,h){
  const lens=grid.map(row=>row.map(p=>sqrt(p[0]**2+p[1]**2+p[2]**2)))
  for(let j=1;j<h;j++)for(let i=0;i<w;i++){
    const p=grid[j][i], l=(i+w-1)%w, r=(i+1)%w
    const m=lens[j],a=lens[j-1],b=lens[j+1]
    const avg=(2*(m[l]+m[r]+a[i]+b[i])+a[l]+a[r]+b[l]+b[r])/12
    const change=avg-m[i]
    const weight=mix(.15,.62,smooth((p[4]-.21)/.17))*(change>0?.57:1)
    const factor=1+max(-.035,min(.016,weight*change))/m[i]
    p[0]*=factor;p[1]*=factor;p[2]*=factor
  }
  return grid
}
// Bake local horizon occlusion into the first vertex channel. A fork under
// a lip receives less light than an equally coloured exposed crest. The broad
// horizon term keeps deep wells dark even if a wall normal faces the lamp.
const directions=[[1,0],[-1,0],[0,1],[0,-1],[1,1],[1,-1],[-1,1],[-1,-1],[2,1],[2,-1],[-2,1],[-2,-1],[1,2],[1,-2],[-1,2],[-1,-2]]
const steps=[1,2,3,5,8,13]
function visibility(grid,w,h,i,j,p,n){
  if(j===0||j===h) return p[3]
  const inv=1/sqrt(p[0]**2+p[1]**2+p[2]**2)
  const rx=p[0]*inv,ry=p[1]*inv,rz=p[2]*inv
  let shade=0
  for(const [u,v] of directions){
    let horizon=0,well=0
    for(const k of steps){
      const b=j+k*v
      if(b<0||b>h)break
      const other=grid[b][(w+i+k*u)%w]
      const x=other[0]-p[0],y=other[1]-p[1],z=other[2]-p[2]
      const d=sqrt(x*x+y*y+z*z)+1e-7
      const strength=1/(d*(1+3.8*d*d))
      horizon=max(horizon,(x*n[0]+y*n[1]+z*n[2])*strength)
      well=max(well,(x*rx+y*ry+z*rz)*strength)
    }
    shade+=.63*horizon+.37*well
  }
  return sat(.66*p[3]+.34-1.04*shade/directions.length)
}
// Longitude zero points toward the player. The latitudinal curve controls shoulders and the flat base.
function walnut(pattern,seed,ribs,grain,pile,shortRib=false,uneven=false){
  return (u,v)=>{
    let a=u*TAU, t=(v-.5)*PI, y=sin(t), r=max(0,cos(t)), x=sin(a)*r, z=-cos(a)*r
    let n=(freq,j=0)=>noise(x*freq+seed+j,y*freq*1.07+seed*.3,z*freq+j)
    let wav=n(2.1), broad=n(3.9,13), fine=n(10.3,4)
    let seam=a+.018*wav+.009*broad+.014*sin(y*6+seed)
    if(uneven) seam+=.47*sin(a)+.13*sin(2*a+.5)
    let dist=abs(sin(seam*ribs*.5))*r*2/ribs
    let flankSign=sin(seam*ribs)
    if(shortRib){
      // Match the three-rib crown exactly. Two ridges continue down the cheeks,
      // the one facing the player fades a little above the equator.
      const q=sat((.71-y)/.82), spread=2*PI/3-q*q*(3-2*q)*PI/6
      const flank=min(abs(sin((seam-spread)/2)),abs(sin((seam+spread)/2)))*2*r
      const short=abs(sin(seam/2))*2*r+.24*sat((.38-y)/.48)**2
      dist=mix(dist,min(flank,short),sat((.74-y)/.16))
      if(y<.74 && flank<short) flankSign=sin(seam-(sin(seam)>0?spread:-spread))
    }
    // Branching growth bands climb from the flanks towards the sutures.
    // Combining phases before taking their crest lets two bands merge or
    // end in a blind fold. Shorter rills follow their parent instead of
    // distributing sharp ridges uniformly across the fruit.
    const curl=n(5.6,9), growth=n(3.2,1.7), knots=n(6.9,20)
    const ripple=n(13.4,41.3), fleck=n(21.1,2.7)
    const lon=a*Math.round(6+grain*.48)+1.11*wav+.66*broad+.79*sin(y*6+seed)
    const drift=2.06*growth+1.14*curl+.53*fine+.237*ripple
    const lat=t*(grain*1.45+8.4)+.19*seed+drift
    const runner=lon+1.43*sin(t*5.3+.71*seed+growth)+.80*curl+.26*ripple
    const root=sin(runner)+.79*sin(lat*.85+.65*knots)+.61*broad
    const crosscut=lat+.88*sin(lon+1.8*growth)+.65*knots+1.9*dist
    const split=sin(crosscut)+.60*sin(crosscut*.57+runner+1.6*broad)+.41*knots
    const lamina=bell(split/(.46+.12*broad))
    const liplet=bell((abs(split)-.55)/.31)
    const trench=bell(root/(.44+.13*curl))
    const cavity=.48*knots+.66*n(9.6,15.7)+.14*fine
    const pocket=smooth((-.24-cavity)/.50)
    const branch=bell((sin(crosscut*1.86+.67*root+.64*curl)+.36*fine)/.49)
    const stria=branch*(.30+.70*smooth(.53+knots+growth*.46))
    const fold=1-trench
    // Fibrous sub-ridges run in small parallel families on the flat crowns
    // of the folds. Break them off at the open ends of deep pockets.
    const flutes=sin(crosscut*3.44+runner+1.8*curl+.74*ripple)
    const flute=bell((flutes+.38*fine+.21*fleck)/.48)*(1.-pocket)*(.52+.48*fold)
    const wood=.009*ripple+.010*fine+.004*fleck
    const relief=.082+.028*broad+.014*growth+.045*lamina-.013*liplet
          -.081*trench*(1-.24*lamina)-.099*pocket-.037*stria+wood-.014*flute
    // All four surfaces follow the same woody growth, with separate valley
    // networks. Keep the interlocking, irregular secondary folds on every one.
    const path=a*Math.round(10+.4*grain)+1.08*growth+.38*curl+.13*ripple+
        1.15*sin(5.1*t+.72*wav+seed)+.27*knots
    let carving=relief
    if(pattern===1){
      const flow=sin(path+.46*curl)+.48*sin(.27*lat+1.3*growth)+.39*broad
      carving=.082+.023*growth+.014*broad+.021*abs(flow)-.111*bell(flow/.52)
        -.034*pocket-.019*stria+wood+.014*lamina
    }else if(pattern===2){
      // Short crossing channels with softly joined, uneven islands.
      const pad=.64*knots+.68*n(5.1,32)+.24*fine+.29*curl
      carving=.012+.082*smooth(.49+pad*1.21)+.043*pad+.018*broad
        -.036*pocket-.039*trench+.022*lamina+wood
    }else if(pattern===3){
      const rill=sin(2*runner+1.22*knots)+.58*sin(1.52*crosscut)+.36*ripple
      const fissure=sin(1.69*crosscut+.51*ripple)+.46*sin(2*lon+lat)
      carving=.098+.012*growth+.014*fine+.008*curl-.083*bell(rill/.58)
        -.046*bell(fissure/.54)-.029*pocket+wood
    }else{
      const vein=a*Math.round(6+.31*grain)+1.1*growth+.62*curl+.9*sin(t*4+seed)
      const fork=sin(vein)+.50*sin(.39*lat+1.1*growth)+.32*broad
      const spur=sin(vein+.34*lat+curl)+.43*growth
      carving=.111+.019*broad+.023*growth-.137*bell(fork/.54)
        -.065*bell(spur/.44)*smooth(.50+.86*knots)-.040*pocket-.021*stria+.015*lamina+wood
    }
    const pole=smooth((r-.05)/.43)
    // A raised, flared double flange borders a fine split. The paired rails
    // emerge from a scalloped buttress, with a hollow under its outer skirt.
    const width=1.04+.143*growth+.124*curl+.073*knots+.068*sin(y*9+seed)
    const sd=dist/width
    const side=smooth((sd-.106)/.091)
    const join=bell(sd/.018), rail=bell((sd-.044)/.034), bead=bell((sd-.101)/.026)
    const shelf=1-smooth((sd-.093)/.078)
    const crease=bell((sd-.078)/.017)
    const moat=bell((sd-.191)/.061)
    const crown=smooth((y-.55)/.37)
    let crest=.041+.095*shelf+.042*rail+.027*bead-.029*join-.012*crease
               +.019*growth+.015*curl+.011*fine+.006*ripple
    crest=mix(crest,.055+.113*bell(sd/.11)+.023*rail-.031*join,crown)
    const blend=smooth((r-.23)/.4)*(1-smooth((y-.58)/.25))
    let surface=mix(relief,carving,blend*[0,.78,.81,.88,.80][pattern])
    // Additional study surfaces. Use the same mesh coordinates as the base
    // walnut so the relief and its normals stay registered during rotation.
    if(pattern>4){
      const long=a*12+1.18*growth+.46*curl+.21*ripple
      if(pattern===5){ // Tapering, staggered willow leaves.
        const leaf=sin(long+1.26*sin(3*t+seed))+.70*sin(8*t+.4*long+growth)
        carving=.083-.105*bell(leaf/.41)+.025*broad-.024*stria+wood
      }else if(pattern===6){ // Small touching knots with broken, uneven channels.
        const star=.64*n(12,7)+.47*n(15,32)+.32*knots+.22*ripple
        carving=.016+.082*smooth(.54+1.5*star)+.016*growth-.031*stria+wood
      }else if(pattern===7){ // Short chevrons recur either side of each long stem.
        const axis=6*a+.56*growth+.19*curl
        const ear=sin(t*16-2.3*abs(sin(axis))+.72*growth+.47*knots+.23*ripple)
        carving=.088+.018*broad-.082*bell(ear/.49)*smooth(abs(sin(axis))*3)
          -.090*bell(cos(axis)/.30)+.017*lamina+wood
      }else if(pattern===8){ // Short branching coral tips.
        const twig=sin(long+.65*knots)+.87*sin(11*t+2.7*growth+.84*curl)+.29*fine
        carving=.027+.083*bell(twig/.56)-.036*pocket+.024*lamina-.022*stria+wood
      }else{ // Iron walnuts have subdued relief on a thick wall.
        const pit=pattern===9?n(10,17)+.45*knots:sin(1.7*runner)+.59*sin(crosscut)
        carving=.045+.016*broad+.54*wood-(pattern===9?.028*bell((pit+.55)/.35):.032*bell(pit/.40))
      }
      surface=mix(relief,carving,blend*(pattern>=9?.97:.84))
    }
    const body=mix(.034+.048*fold,surface,pole)
    const railStrength=pattern>=9?.58*smooth((y+.74)/.72):1
    const d=mix(crest,body,pattern>=9?1-(1-side)*railStrength:side)+.012*wav-moat*(.042+.040*trench+.019*knots)*railStrength
    const taper=1-.069*y-.034*sq(y)+.052*bell((y-.55)*3.65)
    // All folds displace the underlying shoulder along the same radial ray.
    // At steep shoulders, using a separate vertical offset would turn some
    // narrow cavity walls inside out. Keep the pole itself a single sample.
    const rib=bell(sd/.10)-.26*join+.18*rail
    const capping=.024*broad+.015*curl+.009*fine+.032*fold+.022*lamina-.034*(stria+pocket)
    const capRise=.082*smooth(r/.14)*rib+.059*bell(r/.106)+capping*smooth(r/.46)*(.24+.76*side)
    let delta=mix(d,capRise/pile,smooth((y-.55)/.38))
    if(y<0)delta=delta*smooth(r/.51)-.075*bell(r/.16)+.013*smooth(r/.13)*bell((r-.235)/.14)*cos(12*a+wav)
    const radius=pow(r,.81)*(taper+.018*cos(a*ribs))*(1+delta)
    const xx=sin(a)*radius*(1.015+.011*wav)+.012*y*y
    const zz=-cos(a)*radius*(.916+.012*broad)
    const yy=(y+.084*sq(min(0,y)))*pile*(1+delta)
    const furrow=.65+.18*lamina-.32*trench-.26*pocket-.107*stria+2.4*wood+.074*broad
    let ao=mix(.78+.15*rail+.11*bead-.42*join-.14*crease,
      mix(furrow,.46+2.8*surface,blend*.86),side)-.19*moat-.13*flute*side*pole
    ao=mix(ao,.53+.28*bell(sd/.105)-.44*join+.056*fine+.066*broad,crown)
    if(y<-.94)ao*=.31+.69*smooth(r/.22)
    if(v===0||v===1) return [.012,yy,0,v===0?.18:.64,0]
    return [xx,yy,zz,sat(ao),sat(sd*2.),flankSign<0?1:0]
  }
}
const types=[[4,2,10,.91],[22,2,8,.84],[17,2,8.7,1.02],[61,2,10.5,.96],[33,2,12.2,.94],[52,2,10,1.02],[8,3,9.2,.95],[81,4,11,.95],[8,3,9.2,.95,true],[8,3,9.2,.95,false,true],[81,4,11,.95,false,true]]
// One linear data lookup per vertex. Four reliefs share the same topology,
// seams and tip. R = seam distance in the base column, radial offset in
// the other three. GB = octahedral normal, A = cavity light.
const study=process.argv.includes('--guide')
const husksOnly=process.argv.includes('--husks')
const studyTiles=[[3,5],[1,6],[4,7],[2,8],...[9,10].flatMap(pattern=>[6,7,8,9,10,11].map(mesh=>[mesh,pattern])),
  ...[6,7].flatMap(pattern=>[7,9,10].map(mesh=>[mesh,pattern]))]
const W=240,H=149,width=W*4,height=H*(study?Math.ceil(studyTiles.length/4):types.length)
const pixels=Buffer.alloc((width*4+1)*height)
if(!husksOnly) for(const [i,params] of types.entries()){
  let base
  const tiles=study?[[i+1,1,-1],...studyTiles.map(([mesh,pattern],slot)=>[mesh,pattern,slot]).filter(t=>t[0]===i+1)]
    :[1,2,3,4].map(p=>[i+1,p,i*4+p-1])
  for(const [,pattern,slot] of tiles){
    const m=new Mesh(), shape=walnut(pattern,...params)
    m.grid(W,H-1,shape,true,true)
    base??=m
    if(slot<0) continue
    for(let j=0;j<H;j++)for(let x=0;x<=W;x++){
      const at=8*((W+1)*j+x),col=j===0||j===H-1?0:x%W
      const radius=b=>hypot(b[at],b[at+1],b[at+2])
      const delta=radius(m.data)-radius(base.data)
      const ptr=(floor(slot/4)*H+j)*(width*4+1)+1+4*((slot%4)*W+col)
      let [a,b,c]=m.data.slice(at+3,at+6)
      const sum=abs(a)+abs(b)+abs(c)
      a/=sum;b/=sum
      if(c<0) [a,b]=[(1-abs(b))*(a<0?-1:1),(1-abs(a))*(b<0?-1:1)]
      pixels[ptr]=pattern===1?Math.round(m.data[at+7]*255):Math.round(128+max(-127,min(127,delta*480)))
      pixels[ptr+1]=Math.round((a+1)*127.5)
      pixels[ptr+2]=Math.round((b+1)*127.5)
      pixels[ptr+3]=Math.round(m.data[at+6]*255)
      if(pattern===1){
        const sign=shape(col/W,j/(H-1))[5]||0
        base.data[at+6]=(col+sign*W)/(2*W)
        base.data[at+7]=j/(H-1)
      }
    }
  }
  if(!study) base.save('Pit'+(i+1))
}
function chunk(name,bytes){
  const block=Buffer.alloc(12+bytes.length)
  block.writeUInt32BE(bytes.length);block.write(name,4);bytes.copy(block,8)
  block.writeUInt32BE(crc32(block.subarray(4,-4)),block.length-4)
  return block
}
const header=Buffer.alloc(13)
header.writeUInt32BE(width);header.writeUInt32BE(height,4);header[8]=8;header[9]=6
if(!husksOnly) fs.writeFileSync(dir+'../Textures/'+(study?'GuideRelief':'ShellRelief')+'.png',Buffer.concat([
  Buffer.from('89504e470d0a1a0a','hex'),chunk('IHDR',header),chunk('IDAT',deflateSync(pixels)),chunk('IEND',Buffer.alloc(0))]))
if(study||process.argv.includes('--shells')) process.exit(0)
function husk(a,v,k=1,mode=0){
  let t=(v-.5)*PI,y=sin(t),r=cos(t),x=sin(a)*r,z=-cos(a)*r
  let n=noise(x*3+12,y*3,z*3),m=noise(x*6,y*6+8,z*6)
  // Keep the base skin neutral. The particular shell raises it at runtime.
  let q=(1+.018*n+.009*m+.017*x-.016*y)*k
  return [x*q,(y*(1-.079*bell(r/.16))+.012*n+.005*m)*k,z*q,mode,.5+.26*n+.09*m]
}
const globe=new Mesh()
globe.grid(72,46,(u,v)=>husk(u*TAU,v),true)
globe.save('Green')
// Small transverse cut at the blossom end. One continuous ring is shared by cap, skin
// and the fresh face. The flesh ramps into the actual ridges, then closes inside the pit.
const neck=.85, segments=32, bands=80
const angle=(i,u,v)=>(i+u-.5)*PI/3+.018*sin(v*8+.5)+.009*cos(v*19)
const lip=a=>neck+.0024*sin(3*a+.7)+.0017*cos(7*a)
function sector(i,u,v){
  const a=angle(i,u,v)
  return husk(a,v*lip(a))
}
function flesh(i,u,t){
  const a=angle(i,u,1)
  const [x,y,z]=sector(i,u,1)
  const rag=.009*sin(a*23)+.006*cos(a*47)
  const r=1-.52*t+rag*t
  const h=y-.05*t-.285*t**3+rag*t
  return [x*r,h,z*r,.21+.79*t,.54+rag*8]
}
const cap=new Mesh()
cap.grid(segments*6,18,(u,v)=>{
  const a=angle(0,6*u,1)
  return husk(a,mix(lip(a),1,v))
},true)
cap.grid(segments*6,8,(u,v)=>{
  const [x,y,z]=sector(0,6*u,1)
  return [x*(1-v),y*(1-v)+.848*v,z*(1-v),.22+.38*v,.5]
})
cap.save('Crown')
for(let i=0;i<6;i++){
  const s=new Mesh()
  s.grid(segments,bands,(u,v)=>sector(i,u,v),true)
  s.grid(segments,16,(u,v)=>flesh(i,u,v),true)
  function inner(u,v){
    const p=sector(i,u,v), edge=flesh(i,u,1)
    const blend=sat((v-.77)/.23)
    return [mix(p[0]*.52,edge[0],blend),mix(p[1]*.52,edge[1],blend),mix(p[2]*.52,edge[2],blend),1,.5]
  }
  s.grid(segments,bands,inner,false)
  for(const end of [0,1])s.grid(16,bands,(u,v)=>{
    const outer=sector(i,end,v), base=inner(end,v), bend=flesh(i,end,u)
    const b=sat((v-.82)/.18)
    let out=[0,0,0,.21+.79*u,.5]
    for(let k=0;k<3;k++){
      const correction=bend[k]-mix(sector(i,end,1)[k],inner(end,1)[k],u)
      out[k]=mix(outer[k],base[k],u)+b*correction
    }
    return out
  },end===0)
  s.save('Peel'+i)
}
if(husksOnly) process.exit(0)
const flat=new Mesh()
flat.grid(1,1,(u,v)=>[u-.5,.5-v,0,u,v])
flat.save('Backdrop')
const stem=new Mesh()
stem.grid(16,6,(u,v)=>[(.046-.013*v)*sin(u*TAU)+.053*v,.89+v*.218,-(.05-.014*v)*cos(u*TAU),.8,v],true)
stem.grid(16,2,(u,v)=>[.033*v*sin(u*TAU)+.053,1.108,-.036*v*cos(u*TAU),.6,v],true)
stem.save('Stem')
// Curved lanceolate leaf. The narrow ivory vein and the veins to each side are shaded on the mesh.
const leaf=new Mesh()
leaf.grid(38,16,(u,v)=>{
  let k=v*2-1, span=pow(sin(PI*u),.79)*(.175+.005*sin(u*80))*k
  return [ .035+u*.83,1.043+sin(PI*u)*.063-.36*u*u-.92*span-.028*abs(k),-.047-.49*u+span,u,v]
})
leaf.save('Leaf')
// Peeling knife: single-edged forged blade, raised brass bolster and turned rosewood handle.
const knife=new Mesh()
const cutting=u=>-.106*sin(PI*u*.92)+.027*u
const spine=u=>.11*pow(u,.52)+.042*sin(u*PI)
for (const side of [-1,1]){
  for(const section of [0,1]){
    knife.grid(38,4,(u,v)=>{
      let k=section===0?v*.28:.28+.72*v
      return [u*1.26,mix(cutting(u),spine(u),k),side*min(1,u*6)*(.008+.034*min(1,k*3.57)-.01*k),section===0?.03:.25,k]
    },side===-1)
  }
}
knife.grid(30,2,(u,v)=>[1.26*u,spine(u),(.5-v)*.064*min(1,u*6),.42,v])
function turned(x,len,r1,r2,bump,mat){
  knife.grid(24,13,(u,v)=>{
    let rad=mix(r1,r2,v)+bump*sin(PI*v)
    return [x+v*len,.054+rad*cos(u*TAU),rad*sin(u*TAU),mat,v]
  })
}
turned(1.23,.159,.128,.118,.01,.59)
turned(1.386,.785,.106,.145,.012,.86)
turned(1.41,.028,.117,.118,.002,.59)
turned(2.11,.029,.147,.147,.002,.59)
turned(2.17,.12,.148,.053,.018,.59)
turned(2.29,.04,.053,.001,.003,.59)
knife.save('Knife')
