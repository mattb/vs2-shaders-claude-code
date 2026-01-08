/*
{
    "author": "",
    "color": "steelblue",
    "movement": true,
    "parameters": [
        {
            "default": 0.5,
            "name": "warpSpeed"
        },
        {
            "default": 0.5,
            "name": "warpFreq"
        },
        {
            "default": 0.5,
            "name": "warpAmp"
        },
        {
            "default": 0.5,
            "name": "bumpStrength"
        },
        {
            "default": 0.5,
            "name": "lightSpeed"
        },
        {
            "default": 0.5,
            "name": "specular"
        }
    ],
    "url": "https://www.shadertoy.com/view/ldSGWh",
    "uuid": "a3f7c2d1-8e4b-4f9a-b6c5-1d2e3f4a5b6c"
}
*/

#ifdef GL_ES
precision highp float;
#endif

// Map parameters to useful ranges
float speed = 0.1 + warpSpeed * 2.0;
float freq = 2.0 + warpFreq * 4.0;
float amp = 0.2 + warpAmp * 0.8;
float bumpFactor = 0.01 + bumpStrength * 0.15;
float lSpeed = 0.2 + lightSpeed * 2.0;
float specPow = 4.0 + specular * 24.0;

// Warp function - sinusoidal feedback layers
vec2 W(vec2 p) {
    p = (p + 3.0) * freq;
    float t = time * speed;

    for (int i = 0; i < 3; i++) {
        p += cos(p.yx * 3.0 + vec2(t, 1.57)) / 3.0 * amp;
        p += sin(p.yx + t + vec2(1.57, 0.0)) / 2.0 * amp;
        p *= 1.3;
    }

    // Jitter to reduce high-frequency aliasing
    p += fract(sin(p + vec2(13.0, 7.0)) * 5e5) * 0.03 - 0.015;

    return mod(p, 2.0) - 1.0;
}

// Bump function - returns surface height
float bumpFunc(vec2 p) {
    return length(W(p)) * 0.7071;
}

// Smooth fractional for procedural color
vec3 smoothFract(vec3 x) {
    x = fract(x);
    return min(x, x * (1.0 - x) * 12.0);
}

void main(void) {
    // Aspect-corrected centered UV
    float div = resolution.y / resolution.x;
    vec2 uv = (texCoord - 0.5) * vec2(1.0, div);

    // Vector setup
    vec3 sp = vec3(uv, 0.0);
    vec3 rd = normalize(vec3(uv, 1.0));
    vec3 lp = vec3(cos(time * lSpeed) * 0.5, sin(time * lSpeed) * 0.2, -1.0);
    vec3 sn = vec3(0.0, 0.0, -1.0);

    // Bump mapping - perturb the normal
    vec2 eps = vec2(4.0 / resolution.y, 0.0);

    float f = bumpFunc(sp.xy);
    float fx = bumpFunc(sp.xy - eps.xy);
    float fy = bumpFunc(sp.xy - eps.yx);

    fx = (fx - f) / eps.x;
    fy = (fy - f) / eps.x;
    sn = normalize(sn + vec3(fx, fy, 0.0) * bumpFactor);

    // Lighting
    vec3 ld = lp - sp;
    float lDist = max(length(ld), 0.0001);
    ld /= lDist;

    float atten = 1.0 / (1.0 + lDist * lDist * 0.15);
    atten *= f * 0.9 + 0.1;

    // Diffuse
    float diff = max(dot(sn, ld), 0.0);
    diff = pow(diff, 4.0) * 0.66 + pow(diff, 8.0) * 0.34;

    // Specular
    float spec = pow(max(dot(reflect(-ld, sn), -rd), 0.0), specPow);

    // Procedural texture color using warp and VS2 color
    vec2 wp = W(sp.xy);
    vec3 texCol = smoothFract(wp.xyy) * 0.3 + 0.2;
    texCol = mix(texCol, color.rgb, 0.5);
    texCol = smoothstep(0.05, 0.75, pow(texCol, vec3(0.75, 0.8, 0.85)));

    // Final color
    vec3 col = (texCol * (diff * vec3(1.0, 0.97, 0.92) * 2.0 + 0.5) + vec3(1.0, 0.6, 0.2) * spec * 2.0) * atten;

    // Environment reflection
    float ref = max(dot(reflect(rd, sn), vec3(1.0)), 0.0);
    col += col * pow(ref, 4.0) * vec3(0.25, 0.5, 1.0) * 3.0;

    // Gamma correction and output
    vec3 finalCol = sqrt(clamp(col, 0.0, 1.0));
    float brightness = dot(finalCol, vec3(0.333));

    fragColor = vec4(finalCol, alpha * brightness);
}
