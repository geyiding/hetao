// Offline deterministic sculptor. Urho UMDL position/normal + a two-channel relief mask.
// The visible folds, side ridge, base, tip and peel cuts are actual surface geometry.
import fs from 'node:fs'
import {fileURLToPath} from 'node:url'
const dir=fileURLToPath(new URL('../assets/Models/', import.meta.url))
fs.mkdirSync(dir,{recursive:true})
const {sin,cos,sqrt,abs,pow,PI,min,max,floor,exp,hypot}=Math, TAU=PI*2
const sat=x=>min(1,max(0,x)), sq=x=>x*x, bell=x=>exp(-x*x)
const mix=(a,b,k)=>a+(b-a)*k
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
  grid(w,h,fn,flip=false){
    let base=this.data.length/8
    for(let j=0;j<=h;j++)for(let i=0;i<=w;i++){
      const u=i/w,v=j/h, p=fn(u,v)
      const e=.00017
      let a=sub(fn(min(1,u+e),v),fn(max(0,u-e),v))
      let b=sub(fn(u,min(1,v+e)),fn(u,max(0,v-e)))
      let n=unit(flip?cross(b,a):cross(a,b))
      if(hypot(...n)<.01)n=unit(p.slice(0,3))
      this.data.push(...p.slice(0,3),...n,p[3]||0,p[4]||0)
      if(i<w&&j<h){
        let t=base+i+j*(w+1),f=t+w+1
        this.tris.push(...(flip?[t,f,t+1,t+1,f,f+1]:[t,t+1,f,t+1,f+1,f]))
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
    fs.writeFileSync(dir+name+'.mdl',bytes.subarray(0,off))
  }
}
// Longitude zero points toward the player. The latitudinal curve controls shoulders and the flat base.
function walnut(seed,ribs,grain,pile,shortRib=false){
  return (u,v)=>{
    let a=u*TAU, t=(v-.5)*PI, y=sin(t), r=max(0,cos(t)), x=sin(a)*r, z=-cos(a)*r
    let n=(freq,j=0)=>noise(x*freq+seed+j,y*freq*1.07+seed*.3,z*freq+j)
    let wav=n(2.1), broad=n(4.2,13), fine=n(20,4)
    let seam=a+.016*wav+.011*broad+.014*sin(y*6+seed)
    let dist=abs(sin(seam*ribs*.5))*r*2/ribs
    if(shortRib){
      // Match the three-rib crown exactly. Two ridges continue down the cheeks,
      // the one facing the player fades a little above the equator.
      const q=sat((.71-y)/.82), spread=2*PI/3-q*q*(3-2*q)*PI/6
      const flank=min(abs(sin((seam-spread)/2)),abs(sin((seam+spread)/2)))*2*r
      const short=abs(sin(seam/2))*2*r+.24*sat((.38-y)/.48)**2
      dist=mix(dist,min(flank,short),sat((.74-y)/.16))
    }
    let border=bell((dist-.048)/.045), ridge=bell(dist/.13), join=bell(dist/.014)
    let warp=1.22*n(3.5,1.7)+.46*n(7.1,9)+.11*fine
    let lat=t*grain+.12*seed+warp
    let lon=a*13+1.8*wav+.68*broad+sin(y*7+seed)*.85
    let grainA=sin(lon+1.4*sin(lat*.81+z*3)+.7*sin(lat*1.34+x*3))
    let grainB=sin(lat*1.92+sin(lon*.62+1.5)+.68*sin(lon*1.38))
    let crinkle=sin(a*22+sin(y*19+seed)+warp*3.7+2.2*sin(lat))
    let vein=grainA+.67*grainB+.48*crinkle+.5*broad+.18*fine
    let fold=1-Math.exp(-1.25*sq(vein+.26))
    let pits=pow(sat(1.27*(.42-n(9,20))),2.1)
    let relief=(.102*fold-.073*pits+.025*broad+.010*fine+.011*crinkle)
    let side=sat((dist-.035)*10), pole=sat(r*4)
    // Blend the two lips of each seam into a single uninterrupted spoke near the tip.
    let crown=sat((.66-r)/.33)*sat((y-.25)*3)
    let crest=(.074*ridge+.056*border-.052*join)*(1+.21*grainB+.08*crinkle)
    crest=mix(crest,.098*bell(dist/.046)-.014*bell(dist/.011),crown)
    relief*=1-.74*crown
    let tip=.058*bell(r/.15)*(y>0?1:0)
    let d=relief*side*pole+crest+.019*wav
    let taper=1-.105*y-.052*sq(y)+.055*bell((y-.56)*3.3)
    let flutes=cos(a*ribs)*.025
    let radius=pow(r,.83)*(taper+flutes+d)
    let xx=sin(a)*radius*(1.015+.015*wav)+.018*y*y
    let zz=-cos(a)*radius*(.91+.025*broad)
    let yy=(y*(1+d*.84)-.086*sq(min(0,y))*(-1)) * pile +tip+(y<0?.089*bell(r/.18):0)
    if(y>.7){
      // Round the crown into broad shoulders. Fade high-frequency folds at the pole.
      const cap=sat((y-.70)/.17)
      const rib=bell(dist/.063)-.38*bell(dist/.013)
      const shoulder=pile*(1-.49*r*r)+.077*sat(r*9)*rib+.059*bell(r/.106)
      const folds=.032*n(8,2.5)+.012*n(14,13.3)+.007*fine
      yy=mix(yy,shoulder+folds*sat(r*5)*(.2+.8*side),cap)
    }
    let ao=sat(.28+fold*.65-pits*.33+.09*fine)
    ao=mix(.76+.22*border-.65*join,ao,side*pole)
    ao=mix(ao,.43+.49*bell(dist/.068)-.56*bell(dist/.014)+.11*fine+.09*broad,crown)
    if(y<-.96)ao*=.28+.72*sat(r/.2)
    return [xx,yy,zz,ao,sat(.46+wav*.28+.2*broad+.17*fine+.16*border-.24*join)]
  }
}
const types=[[4,2,10,.91],[22,2,8,.84],[17,2,8.7,1.02],[61,2,10.5,.96],[33,2,12.2,.94],[52,2,10,1.02],[8,3,9.2,.95],[81,4,11,.95],[8,3,9.2,.95,true]]
for(const [i,params] of types.entries()){
  const m=new Mesh()
  m.grid(166,102,walnut(...params),true)
  m.save('Pit'+(i+1))
}
function husk(a,v,k=1,mode=0){
  let t=(v-.5)*PI,y=sin(t),r=cos(t),x=sin(a)*r,z=-cos(a)*r
  let n=noise(x*3+12,y*3,z*3),m=noise(x*6,y*6+8,z*6)
  let q=(1+.018*n+.009*m+.017*x-.016*y+.017*cos(a*3)*r)*k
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