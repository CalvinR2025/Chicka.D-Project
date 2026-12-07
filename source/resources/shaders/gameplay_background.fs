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

float valueNoise2(vec2 p)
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

float fbm(vec2 p)
{
    float value = 0.0;
    float amplitude = 0.5;
    for (int i = 0; i < 4; i++)
    {
        value += amplitude * valueNoise2(p);
        p = p * 2.03 + vec2(17.1, 9.2);
        amplitude *= 0.5;
    }
    return value;
}

void main()
{
    vec2 uv = fragTexCoord;
    float t = uTime;

    // Slow, broad distortions give the whole field a gentle sway.
    vec2 p = uv;
    p.x += 0.022 * sin(uv.y * 7.0 + t * 0.19)
         + 0.009 * sin(uv.y * 21.0 - t * 0.13);
    p.y += 0.014 * sin(uv.x * 8.5 - t * 0.16)
         + 0.005 * sin(uv.x * 23.0 + t * 0.11);

    float cloudA = fbm(p * vec2(4.2, 3.4) + vec2(t * 0.018, -t * 0.013));
    float cloudB = fbm(p * vec2(8.0, 5.0) + vec2(-t * 0.012, t * 0.017));

    // Midnight purple base with a visible plum-to-violet depth gradient.
    vec3 color = mix(vec3(0.018, 0.006, 0.045),
                     vec3(0.075, 0.014, 0.105),
                     smoothstep(0.05, 0.98, uv.y));
    color += vec3(0.022, 0.006, 0.034) * cloudA;
    color += vec3(0.008, 0.006, 0.020) * cloudB;

    // Thin white horizontal bands, with offset magenta/cyan glow and slow sway.
    float bandWarp = fbm(p * vec2(3.4, 7.2) + vec2(t * 0.025, -t * 0.018));
    float bandPhase = p.y * 7.0
                    + 0.28 * sin(p.x * 5.3 + t * 0.12)
                    + 0.13 * sin(p.x * 13.0 - t * 0.095)
                    + (bandWarp - 0.5) * 0.34;
    float bandDistance = abs(fract(bandPhase + 0.5) - 0.5);
    float bandCore = 1.0 - smoothstep(0.0022, 0.0062, bandDistance);
    float bandGlow = 1.0 - smoothstep(0.006, 0.052, bandDistance);
    float bandWide = 1.0 - smoothstep(0.018, 0.115,
                                      abs(fract(bandPhase + 0.47) - 0.5));

    color += bandWide * vec3(0.055, 0.010, 0.085);
    color += bandGlow * vec3(0.105, 0.025, 0.16);
    color += bandGlow * vec3(0.008, 0.075, 0.11);
    color += bandCore * vec3(0.48, 0.50, 0.62);

    // Offset spectral fringes make the white bands read as luminous, not flat.
    float magentaPhase = p.y * 7.0 + 0.28 * sin(p.x * 5.3 + t * 0.12) + 0.145;
    float cyanPhase = p.y * 7.0 + 0.28 * sin(p.x * 5.3 + t * 0.12) - 0.145;
    float magentaFringe = 1.0 - smoothstep(0.004, 0.025,
                                  abs(fract(magentaPhase + 0.5) - 0.5));
    float cyanFringe = 1.0 - smoothstep(0.004, 0.025,
                                  abs(fract(cyanPhase + 0.5) - 0.5));
    color += magentaFringe * vec3(0.13, 0.008, 0.095);
    color += cyanFringe * vec3(0.006, 0.075, 0.12);

    // Branching fractal filaments. Two folded sine fields cross and split like
    // fine glowing roots; fbm warps their branches so they do not look tiled.
    vec2 q = (p - 0.5) * vec2(1.7, 1.2);
    float warpA = fbm(q * 7.0 + vec2(t * 0.025, -t * 0.02));
    float warpB = fbm(q * 15.0 - vec2(t * 0.018, t * 0.024));
    float branchA = abs(sin((q.x * 17.0
                           + sin(q.y * 8.5 + t * 0.10) * 1.35
                           + (warpA - 0.5) * 5.0) * 3.14159));
    float branchB = abs(sin((q.y * 21.0 - q.x * 11.0
                           + sin(q.x * 7.0 - t * 0.08) * 1.05
                           + (warpB - 0.5) * 4.0) * 3.14159));
    float branchC = abs(sin((q.x * 31.0 + q.y * 16.0
                           + sin(q.y * 13.0 + t * 0.07) * 0.72
                           + (warpA + warpB - 1.0) * 3.5) * 3.14159));
    float veins = max(1.0 - smoothstep(0.035, 0.17, branchA),
                  max((1.0 - smoothstep(0.025, 0.15, branchB)) * 0.78,
                      (1.0 - smoothstep(0.018, 0.115, branchC)) * 0.52));
    float pulse = 0.70 + 0.30 * sin(t * 0.85 + warpA * 7.0 + q.x * 3.0);
    color += veins * pulse * vec3(0.032, 0.007, 0.060);
    color += veins * veins * pulse * vec3(0.010, 0.075, 0.11);
    color += veins * veins * pulse * vec3(0.070, 0.010, 0.055);

    // Large, softly moving cyan and magenta blooms sit behind the filaments.
    vec2 cyanCenter = vec2(0.18 + 0.055 * sin(t * 0.13),
                           0.43 + 0.035 * cos(t * 0.11));
    vec2 magentaCenter = vec2(0.82 + 0.045 * cos(t * 0.12),
                              0.62 + 0.040 * sin(t * 0.10));
    float cyanBloom = exp(-dot(p - cyanCenter, p - cyanCenter) * 12.0);
    float magentaBloom = exp(-dot(p - magentaCenter, p - magentaCenter) * 13.0);
    color += cyanBloom * vec3(0.006, 0.055, 0.09);
    color += magentaBloom * vec3(0.075, 0.005, 0.050);

    // Subtle, sparse glints on the moving bands.
    vec2 cell = floor(uv * vec2(100.0, 60.0));
    vec2 local = fract(uv * vec2(100.0, 60.0)) - 0.5;
    float randomValue = hash21(cell);
    float star = (1.0 - smoothstep(0.012, 0.045, length(local)))
               * step(0.999, randomValue);
    star *= 0.45 + 0.55 * sin(t * 1.05 + randomValue * 6.2831);
    color += star * vec3(0.38, 0.48, 0.70) * 0.18;

    float vignette = 1.0 - 0.08 * smoothstep(0.30, 0.92,
                              length((uv - 0.5) * vec2(1.3, 1.0)));
    finalColor = vec4(clamp(color * vignette, 0.0, 1.0), 1.0) * fragColor;
}
