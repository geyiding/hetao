shader_type spatial;
render_mode shading_model_unlit, cull_disabled;
uniform sampler2D market_tex : filter_linear;
uniform vec4 u_scene=vec4(1.,0.,0.,0.);
uniform vec4 u_shadow = vec4(0.5,0.45,0.21,0.035);
uniform vec4 u_other = vec4(-1.0,0.44,0.11,0.013);
uniform vec4 u_light = vec4(0.0,0.35,0.0,0.0);
float contact(vec2 pos,vec4 s){
    vec2 d = (pos-s.xy)/s.zw;
    return 0.60*exp(-1.6*dot(d,d))+0.34*exp(-7.5*dot(d,d));
}
void fragment(){
    vec2 q=UV;
    float split=.458;
    float v=q.y<split?q.y*u_scene.x:mix(split*u_scene.x,1.,(q.y-split)/(1.-split));
    vec3 c=texture(market_tex,vec2(q.x,v)).rgb;
    if(u_scene.z>1.5){
        // Warehouse workbench. An inset jade velvet pad sits under the contact
        // shadow, with a thin double brass lip at the front of the table.
        vec2 uv=(q-vec2(.5,.285))*vec2(1.,1.82);
        c*=.48;
        c=mix(c,vec3(.016,.034,.026),.79*exp(-dot(uv,uv)*5.2));
        c+=vec3(.068,.033,.009)*exp(-dot(uv,uv)*9.);
        vec2 pad=(q-vec2(.5,.478))/vec2(.472,.061);
        float d=length(pad);
        float fiber=fract(sin(dot(floor(q*vec2(510.,950.)),vec2(15.17,63.8)))*1427.1);
        vec3 felt=mix(vec3(.003,.012,.011),vec3(.019,.091,.071),clamp(1.08-.67*d+.25*(fiber-.5),0.,1.));
        float lip=length(pad-vec2(0.,.14));
        float brass=.5+.5*cos(10.*pad.x+pad.y);
        c=mix(c,vec3(.085,.028,.009),1.-smoothstep(1.,1.012,lip));
        c+=vec3(.52,.23,.046)*(.55+.45*brass)*(1.-smoothstep(.0,.021,abs(lip-.991)));
        c=mix(c,felt,1.-smoothstep(.985,1.,d));
        c+=vec3(.91,.49,.112)*(.29+.71*brass)*(1.-smoothstep(.0,.026,abs(d-.984)));
        c+=vec3(.59,.32,.082)*.52*(1.-smoothstep(.0,.012,abs(d-.94)));
    }
    float shade=contact(q,u_shadow)+contact(q,u_other)+contact(vec2(1.0-q.x,q.y),u_other);
    float top=smoothstep(0.005,0.225,q.y);
    float apron=smoothstep(0.50,0.70,q.y);
    float vignette=1.0-0.95*pow(abs(q.x-0.5),2.0);
    c*=mix(0.23,1.0,top)*vignette*(1.0-0.73*apron)*(1.0-clamp(shade,0.0,0.95));
    vec2 p=(q-vec2(.5,u_light.y))*vec2(1.0,2.0);
    float halo=exp(-dot(p,p)*5.0);
    float a=atan(p.y,p.x);
    float ray=pow(0.5+0.5*sin(a*24.0+u_light.z+2.0*sin(7.0*a)),5.0);
    c=c*(1.0-0.63*u_light.x)+vec3(1.0,.51,.085)*(0.55+ray)*halo*u_light.x*1.5;
    ALBEDO=c;
}
