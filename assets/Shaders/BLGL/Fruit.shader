shader_type spatial;
render_mode shading_model_unlit, cull_disabled;
// u_fruit = husk / relief / stem, pigment, fleck amount or defect, specimen seed
uniform vec4 u_fruit = vec4(0.0,0.53,0.4,0.0);
uniform vec4 u_finish = vec4(0.0,0.0,0.0,0.0);
uniform sampler2D rub_depth : filter_linear, repeat_disable;
varying float v_wear;
varying vec3 v_pos;
varying vec3 v_nrm;
void vertex(){
    v_pos=VERTEX;
    v_nrm=NORMAL;
    v_wear=0.0;
    if(u_fruit.x < -0.5){
        vec3 direction=normalize(VERTEX);
        float lon=fract(atan(direction.x,-direction.z)*.159154943+1.);
        float lat=asin(clamp(direction.y,-1.,1.))*.318309886+.5;
        vec2 addr=(vec2(lon,lat)*vec2(144.,72.)+.5)/vec2(145.,73.);
        v_wear=textureLod(rub_depth,addr,0.).r;
        VERTEX*=1.-.52*smoothstep(.09,.99,v_wear);
    }
    if(u_fruit.x>.5 && u_fruit.x<1.5){
        float twist=(.036+u_finish.w*.017)*sin(u_fruit.w+VERTEX.y*(3.8+u_finish.w))*sin(3.0*VERTEX.x);
        float body=1.0+.032*sin(u_fruit.w*5.0+VERTEX.x*6.0)*cos(6.0*VERTEX.y)+twist*.36;
        VERTEX.xz=VERTEX.xz*body;
        VERTEX.y+=.023*sin(4.0*VERTEX.x+u_fruit.w)*sin(VERTEX.z*8.0);
    }
}
float rnd(vec3 p) {
    p=fract(p*vec3(.1031,.11369,.13787));
    p+=dot(p,p.yzx+19.19);
    return fract((p.x+p.y)*p.z);
}
float field(vec3 p) {
    vec3 i=floor(p);
    vec3 f=fract(p);
    f=f*f*(3.0-2.0*f);
    return mix(
        mix(mix(rnd(i),rnd(i+vec3(1.,0.,0.)),f.x),mix(rnd(i+vec3(0.,1.,0.)),rnd(i+vec3(1.,1.,0.)),f.x),f.y),
        mix(mix(rnd(i+vec3(0.,0.,1.)),rnd(i+vec3(1.,0.,1.)),f.x),mix(rnd(i+vec3(0.,1.,1.)),rnd(i+vec3(1.,1.,1.)),f.x),f.y),f.z);
}
vec3 knifeSurface(vec3 knifePos, vec3 knifeNormal, vec2 knifeUV) {
    vec3 normal=knifeNormal;
    float angle=.5+.5*normal.y;
    float shine=pow(max(0.0,cos(5.8*knifePos.x+3.*knifePos.y-2.*normal.x)),14.);
    float turn=.25+.63*angle+.65*pow(max(0.,1.-abs(normal.y-.45)),12.);
    float grain=sin(knifePos.x*26.+knifePos.y*215.+4.*sin(20.*knifePos.x+knifePos.z*6.));
    vec3 c=mix(vec3(.16,.22,.29),vec3(.96,.90,.68),knifeUV.y);
    c=c*(.82+.1*grain)+.6*shine;
    if(knifeUV.x<.1) c=vec3(.8,.90,1.08)*(1.4-knifeUV.y*2.0+shine);
    if(knifeUV.x>.35) c=vec3(.19,.23,.27);
    if(knifeUV.x>.48) c=vec3(1.05,.59,.17)*turn;
    if(knifeUV.x>.7) c=vec3(.26,.048,.012)*turn*(.86+grain*.21)+.076*pow(abs(normal.z),8.);
    return c;
}
void fragment(){
    vec3 wallNormal=normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
    vec3 p=v_pos+u_fruit.w;
    float low=field(p*4.2);
    float mid=field(p*16.0);
    float grain=field(p*86.0);
    float pore=rnd(floor(p*170.0));
    vec3 n=normalize(MODEL_NORMAL_MATRIX * normalize(v_nrm));
    vec3 N=normalize(n+0.12*(vec3(grain,pore,mid)-0.5));
    vec3 L=normalize(vec3(-.63,.84,-.57));
    vec3 V=vec3(0.,0.,-1.);
    vec3 H=normalize(L+V);
    float k=clamp((dot(N,L)+.18)/1.18,0.,1.);
    float rim=max(0.,dot(N,normalize(vec3(.78,.54,.39))));
    float fres=1.-max(0.,dot(N,V));
    vec3 c;
    float spec=.14;
    float occlusion=1.;
    if (u_fruit.x<0.5){
        float f=clamp(.34*low+.27*mid+.18*grain+u_fruit.y*.64-.25,0.,1.);
        c=mix(vec3(.028,.101,.008),vec3(.56,.615,.105),f);
        c=mix(c,vec3(.62,.37,.054),.42*smoothstep(.57,.84,low+u_fruit.y*.1));
        float freckles=smoothstep(.75,.89,field(p*36.0)+.075*pore);
        float bruise=smoothstep(.78,.89,low*.58+mid*.24+.12*grain+u_fruit.z*.35);
        c=mix(c,vec3(.082,.035,.003),clamp(.8*freckles+.91*bruise,0.,1.));
        c+=smoothstep(.933,.996,pore)*smoothstep(.36,.85,grain)*.15;
        float stem=1.-smoothstep(.02,.18,length(v_pos.xz));
        c=mix(c,vec3(.11,.038,.005),stem);
        c*=.77+grain*.34+pore*.14;
        if(UV.x>.15 || v_wear>.035){
            float face=max(UV.x,.18+.82*v_wear);
            float depth=smoothstep(.21,1.,face);
            float fibers=field(vec3(p.x*120.,p.y*23.,p.z*120.));
            float edge=smoothstep(.21,.31,face+grain*.034);
            vec3 tissue=mix(vec3(.29,.42,.047),vec3(.79,.73,.31),edge);
            tissue=mix(tissue,vec3(.51,.39,.087),smoothstep(.10,.97,depth));
            c=tissue*(.61+.32*fibers+.24*mid+.15*pore);
            occlusion=1.-.36*depth;
            k=.50+.50*k;
            if(v_wear>.035){
                N=wallNormal.z>0.?-wallNormal:wallNormal;
                k=.43+.57*max(0.,dot(N,L));
                rim*=.28;
            }
            spec=.18;
        }
    } else if(u_fruit.x<1.5){
        float a=UV.x;
        float groove=.04*sin(28.0*v_pos.y+u_finish.w*17.0*v_pos.x+mid*2.0);
        float z=clamp(.62*a+.25*UV.y+.14*mid+.08*grain+groove,0.,1.);
        c=mix(vec3(.10,.025,.005),vec3(.70,.305,.086),z);
        c=mix(c,vec3(.95,.62,.265),smoothstep(.68,1.0,z)*.56);
        c*=mix(vec3(1.06,1.25,1.36),vec3(.76,.51,.38),u_fruit.y);
        occlusion=.47+.50*a;
        c=mix(c,c*vec3(.85,.37,.27),max(0.,u_finish.x));
        spec=.087+max(0.,u_finish.x)*.18;
        float damage=u_fruit.z;
        vec3 d=v_pos;
        if(damage>.5 && damage<1.5){
            float stain=smoothstep(.41,.60,.36*low+.21*mid+.27*d.z+.17*d.x-.15*d.y);
            c=mix(c,vec3(.042,.012,.005),stain);
        }else if(damage>1.5 && damage<2.5){
            float crack=abs(d.x-.23-.12*sin(5.*d.y)-.038*sin(31.*d.y)-.07*(mid-.5));
            c*=1.-.94*(1.-smoothstep(.013,.043,crack))*smoothstep(.08,.52,d.z);
        }else if(damage>2.5 && damage<3.5){
            float pale=(1.-smoothstep(.085,.25,length(d.xz)+.05*mid)) * smoothstep(.60,.76,d.y);
            c=mix(c,vec3(.98,.81,.43),pale);
        }else if(damage>3.5){
            float hole=length(d.xy-vec2(.34,.14))+.025*grain;
            c*=1.-.97*(1.-smoothstep(.072,.106,hole))*smoothstep(.28,.55,d.z);
        }
        c*=.83+grain*.22+.1*pore;
        // Fresh cut: damp fibres remain in the shell grooves until the rest is stripped.
        if(u_finish.x<0.0){
            float boundary=u_finish.x< -1.5 ? .08 : length(v_pos.xz);
            float fibres=smoothstep(.21,.49,boundary+.1*(mid-.5)+.055*grain);
            float pulp=clamp(fibres*.50+.52*(1.-a)*smoothstep(.31,.79,grain),0.,1.);
            c=mix(c,vec3(.52,.48,.125)*(.52+.52*mid),pulp);
            occlusion*=1.-.43*fibres;
            spec=.13;
        }
    }else if(u_fruit.x>2.5){
        float v=abs(UV.y-.5);
        float midrib=1.0-smoothstep(.004,.023,v);
        float vein=1.0-smoothstep(.01,.046,abs(fract(UV.x*9.0-2.3*v)-.5));
        c=mix(vec3(.018,.085,.009),vec3(.165,.29,.031),.6*UV.x+.34*grain);
        c+=vec3(.21,.24,.05)*(midrib+.32*vein);
        k=.68;
    }else{
        c=mix(vec3(.036,.016,.003),vec3(.22,.11,.03),.55*grain+.45*mid);
    }
    vec3 warm=vec3(1.,.94,.79);
    vec3 color=c*(vec3(.215,.213,.186)+1.28*k*warm+.115*max(N.y,0.))*occlusion;
    color+=c*vec3(.96,.71,.38)*rim*.86;
    color+=pow(max(0.,dot(N,H)),28.)*spec*warm*(.26+grain);
    color+=vec3(.96,.69,.37)*pow(rim,4.)*.23+vec3(.44,.37,.2)*pow(clamp(fres,0.,1.),4.)*.21;
    float glint=1.-smoothstep(.0,.19,abs(v_pos.x-.42*v_pos.y-u_finish.y));
    if(u_fruit.x>3.5){color=knifeSurface(v_pos,n,UV);}
    ALBEDO=color+vec3(1.,.72,.32)*glint*u_finish.z*.55;
}