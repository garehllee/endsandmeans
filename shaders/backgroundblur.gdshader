shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float blur_amount : hint_range(0.0, 5.0) = 10.0;
// the window may be drawn at a fraction of its size (see core/viewport_fit.gd);
// each halving is one mip level less of blur for the same look
global uniform float world_lod_shift;

void fragment() {
    // Sample the screen texture with a level of detail (LOD) for blurring
    vec3 col = textureLod(screen_texture, SCREEN_UV, max(blur_amount - world_lod_shift, 0.0)).rgb;
    COLOR.rgb = col;
}