shader_type spatial;
render_mode shading_model_unlit, cull_disabled;
uniform sampler2D card_tex : filter_linear;
uniform vec4 u_card = vec4(0.0, 0.0, 0.0, 0.0); // x = selected (0 or 1), y = isPair (0 or 1)
void fragment(){
    vec3 c = texture(card_tex, UV).rgb;
    // Soft contact shadow right underneath the 3D walnut so it sits naturally on the brocade card.
    vec2 sc = u_card.y > 0.5 ? vec2(0.50, 0.62) : vec2(0.50, 0.65);
    vec2 d = (UV - sc) / (u_card.y > 0.5 ? vec2(0.32, 0.16) : vec2(0.24, 0.13));
    float shadow = 0.42 * exp(-2.2 * dot(d, d));
    c *= (1.0 - shadow);
    // Subtle warm boost when selected.
    c *= mix(0.92, 1.12, u_card.x);
    ALBEDO = c;
}
