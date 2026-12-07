#version 330

in vec2 fragTexCoord;
in vec4 fragColor;
out vec4 finalColor;

uniform sampler2D texture0;
uniform float uTime;
uniform vec2 uResolution;

float hash21(vec2 p)
{
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

float noise2d(vec2 p)
{
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float a = hash21(i);
    float b = hash21(i + vec2(1.0, 0.0));
    float c = hash21(i + vec2(0.0, 1.0));
    float d = hash21(i + vec2(1.0, 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void main()
{
    vec2 uv = fragTexCoord;
    vec2 pixel = 1.0 / max(uResolution, vec2(1.0));
    vec4 source = texture(texture0, uv);
    vec3 base = source.rgb;

    // Pull a tiny amount of red/cyan separation from the bright branch pixels.
    // This is deliberately restrained; it enhances the hand-drawn canopy rather
    // than replacing it with a synthetic tree or blurring the menu composition.
    vec3 split = vec3(
        texture(texture0, uv - vec2(pixel.x * 1.15, 0.0)).r,
        base.g,
        texture(texture0, uv + vec2(pixel.x * 1.15, 0.0)).b
    );
    float luminance = dot(base, vec3(0.2126, 0.7152, 0.0722));
    float branchMask = smoothstep(0.055, 0.24, luminance);
    vec3 color = mix(base, split, 0.13 * branchMask);

    // A compact four-tap bloom catches bright branch edges and sparkle cores.
    vec3 bloom = vec3(0.0);
    bloom += texture(texture0, uv + vec2(pixel.x * 2.2, 0.0)).rgb;
    bloom += texture(texture0, uv - vec2(pixel.x * 2.2, 0.0)).rgb;
    bloom += texture(texture0, uv + vec2(0.0, pixel.y * 2.2)).rgb;
    bloom += texture(texture0, uv - vec2(0.0, pixel.y * 2.2)).rgb;
    bloom *= 0.25;
    float bloomMask = smoothstep(0.075, 0.34,
        dot(bloom, vec3(0.2126, 0.7152, 0.0722)));
    color += bloom * bloomMask * vec3(0.035, 0.048, 0.075);

    // Slow ambient light drifts through the clearing, strongest away from the UI.
    float drift = uTime * 0.055;
    vec2 hazeA = vec2(0.16 + 0.035 * sin(drift), 0.42);
    vec2 hazeB = vec2(0.86 + 0.04 * cos(drift * 0.83), 0.63);
    float haze = exp(-dot((uv - hazeA) * vec2(1.0, 1.15),
                          (uv - hazeA) * vec2(1.0, 1.15)) * 8.0);
    haze += exp(-dot((uv - hazeB) * vec2(1.0, 1.2),
                     (uv - hazeB) * vec2(1.0, 1.2)) * 9.0);
    color += haze * vec3(0.007, 0.018, 0.032);

    // Fine animated grain and a slow scan shimmer add a little shader character
    // while leaving the central title/button area clean and readable.
    float grain = noise2d(uv * uResolution * 0.42 + vec2(uTime * 2.0, -uTime)) - 0.5;
    color += grain * 0.006;
    float scan = 0.5 + 0.5 * sin(uv.y * uResolution.y * 0.34 - uTime * 0.8);
    color += (scan - 0.5) * 0.004 * vec3(0.45, 0.75, 1.0);

    // Keep the open centre dark and high contrast for the original menu layout.
    float edge = length((uv - 0.5) * vec2(1.42, 1.0));
    float vignette = 1.0 - 0.15 * smoothstep(0.34, 0.9, edge);
    color *= vignette;

    finalColor = vec4(clamp(color, 0.0, 1.0), source.a) * fragColor;
}
