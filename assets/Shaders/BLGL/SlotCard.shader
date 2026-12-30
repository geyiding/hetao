shader_type spatial;
render_mode shading_model_unlit, cull_disabled;
uniform sampler2D card_tex : filter_linear;
uniform vec4 u_card = vec4(0.0, 0.0, 0.0, 0.0); // x = selected (0 or 1), y = isPair (0 or 1)
void fragment(){
    vec3 c = texture(card_tex, UV).rgb;
    // Soft contact shadow right underneath the centered full-size 3D walnut.
    vec2 sc = u_card.y > 0.5 ? vec2(0.50, 0.72) : vec2(0.50, 0.74);
    vec2 d = (UV - sc) / (u_card.y > 0.5 ? vec2(0.36, 0.16) : vec2(0.28, 0.14));
    float shadow = 0.42 * exp(-2.2 * dot(d, d));
    c *= (1.0 - shadow);
    // Subtle warm boost when selected.
    c *= mix(0.92, 1.12, u_card.x);
    ALBEDO = c;
}
