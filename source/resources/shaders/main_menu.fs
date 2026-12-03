#version 330

in vec2 fragTexCoord;
in vec4 fragColor;
out vec4 finalColor;

uniform float uTime;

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

float segmentDistance(vec2 p, vec2 a, vec2 b)
{
    vec2 pa = p - a;
    vec2 ba = b - a;
    float h = clamp(dot(pa, ba) / max(dot(ba, ba), 0.00001), 0.0, 1.0);
    return length(pa - ba * h);
}

// Distance field for the tree's wireframe. Coordinates are normalized UVs.
float treeDistance(vec2 p, float sway)
{
    // The whole canopy moves gently, with more movement near the fine tips.
    p.x += sway * (0.25 + 0.75 * p.y);

    float d = 10.0;
    // Trunk and primary limbs.
    d = min(d, segmentDistance(p, vec2(0.50, 1.08), vec2(0.50, 0.66)));
    d = min(d, segmentDistance(p, vec2(0.50, 0.78), vec2(0.34, 0.53)));
    d = min(d, segmentDistance(p, vec2(0.50, 0.78), vec2(0.67, 0.49)));
    d = min(d, segmentDistance(p, vec2(0.50, 0.66), vec2(0.20, 0.39)));
    d = min(d, segmentDistance(p, vec2(0.50, 0.66), vec2(0.81, 0.34)));
    d = min(d, segmentDistance(p, vec2(0.34, 0.53), vec2(0.12, 0.31)));
    d = min(d, segmentDistance(p, vec2(0.34, 0.53), vec2(0.38, 0.25)));
    d = min(d, segmentDistance(p, vec2(0.67, 0.49), vec2(0.61, 0.22)));
    d = min(d, segmentDistance(p, vec2(0.67, 0.49), vec2(0.91, 0.25)));
    d = min(d, segmentDistance(p, vec2(0.20, 0.39), vec2(0.06, 0.17)));
    d = min(d, segmentDistance(p, vec2(0.20, 0.39), vec2(0.29, 0.15)));
    d = min(d, segmentDistance(p, vec2(0.81, 0.34), vec2(0.72, 0.12)));
    d = min(d, segmentDistance(p, vec2(0.81, 0.34), vec2(0.97, 0.12)));
    d = min(d, segmentDistance(p, vec2(0.38, 0.25), vec2(0.31, 0.08)));
    d = min(d, segmentDistance(p, vec2(0.61, 0.22), vec2(0.57, 0.06)));
    // Fine twigs extending from the outer branches.
    d = min(d, segmentDistance(p, vec2(0.12, 0.31), vec2(0.03, 0.27)));
    d = min(d, segmentDistance(p, vec2(0.29, 0.15), vec2(0.22, 0.07)));
    d = min(d, segmentDistance(p, vec2(0.72, 0.12), vec2(0.78, 0.04)));
    d = min(d, segmentDistance(p, vec2(0.97, 0.12), vec2(0.99, 0.04)));
    return d;
}

float tipGlow(vec2 p, vec2 tip, float radius)
{
    float d = length(p - tip);
    return exp(-d * d / max(radius * radius, 0.00001));
}

void main()
{
    vec2 uv = fragTexCoord;
    float time = uTime;
    float slowTime = time * 0.45;

    vec3 color = mix(vec3(0.012, 0.006, 0.026),
                     vec3(0.035, 0.012, 0.065),
                     smoothstep(0.0, 1.0, uv.y));

    // Low-contrast drifting light behind the canopy.
    vec2 bloomA = vec2(0.20 + 0.07 * sin(slowTime * 0.7), 0.34);
    vec2 bloomB = vec2(0.82 + 0.05 * cos(slowTime * 0.6), 0.56);
    float ambientA = exp(-dot((uv - bloomA) * vec2(1.0, 1.1),
                              (uv - bloomA) * vec2(1.0, 1.1)) * 9.0);
    float ambientB = exp(-dot((uv - bloomB) * vec2(1.0, 1.2),
                              (uv - bloomB) * vec2(1.0, 1.2)) * 10.0);
    color += ambientA * vec3(0.035, 0.012, 0.075);
    color += ambientB * vec3(0.012, 0.025, 0.070);

    float sway = sin(time * 0.72) * 0.012 + sin(time * 1.13 + 1.4) * 0.006;

    // Electrical activity gathers around the outer branch tips.
    float tips = 0.0;
    tips += tipGlow(uv, vec2(0.03 + sway, 0.27), 0.075);
    tips += tipGlow(uv, vec2(0.22 + sway, 0.07), 0.070);
    tips += tipGlow(uv, vec2(0.31 + sway, 0.08), 0.065);
    tips += tipGlow(uv, vec2(0.57 + sway, 0.06), 0.070);
    tips += tipGlow(uv, vec2(0.78 + sway, 0.04), 0.075);
    tips += tipGlow(uv, vec2(0.99 + sway, 0.04), 0.070);
    tips += tipGlow(uv, vec2(0.91 + sway, 0.25), 0.065);

    float electricalPulse = 0.5 + 0.5 * sin(time * 3.2 + tips * 2.0);
    float localNoise = noise2d(uv * vec2(34.0, 22.0) + vec2(time * 2.4, -time * 1.7));
    float distortion = tips * (0.0025 + 0.0045 * electricalPulse)
                     * (0.45 + 0.55 * localNoise);

    // Warp the sample position near the tips to create a rippling electric field.
    vec2 electricUV = uv;
    electricUV.x += sin(uv.y * 95.0 + time * 12.0) * distortion;
    electricUV.y += cos(uv.x * 82.0 - time * 10.0) * distortion * 0.55;

    float d = treeDistance(electricUV, sway);
    float dRed = treeDistance(electricUV + vec2(-0.0045, 0.0008), sway);
    float dBlue = treeDistance(electricUV + vec2(0.0045, -0.0008), sway);

    // Pronounced RGB split: separate red and blue branch fringes around a bright cyan core.
    float redLine = exp(-dRed * 310.0);
    float greenLine = exp(-d * 390.0);
    float blueLine = exp(-dBlue * 310.0);
    float broadBloom = exp(-d * 34.0);
    float tightGlow = exp(-d * 105.0);

    color.r += redLine * 0.42 + broadBloom * 0.075;
    color.g += greenLine * 0.58 + broadBloom * 0.105;
    color.b += blueLine * 0.72 + broadBloom * 0.17;
    color += tightGlow * vec3(0.055, 0.16, 0.22);

    // Electrical arcs flicker outward from the branch tips.
    float arcWave = abs(sin((uv.x * 58.0 + uv.y * 91.0) + time * 13.0
                            + localNoise * 5.0));
    float arc = smoothstep(0.965, 1.0, arcWave) * tips;
    float arcFlicker = 0.35 + 0.65 * sin(time * 17.0 + localNoise * 9.0) * 0.5 + 0.325;
    color += arc * arcFlicker * vec3(0.10, 0.52, 0.85);

    // Strong tip bloom simulates light bleeding into nearby pixels.
    float tipBloom = tips * (0.35 + 0.65 * electricalPulse);
    color += tipBloom * vec3(0.12, 0.38, 0.62);
    color += pow(max(tipBloom, 0.0), 2.0) * vec3(0.24, 0.55, 0.72);

    // Small independent glints at the terminal twigs.
    float glint = 0.0;
    glint += tipGlow(uv, vec2(0.03 + sway, 0.27), 0.010);
    glint += tipGlow(uv, vec2(0.22 + sway, 0.07), 0.009);
    glint += tipGlow(uv, vec2(0.57 + sway, 0.06), 0.010);
    glint += tipGlow(uv, vec2(0.78 + sway, 0.04), 0.010);
    glint += tipGlow(uv, vec2(0.99 + sway, 0.04), 0.009);
    color += glint * (0.45 + 0.55 * electricalPulse) * vec3(0.48, 0.82, 1.0);

    // Sparse background particles.
    vec2 grid = uv * vec2(88.0, 54.0);
    vec2 cell = floor(grid);
    vec2 local = fract(grid) - 0.5;
    float rnd = hash21(cell);
    vec2 offset = vec2(hash21(cell + 13.1), hash21(cell + 31.7)) - 0.5;
    float starD = length(local - offset * 0.65);
    float star = (1.0 - smoothstep(0.015, 0.05, starD)) * step(0.995, rnd);
    star *= 0.25 + 0.75 * (0.5 + 0.5 * sin(time * 1.8 + rnd * 6.2831));
    color += star * vec3(0.16, 0.22, 0.32);

    // Keep menu edges dark enough for readable title and buttons.
    float vignette = 1.0 - 0.20 * smoothstep(0.32, 0.88, length((uv - 0.5) * vec2(1.45, 1.0)));
    color *= vignette;

    finalColor = vec4(clamp(color, 0.0, 1.0), 1.0) * fragColor;
}
