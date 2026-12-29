shader_type spatial;
render_mode shading_model_unlit, cull_disabled;
uniform sampler2D market_tex : filter_linear;
uniform vec4 u_shadow = vec4(0.5,0.45,0.21,0.035);
uniform vec4 u_other = vec4(-1.0,0.44,0.11,0.013);
uniform vec4 u_light = vec4(0.0,0.35,0.0,0.0);
float contact(vec2 pos,vec4 s){
    vec2 d = (pos-s.xy)/s.zw;
    return 0.60*exp(-1.6*dot(d,d))+0.34*exp(-7.5*dot(d,d));
}
void fragment(){
    vec2 q=UV;
    vec3 c=texture(market_tex,q).rgb;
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