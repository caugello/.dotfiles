#version 300 es
precision mediump float;

in vec2 v_texcoord;
layout(location = 0) out vec4 fragColor;

uniform sampler2D tex;

void main() {
    vec4 pixColor = texture(tex, v_texcoord);

    // static scanlines -- the CRT texture, without the animation tax
    pixColor.rgb *= 0.97 + 0.03 * sin(v_texcoord.y * 1200.0);

    // ultra-faint vignette: corners only, barely-there (was too strong for
    // white webpages -- now it reads as "monitor bezel", not "dirty screen")
    vec2 d = v_texcoord - 0.5;
    float vig = 1.0 - dot(d, d) * 0.25;
    pixColor.rgb *= vig;

    fragColor = pixColor;
}