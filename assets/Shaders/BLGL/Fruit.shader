shader_type spatial;
render_mode shading_model_unlit, cull_disabled;
// u_fruit = husk / relief / stem, pigment, fleck amount or defect, specimen seed
uniform vec4 u_fruit = vec4(0.0,0.53,0.4,0.0);
uniform vec4 u_finish = vec4(0.0,0.0,0.0,0.0);
// Water film, hand-burnished relief, brushed recesses, moving reflected light.
uniform vec4 u_care = vec4(0.);
uniform vec4 u_touch = vec4(0.);
uniform vec4 u_pulp = vec4(0.);
uniform vec4 u_ripe = vec4(0.); // husk: bruise, pinhole, youngTint, 0 | shell: 0, 0, 0, ripe(0=mature,1=unripe,2=hollow)
uniform vec4 u_shape = vec4(1.,3.,2.,2.);
// Four local shell axes, their transmitted heights and the shoulder profile.
uniform vec4 u_railX = vec4(0.);
uniform vec4 u_railZ = vec4(0.);
uniform vec4 u_lift = vec4(0.);
uniform vec4 u_husk = vec4(0.);
uniform vec4 u_study = vec4(0.);
uniform vec4 u_min = vec4(-1.2);
uniform vec4 u_max = vec4(1.2);
varying float v_pulp;
uniform sampler2D rub_depth : filter_linear, repeat_disable;
uniform sampler2D shell_relief : filter_nearest, repeat_disable;
uniform sampler2D study_relief : filter_nearest, repeat_disable;
varying vec3 v_surface; // husk wear, shell cavity light and distance to seam

varying vec3 v_pos;
varying vec3 v_nrm;
void vertex(){
    v_pos=VERTEX;
    v_nrm=NORMAL;
    v_surface=vec3(0.,UV);
    v_pulp=0.;
    // Whole fruit, crown and peel share this envelope. A radial displacement
    // leaves the angular coordinates of the tool, blemishes and cut unchanged.
    if(u_fruit.x<.5 && u_husk.x>0. && dot(VERTEX.xz,VERTEX.xz)>.000001){
        vec3 dir=normalize(VERTEX);
        float y=dir.y;
        float shoulder=u_husk.z*smoothstep(-.12,.72,y);
        vec2 side=normalize(dir.xz-vec2(shoulder*(1.-y*y),0.));
        vec4 ax=u_railX, az=u_railZ, height=u_lift;
        if(u_husk.y>.5){
            // Two long flanks turn outwards as the short front seam dies away.
            height.x*=smoothstep(-.05,.43,y);
            az.yz*=smoothstep(-.11,.71,y);
            ax.yz=sign(ax.yz)*sqrt(max(vec2(0.),1.-az.yz*az.yz));
        }
        // A rounded crest nested in the much broader swell of the flesh.
        vec4 gap=u_husk.x*(1.-ax*side.x-az*side.y);
        vec4 ridge=max(vec4(0.),1.-gap);
        vec4 crest=max(vec4(0.),1.-4.*gap);
        float lean=.68*shoulder;
        float bulge=dot(height,.72*ridge*ridge*ridge+.28*crest*crest*crest)+lean*side.x;
        float taper=1.-y*y*y*y;
        float scale=1.+taper*bulge;
        VERTEX*=scale;
        // Slope of the broad lobes under the original fine pore normals.
        // No painted stripes; the highlight moves with the light and viewpoint.
        vec4 slope=3.*u_husk.x*height*(.72*ridge*ridge+1.12*crest*crest);
        vec2 tangent=vec2(-side.y,side.x);
        float da=dot(slope,ax*tangent.x+az*tangent.y)+lean*tangent.x;
        vec2 bend=tangent*da*length(dir.xz)*(1.+y*y);
        vec3 gradient=vec3(bend.x,0.,bend.y)-4.*y*y*y*bulge*(vec3(0.,1.,0.)-y*dir);
        v_nrm=normalize(NORMAL-gradient*dot(NORMAL,dir)/scale);
    }
    if(u_fruit.x < -0.5){
        vec3 direction=normalize(VERTEX);
        float lon=fract(atan(direction.x,-direction.z)*.159154943+1.);
        float lat=asin(clamp(direction.y,-1.,1.))*.318309886+.5;
        vec2 addr=(vec2(lon,lat)*vec2(144.,72.)+.5)/vec2(145.,73.);
        v_surface.x=textureLod(rub_depth,addr,0.).r;
        VERTEX*=1.-.52*smoothstep(.09,.99,v_surface.x);
    }
    if(u_fruit.x>.5 && u_fruit.x<1.5){
        // Each grid sample points at the same anatomical location on four
        // reliefs. The high bit selects the side of the nearest suture.
        float hand=UV.x<.5?1.:-1.;
        vec2 cell=floor(vec2(fract(UV.x*2.)*240.,UV.y*148.)+.5);
        vec2 coord=(cell+vec2(.5,149.*u_min.w+.5))/vec2(960.,1639.);
        vec4 mainFold=textureLod(shell_relief,coord,0.);
        vec4 carved=textureLod(shell_relief,coord+vec2(.25*(u_finish.w-1.),0.),0.);
        if(u_study.y>.5){
            float tile=u_study.y-1.;
            vec2 start=vec2(mod(tile,4.)*240.,floor(tile/4.)*149.);
            carved=textureLod(study_relief,(cell+start+.5)/vec2(960.,894.),0.);
        }
        float seam=mainFold.r;
        v_surface.z=seam;
        vec2 oct=carved.gb*2.-1.;
        vec3 normal=vec3(oct,1.-abs(oct.x)-abs(oct.y));
        normal.xy-=sign(normal.xy)*max(-normal.z,0.);
        v_nrm=normalize(normal);
        v_surface.y=carved.a;
        // Change the width of the existing paired rails, keeping their centre
        // line fixed. Do not turn a short third rail into a complete one.
        vec3 anchor=VERTEX;
        if(u_finish.w>1.5 || u_study.y>.5) VERTEX+=normalize(anchor)*((carved.r*255.-128.)/480.);
        float span=length(anchor.xz);
        float width=u_max.w;
        if(width>1.) width=-.38*anchor.z/max(span,.01);
        float spread=width*hand*seam*.5*(1.-smoothstep(.24,.80,seam))*smoothstep(.22,.56,span);
        VERTEX.xz+=vec2(-anchor.z,anchor.x)*spread/max(span,.01);
        // Reflect about the measured centre before applying the specimen's
        // traits. Defects and rub coordinates stay in the player's frame.
        if(mod(u_finish.x,2.)>.5){
            VERTEX.x=u_min.x+u_max.x-VERTEX.x;
            v_nrm.x=-v_nrm.x;
        }
        if(u_finish.x>1.5){
            VERTEX.z=u_min.z+u_max.z-VERTEX.z;
            v_nrm.z=-v_nrm.z;
        }
        v_pos=VERTEX;
        float twist=.065*sin(u_fruit.w+VERTEX.y*5.8)*sin(3.0*VERTEX.x);
        float body=1.0+.032*sin(u_fruit.w*5.0+VERTEX.x*6.0)*cos(6.0*VERTEX.y)+twist*.36;
        // Offset the side branches of each specimen, even within one cultivar.
        float side=smoothstep(.18,.62,seam)*(1.-smoothstep(.65,.96,abs(v_pos.y)));
        VERTEX.y+=.057*side*sin(6.2*v_pos.x+u_fruit.w*.74+5.4*v_pos.z);
        float drift=side*.042*sin(4.8*v_pos.y+u_fruit.w*.97+3.4*v_pos.z);
        VERTEX.xz+=vec2(-v_pos.z,v_pos.x)*drift;
        VERTEX.xz=VERTEX.xz*body;
        VERTEX.y+=.023*sin(4.0*VERTEX.x+u_fruit.w)*sin(VERTEX.z*8.0);
        // The same discrete traits drive the catalogue, tariff and the silhouette.
        float h=v_pos.y/u_max.y;
        float radius=length(v_pos.xz);
        float shoulder=smoothstep(.12,.72,h);
        float lean=(3.-u_shape.y)*.071;
        VERTEX.x+=lean*shoulder;
        VERTEX.y-=lean*v_pos.x*smoothstep(.08,.48,h);
        float peak=exp(-radius*radius*17.)*shoulder;
        VERTEX.y+=(2.-u_shape.z)*.085*peak;
        VERTEX.xz*=1.+(u_shape.z-2.)*.09*shoulder;
        float foot=smoothstep(.28,.84,-h);
        VERTEX.xz*=1.+(u_shape.w-2.)*.12*foot;
        if(u_shape.w>2.5) VERTEX.y=mix(VERTEX.y,u_min.y+.025,foot*.83);
        if(u_shape.w<1.5) VERTEX.y+=foot*.11*radius;
        // Keep the mesh extrema fixed so the rendered silhouette matches the
        // measured dimensions used for pricing and pairing.
        vec3 margin=min(v_pos-u_min.xyz,u_max.xyz-v_pos);
        VERTEX=mix(v_pos,VERTEX,smoothstep(vec3(.001),vec3(.17),margin));
        VERTEX=clamp(VERTEX,u_min.xyz,u_max.xyz);
        // Only the book uses these silhouette cues. A raised lip surrounds a
        // low crown, the two hats have different ear and shoulder profiles.
        float kind=u_study.x;
        if(kind>.5){
            float shoulderBand=exp(-pow(abs(h-.63)*4.,2.));
            float ear=exp(-pow(abs(h+.57)*4.,2.))*(1.-smoothstep(.16,.56,seam));
            float crown=exp(-radius*radius*12.)*shoulder;
            if(u_shape.z>2.5) VERTEX.y-=crown*.155;
            if(kind==1. || kind==5. || kind==6.){
                VERTEX.y-=.037*crown*exp(-v_pos.z*v_pos.z*290.);
            }
            if(kind==2. || kind==11.) VERTEX.xz*=1.+.044*shoulderBand;
            if(kind==3.) VERTEX.xz*=1.-.115*shoulder+.034*ear;
            if(kind==4. || kind==6.) VERTEX.xz*=1.+.065*shoulderBand;
            if(kind==5.) VERTEX.xz*=1.-.046*shoulder;
            if(kind==7.){
                VERTEX.xz*=1.-.245*shoulder+.045*foot;
                VERTEX.y+=.082*crown;
            }
            if(kind==10.){
                VERTEX.xz*=1.+.105*ear+.05*shoulderBand;
                VERTEX.y-=.093*ear;
            }
            if(u_shape.w==2.) VERTEX.y+=.090*foot*exp(-radius*radius*10.);
            if((kind==4. || kind==2.) && h<-.5){
                float rays=sin(18.*atan(v_pos.x,v_pos.z)+.62*sin(15.*radius));
                float ring=foot*smoothstep(.13,.29,radius)*(1.-smoothstep(.62,.91,radius));
                VERTEX.y+=.021*rays*ring;
                v_surface.y+=.14*rays*ring;
            }
        }
        if(u_pulp.w>0.){
            vec3 dir=normalize(VERTEX*u_pulp.xyz);
            vec2 uv=vec2(fract(atan(dir.x,-dir.z)*.159154943+1.),asin(clamp(dir.y,-1.,1.))*.318309886+.5);
            float brush=textureLod(rub_depth,(uv*vec2(144.,72.)+.5)/vec2(145.,73.),0.).g;
            v_pulp=u_pulp.w*(1.-smoothstep(.08+.23*(1.-v_surface.y),.96,brush));
            VERTEX+=normalize(VERTEX)*v_pulp*(.021+.093*(1.-v_surface.y));
        }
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
    vec3 reflection=vec3(0.);
    float occlusion=1.;
    if (u_fruit.x<0.5){
        float f=clamp(.34*low+.27*mid+.18*grain+u_fruit.y*.64-.25,0.,1.);
        c=mix(vec3(.028,.101,.008),vec3(.56,.615,.105),f);
        // Unripe young husk looks brighter emerald-green; ripe husk shifts toward warm yellow-green
        c=mix(c,vec3(.11,.36,.038),u_ripe.z*.38);
        c=mix(c,vec3(.62,.37,.054),.42*smoothstep(.57,.84,low+u_fruit.y*.1)*(1.-u_ripe.z*.65));
        float freckles=smoothstep(.77,.91,field(p*36.0)+.075*pore)*u_fruit.z*.45;
        // Localized dark bruise on the exact same back region as internal yinpi!
        float bruiseZone=smoothstep(.23,.48,.27*v_pos.z+.17*v_pos.x-.15*v_pos.y+.18*low+.10*mid);
        float bruise=u_ripe.x*bruiseZone;
        c=mix(c,vec3(.058,.024,.003),clamp(freckles+.82*bruise,0.,1.));
        // Localized insect entry pinhole on the exact same back spot as internal wormhole!
        if(u_ripe.y>.5 && v_pos.z>.45){
            float pinDist=length(v_pos.xy-vec2(.34,.14))+.008*grain;
            float rimStain=1.-smoothstep(.028,.075,pinDist);
            float pinCore=1.-smoothstep(.010,.026,pinDist);
            c=mix(c,vec3(.088,.038,.006),rimStain*.82);
            c=mix(c,vec3(.008,.004,.002),pinCore*.98);
        }
        c+=smoothstep(.933,.996,pore)*smoothstep(.36,.85,grain)*.15;
        float stem=1.-smoothstep(.02,.18,length(v_pos.xz));
        c=mix(c,vec3(.11,.038,.005),stem);
        c*=.77+grain*.34+pore*.14;
        if(UV.x>.15 || v_surface.x>.035){
            float face=max(UV.x,.18+.82*v_surface.x);
            float depth=smoothstep(.21,1.,face);
            float fibers=field(vec3(p.x*120.,p.y*23.,p.z*120.));
            float edge=smoothstep(.21,.31,face+grain*.034);
            vec3 tissue=mix(vec3(.29,.42,.047),vec3(.79,.73,.31),edge);
            tissue=mix(tissue,vec3(.51,.39,.087),smoothstep(.10,.97,depth));
            c=tissue*(.61+.32*fibers+.24*mid+.15*pore);
            occlusion=1.-.36*depth;
            k=.50+.50*k;
            if(v_surface.x>.035){
                N=wallNormal.z>0.?-wallNormal:wallNormal;
                k=.43+.57*max(0.,dot(N,L));
                rim*=.28;
            }
            spec=.18;
        }
    } else if(u_fruit.x<1.5){
        float a=v_surface.y;
        // Recessed attachment scar at the foot, between the converging rails.
        float navel=length((v_pos.xz-vec2(.012,0.))*vec2(1.45,.82))+.014*(mid-.5);
        if(u_study.x==5.) navel=.72*abs(v_pos.x-.012)+.54*abs(v_pos.z);
        if(u_study.x==9.) navel=length(v_pos.xz*vec2(1.98,.59));
        float socket=1.-smoothstep(.035,.115,navel);
        if(v_pos.y<-.45) a*=1.-socket*(u_shape.w==2.?.84:.52);
        // The seam mask follows the nearest suture, including three/four ribs and the
        // short one. Resolve fine parallel fibres only while they span pixels.
        float rail=1.-smoothstep(.18,.35,v_surface.z);
        float strand=v_surface.z*88.+2.9*mid+1.4*low+.45*grain;
        float fineness=1.-smoothstep(2.,5.,abs(dFdx(strand))+abs(dFdy(strand)));
        float striation=rail*fineness*(.72*sin(strand)+.28*sin(strand*1.63+low));
        // Short secondary lines inherit the direction of the parent fold.
        // Attenuate where a line would project to less than a couple of pixels.
        float run=71.*v_pos.y+6.*a+8.*mid+7.*low+5.8*sin(5.*v_pos.x+3.*v_pos.z+3.*low);
        float lod=1.-smoothstep(1.8,5.5,abs(dFdx(run))+abs(dFdy(run)));
        float thread=lod*(.72*sin(run)+.28*sin(run*1.89+1.4*grain))*(1.-rail);
        float mark=mix(thread,striation,rail);
        vec3 tx=dFdx(VERTEX),ty=dFdy(VERTEX);
        vec3 u=cross(ty,n),v=cross(n,tx);
        float det=dot(tx,u);
        vec3 gradient=sign(det)*(dFdx(mark)*u+dFdy(mark)*v)/max(abs(det),.00007);
        // A large soft key catches the slopes while the rounded body provides
        // diffuse fill. Preserve darker pores without burning the whole furrow.
        vec3 bodyNormal=normalize(MODEL_NORMAL_MATRIX*normalize(v_pos));
        float wet=u_care.x;
        float crest=smoothstep(.26,.82,a);
        float play=u_care.y;
        float brushing=u_care.z;
        float worn=mix(brushing,play,crest);
        float level=clamp(worn+(.08*mid+.05*low-.065)*sin(worn*3.14159),0.,1.);
        float glazed=smoothstep(.12,1.,worn);
        float lightness=clamp(.65*a+.154*mid+.126*low+.07*rail+.072*striation,0.,1.);
        vec3 raw=mix(vec3(.237,.071,.021),vec3(.925,.415,.193),lightness);
        vec3 fresh=mix(vec3(.244,.068,.016),vec3(.91,.386,.132),lightness);
        c=mix(raw,fresh,wet);
        if(u_ripe.w>.5 && u_ripe.w<1.5){
            // Unripe half-mature shell: pale chalky yellow-white, duller luster
            c=mix(c,vec3(.88,.84,.64),.52);
            glazed*=.35;
        }else if(u_ripe.w>1.5){
            // Hollow pithy seed (糠籽): pale dry ash-tan, lifeless matte surface
            c=mix(c,vec3(.66,.61,.50),.68);
            glazed*=.12;
        }
        // 4 authentic Wenwan patina palettes selected via u_ripe.x:
        // 0 = 鸡油黄 (Chicken-oil Honey Yellow), 1 = 牛津红 (Translucent Oxblood/Tendon Red),
        // 2 = 玛瑙枣红 (Agate Jujube Red / Glass Base), 3 = 紫檀老棕 (Aged Rosewood/Agarwood Brown)
        float st=u_ripe.x;
        vec3 s1Lo,s1Hi,s2Lo,s2Hi,s3Lo,s3Hi;
        if(st<.5){
            // 鸡油黄：温润姜黄 → 鸡油老蜜蜡
            s1Lo=vec3(.36,.17,.035); s1Hi=vec3(.95,.62,.16);
            s2Lo=vec3(.31,.13,.020); s2Hi=vec3(.90,.50,.090);
            s3Lo=vec3(.24,.088,.012); s3Hi=vec3(.82,.38,.055);
        }else if(st<1.5){
            // 牛津红：鲜活橘红 → 通透油润牛津红（红中透暖琥珀光，绝不发死黑）
            s1Lo=vec3(.33,.11,.025); s1Hi=vec3(.92,.38,.090);
            s2Lo=vec3(.25,.058,.015); s2Hi=vec3(.82,.22,.045);
            s3Lo=vec3(.17,.030,.010); s3Hi=vec3(.68,.125,.028);
        }else if(st<2.5){
            // 玛瑙枣红：深沉枣褐 → 冷瓷玻璃底玛瑙枣红
            s1Lo=vec3(.26,.075,.022); s1Hi=vec3(.78,.28,.075);
            s2Lo=vec3(.17,.032,.012); s2Hi=vec3(.58,.12,.036);
            s3Lo=vec3(.10,.016,.009); s3Hi=vec3(.42,.062,.024);
        }else{
            // 紫檀老棕：栗褐古铜 → 沉香老紫檀棕（微透紫红老包浆韵）
            s1Lo=vec3(.23,.085,.040); s1Hi=vec3(.68,.33,.145);
            s2Lo=vec3(.14,.042,.022); s2Hi=vec3(.46,.17,.074);
            s3Lo=vec3(.085,.024,.017); s3Hi=vec3(.32,.092,.048);
        }
        c=mix(c,mix(s1Lo,s1Hi,lightness),smoothstep(.0,.32,level));
        c=mix(c,mix(s2Lo,s2Hi,lightness),smoothstep(.27,.72,level));
        c=mix(c,mix(s3Lo,s3Hi,lightness),smoothstep(.65,1.,level));
        c*=mix(vec3(1.08,1.14,1.11),vec3(.83,.70,.61),u_fruit.y);
        float fibers=field(p*vec3(62.,21.,57.)+mid*1.9);
        float pinholes=smoothstep(.67,.84,fibers+.12*grain);
        c*=1.-(.21-.095*glazed-.058*u_study.z)*pinholes;
        // Fine skin smooths the pores, while oil deepens the colour and
        // broadens warm highlights. Neither changes the recorded patina.
        float rawShell=(1.-glazed*.78)*(1.-wet*.55);
        c*=vec3(1.)+rawShell*(u_study.w*vec3(.035,-.057,-.13)+u_study.z*vec3(.036,.015,-.018));
        c*=.9+.16*mid+.09*(fibers-.5);
        occlusion=.31+.69*smoothstep(.02,.76,a);
        N=normalize(mix(n,bodyNormal,.089+glazed*.109)+(.060-.042*glazed)*(vec3(grain,fibers,mid)-.5)
            -gradient*(.0027-.0022*glazed));
        float large=clamp(.38+.62*dot(bodyNormal,L),0.,1.);
        k=.61*max(0.,dot(N,L))+.39*large;
        rim=max(0.,dot(N,normalize(vec3(.72,.68,.44))));
        fres=1.-clamp(dot(N,V),0.,1.);
        float trans=clamp(u_ripe.y,.45,1.);
        float sheen=.125+.51*wet+(.44+.48*trans)*glazed;
        sheen+=rawShell*(.16*max(u_study.z,0.)+.15*max(u_study.w,0.)+.055*min(0.,u_study.z+u_study.w));
        float shine=(.34+.66*large)*(.21+.79*crest);
        // Elongated window reflection and a softer, warm edge from the other side.
        vec3 K=normalize(vec3(-.38+.14*u_care.w,.42,-.84));
        vec3 Q=normalize(vec3(.77,.14,-.62));
        float facing=max(0.,dot(N,K));
        float glassSharp=1.+trans*.45*glazed;
        float softbox=pow(facing,(15.+14.*glazed)*glassSharp);
        float window=pow(facing,(58.+53.*glazed)*glassSharp)*(.35+.65*smoothstep(.0,.065,abs(N.x-K.x+.026)));
        float edge=pow(max(0.,dot(N,Q)),43.);
        reflection=shine*sheen*(vec3(1.,.91,.79)*(.30*softbox+.84*window)+vec3(1.,.68,.39)*.53*edge);
        // Variety-dependent jade/glass translucency subsurface glow along thin rims & crests!
        vec3 jadeTint=st<.5?vec3(1.,.66,.18):st<1.5?vec3(1.,.46,.12):st<2.5?vec3(.96,.24,.09):vec3(.72,.38,.18);
        float sss=pow(fres,2.25)*glazed*trans*(.38+.62*crest);
        reflection+=jadeTint*(pow(rim,3.)*(.09+.21*sheen)*crest + .48*sss);
        c+=jadeTint*(.11*glazed*trans*crest);
        float touch=1.-smoothstep(.04,.42,length(normalize(v_pos)-u_touch.xyz));
        reflection+=u_touch.w*touch*vec3(.19,.116,.041)*(.46+.54*crest);
        spec=0.;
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
        // Fine grain follows the item's recorded pattern, visible on aligned pairs.
        float tracery=sin(27.*d.y+7.*sin(4.*d.x+low)+4.*mid);
        if(u_finish.w>1.5) tracery=sin(15.*mid+4.5*low+grain);
        if(u_finish.w>2.5) tracery=sin(62.*d.x+43.*d.y+12.*mid);
        if(u_finish.w>3.5) tracery=sin(21.*d.x+7.*sin(5.*d.y)+3.*mid);
        c*=.952+grain*.065+.028*pore+(.046-.031*glazed)*tracery*(1.-rail)+(.132-.105*glazed)*mark;
        c*=1.-.24*rail*(1.-smoothstep(.006,.032,v_surface.z));
        c*=1.-.21*rail*exp(-pow(abs(v_surface.z-.156)*47.,2.));
        if(v_pos.y<-.45) c*=1.-.67*(1.-smoothstep(.012,.056,navel));
        // Wet husk clumps bridge the furrows. Brush strokes remove them in local space.
        if(v_pulp>.002){
            float clump=field(p*6.7)*.55+.18*mid+.18*low+.09*grain;
            float fibre=field(vec3(p.x*96.,p.y*15.,p.z*76.)+mid*1.45);
            float coat=smoothstep(.29,.56,v_pulp*(clump+.45*(1.-a)+.14*fibre-.30*a));
            vec3 pulp=mix(vec3(.066,.075,.004),vec3(.54,.46,.104),clamp(.32*grain+.68*clump+.38*fibre-.14,0.,1.));
            pulp+=vec3(.17,.16,.049)*smoothstep(.66,.89,fibre);
            c=mix(c,pulp,coat);
            reflection*=1.-coat;
            occlusion=mix(occlusion,.78+.21*clump,coat);
            k=mix(k,.36+.62*max(0.,dot(normalize(MODEL_NORMAL_MATRIX*v_pos),L)),coat*.72);
            spec=mix(spec,.18,coat);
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
    color+=c*vec3(.96,.71,.38)*rim*.86*occlusion;
    color+=pow(max(0.,dot(N,H)),28.)*spec*warm*(.26+grain);
    if(u_fruit.x>.5 && u_fruit.x<1.5){
        color+=c*vec3(.125,.107,.092)*occlusion+reflection;
        color+=vec3(.98,.66,.36)*pow(fres,4.)*.048*occlusion;
    }else{
        color+=vec3(.96,.69,.37)*pow(rim,4.)*.23+vec3(.44,.37,.2)*pow(clamp(fres,0.,1.),4.)*.21;
    }
    float glint=1.-smoothstep(.0,.19,abs(v_pos.x-.42*v_pos.y-u_finish.y));
    if(u_fruit.x>3.5){color=knifeSurface(v_pos,n,UV);}
    ALBEDO=color+vec3(1.,.72,.32)*glint*u_finish.z*.55;
}
