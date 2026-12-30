// Orthographic measurement templates from the indexed walnut meshes, before fine surface noise.
import fs from "node:fs"
const body=[]
for(let i=1;i<=11;i++){
  const m=fs.readFileSync(new URL("../assets/Models/Pit"+i+".mdl",import.meta.url))
  const axes=[0,1,2].map(a=>Array.from({length:m.readUInt32LE(8)},(_,j)=>m.readFloatLE(24+32*j+4*a)))
  const bounds=axes.map(v=>[Math.min(...v),Math.max(...v)])
  const profiles=[[0,1],[2,1],[0,2]].map(([a,b])=>{
    const coord=(axis,j)=>(axes[axis][j]-bounds[axis][0])/(bounds[axis][1]-bounds[axis][0])-.5
    const rim=Array(96).fill(0)
    for(let j=0;j<axes[0].length;j++){
      const x=coord(a,j), y=coord(b,j)
      const k=(96+Math.round(Math.atan2(y,x)*48/Math.PI))%96
      rim[k]=Math.max(rim[k],Math.hypot(x,y))
    }
    return "{"+rim.map(x=>x.toFixed(4)).join(",")+"}"
  })
  body.push("    {bounds={"+bounds.flat().map(x=>x.toFixed(5)).join(",")+"},\n        "+profiles.join(",\n        ")+"},")
}
fs.writeFileSync(new URL("../scripts/Walnut/Profiles.lua",import.meta.url),"-- Generated from Pit1..11 by devtools/profiles.mjs\nreturn {\n"+body.join("\n")+"\n}\n")
