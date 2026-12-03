#version 330

in vec2 fragTexCoord;
in vec4 fragColor;
out vec4 finalColor;

uniform sampler2D texture0;
uniform vec2 resolution;
uniform float aberration;

void main()
{
    vec2 offset = vec2(aberration / resolution.x, 0.0);
    vec4 center = texture(texture0, fragTexCoord);
    float red = texture(texture0, fragTexCoord + offset).r;
    float blue = texture(texture0, fragTexCoord - offset).b;
    finalColor = vec4(red, center.g, blue, center.a) * fragColor;
}
