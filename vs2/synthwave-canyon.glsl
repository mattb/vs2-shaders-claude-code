/*
{
    "author": "",
    "color": "magenta",
    "movement": true,
    "parameters": [
        {
            "default": 0.5,
            "name": "speed"
        },
        {
            "default": 0.5,
            "name": "fftDepth"
        },
        {
            "default": 0.5,
            "name": "fftWave"
        },
        {
            "default": 0.5,
            "name": "sunPulse"
        },
        {
            "default": 0.5,
            "name": "skyReact"
        },
        {
            "default": 0.5,
            "name": "glowAmt"
        }
    ],
    "url": "https://www.shadertoy.com/view/synthwave-canyon",
    "uuid": "c5f9e4d3-1a2b-4c5d-8e7f-3a4b5c6d7e8f"
}
*/

#ifdef GL_ES
precision highp float;
#endif

#define PI 3.141592654

// Parameter mappings
float travelSpeed = 0.1 + speed * 0.4;
float fftDepthAmt = fftDepth * 1.0;
float fftWaveAmt = fftWave * 0.5;
float sunPulseAmt = sunPulse * 0.3;
float skyReactAmt = skyReact * 1.0;
float glowMult = 0.5 + glowAmt * 1.5;

// Audio samples (computed once)
float bassFft;
float midsFft;
float highsFft;

void initAudio() {
    bassFft = texture(fftTex, vec2(0.05, 0.0)).r * 0.5 +
              texture(fftTex, vec2(0.1, 0.0)).r * 0.5;
    midsFft = texture(fftTex, vec2(0.3, 0.0)).r * 0.33 +
              texture(fftTex, vec2(0.4, 0.0)).r * 0.34 +
              texture(fftTex, vec2(0.5, 0.0)).r * 0.33;
    highsFft = (texture(fftTex, vec2(0.7, 0.0)).r +
                texture(fftTex, vec2(0.8, 0.0)).r +
                texture(fftTex, vec2(0.9, 0.0)).r) / 3.0;
}

// HSV to RGB
const vec4 hsv2rgb_K = vec4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
vec3 hsv2rgb(vec3 c) {
    vec3 p = abs(fract(c.xxx + hsv2rgb_K.xyz) * 6.0 - hsv2rgb_K.www);
    return c.z * mix(hsv2rgb_K.xxx, clamp(p - hsv2rgb_K.xxx, 0.0, 1.0), c.y);
}

vec4 alphaBlend(vec4 back, vec4 front) {
    float w = front.w + back.w * (1.0 - front.w);
    vec3 xyz = (front.xyz * front.w + back.xyz * back.w * (1.0 - front.w)) / w;
    return w > 0.0 ? vec4(xyz, w) : vec4(0.0);
}

vec3 alphaBlend(vec3 back, vec4 front) {
    return mix(back, front.xyz, front.w);
}

float mod1(inout float p, float size) {
    float halfsize = size * 0.5;
    float c = floor((p + halfsize) / size);
    p = mod(p + halfsize, size) - halfsize;
    return c;
}

float planex(vec2 p, float w) {
    return abs(p.y) - w;
}

float circle(vec2 p, float r) {
    return length(p) - r;
}

float pmin(float a, float b, float k) {
    float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
    return mix(b, a, h) - k * h * (1.0 - h);
}

float pmax(float a, float b, float k) {
    return -pmin(-a, -b, k);
}

float tanh_approx(float x) {
    float x2 = x * x;
    return clamp(x * (27.0 + x2) / (27.0 + 9.0 * x2), -1.0, 1.0);
}

float hash(float co) {
    return fract(sin(co * 12.9898) * 13758.5453);
}

float hash(vec2 p) {
    float a = dot(p, vec2(127.1, 311.7));
    return fract(sin(a) * 43758.5453123);
}

vec3 postProcess(vec3 col, vec2 q) {
    col = clamp(col, 0.0, 1.0);
    col = pow(col, vec3(1.0 / 2.2));
    col = col * 0.6 + 0.4 * col * col * (3.0 - 2.0 * col);
    col = mix(col, vec3(dot(col, vec3(0.33))), -0.4);
    col *= 0.5 + 0.5 * pow(19.0 * q.x * q.y * (1.0 - q.x) * (1.0 - q.y), 0.7);
    return col;
}

float vnoise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);

    float a = hash(i + vec2(0.0, 0.0));
    float b = hash(i + vec2(1.0, 0.0));
    float c = hash(i + vec2(0.0, 1.0));
    float d = hash(i + vec2(1.0, 1.0));

    float m0 = mix(a, b, u.x);
    float m1 = mix(c, d, u.x);
    float m2 = mix(m0, m1, u.y);

    return m2;
}

float fbm(vec2 p) {
    const float aa = 0.35;
    const float pp = 2.2 - 0.4;

    float sum = 0.0;
    float a = 1.0;

    for (int i = 0; i < 3; ++i) {
        sum += a * vnoise(p);
        a *= aa;
        p *= pp;
    }

    return sum;
}

// Modified height function with FFT
float height(vec2 p, float freqBand, float xPos) {
    // Base terrain
    float base = fbm(p) * smoothstep(0.0, 1.25 + 0.25 * sin(0.5 * p.y), abs(p.x)) - 0.35;

    // FFT depth: each plane reacts to different frequency
    float depthFft = texture(fftTex, vec2(freqBand, 0.0)).r;

    // FFT wave: sample spectrum based on X position for waveform effect
    float waveFft = texture(fftTex, vec2(clamp(abs(xPos) * 2.0, 0.0, 1.0), 0.0)).r;

    return base + depthFft * fftDepthAmt * 0.5 + waveFft * fftWaveAmt * 0.3;
}

vec3 offset(float z) {
    float a = z;
    vec2 p = -0.05 * (vec2(cos(a), sin(a * sqrt(2.0))) + vec2(cos(a * sqrt(0.75)), sin(a * sqrt(0.5))));
    return vec3(p, z);
}

vec3 doffset(float z) {
    float eps = 0.1;
    return 0.5 * (offset(z + eps) - offset(z - eps)) / eps;
}

vec3 ddoffset(float z) {
    float eps = 0.1;
    return 0.5 * (doffset(z + eps) - doffset(z - eps)) / eps;
}

vec4 plane(vec3 ro, vec3 rd, vec3 pp, vec3 off, float aa, float n, float freqBand) {
    float h = hash(n);
    vec2 p = (pp - off * 2.0 * vec3(1.0, 1.0, 0.0)).xy;

    float he = height(vec2(p.x, pp.z), freqBand, p.x);

    float d = p.y - he;
    float t = smoothstep(aa, -aa, d);

    // Audio-reactive hue shift
    float hueShift = midsFft * skyReactAmt * 0.3;
    vec3 hsv = vec3(fract(0.7 + 0.125 * sin(0.6 * pp.z) + hueShift),
                    0.5 + highsFft * skyReactAmt * 0.3,
                    smoothstep(aa, -aa, abs(d) - aa));

    // Enhanced glow on terrain edge
    float g = exp(-90.0 * max(abs(d), 0.0)) * glowMult;
    g *= 1.0 + bassFft * 0.5;  // Pulse glow with bass
    hsv.z += g;
    hsv.z += (he * he - pp.y - 0.125) * 0.5;
    vec3 col = hsv2rgb(hsv);

    return vec4(col, tanh_approx(t + g));
}

float sun(vec2 p) {
    const float ch = 0.0125;
    vec2 sp = p;
    vec2 cp = p;
    mod1(cp.y, ch * 6.0);

    // Sun radius pulses with bass
    float sunRadius = 0.5 + bassFft * sunPulseAmt;
    float d0 = circle(sp, sunRadius);
    float d1 = planex(cp, ch);
    float d2 = p.y + ch * 3.0;
    float d = d0;
    d = pmax(d, -max(d1, d2), ch * 2.0);
    return d;
}

float df(vec2 p) {
    const float sc = 25.0;
    float ds = sun(p / sc) * sc;
    return ds;
}

vec3 skyColor(vec3 ro, vec3 rd) {
    float aa = 2.0 / resolution.y;

    vec2 p = rd.xy * 2.0;
    p.y -= 0.25;

    // Audio-reactive sun colors
    float colorShift = midsFft * skyReactAmt;
    vec3 sunCol1 = vec3(1.0, 1.0 - colorShift * 0.5, 0.0);
    vec3 sunCol2 = vec3(1.0, colorShift * 0.5, 1.0);
    vec3 sunCol = mix(sunCol1, sunCol2, clamp((0.85 - p.y) * 0.75, 0.0, 1.0));

    vec3 glareCol = sqrt(sunCol);
    float ss = smoothstep(-1.05, 0.0, p.y);

    // Glow reacts to highs
    vec3 glow = mix(vec3(1.0, 0.7, 0.6).zyx, glareCol, ss);
    glow *= 1.0 + highsFft * skyReactAmt * 0.5;

    float s = 15.0;
    float d = df(p * s) / s;
    float db = abs(d) - 0.0025;

    vec3 col = vec3(1.0, 0.0, 1.0) * 0.125;

    // Corona pulses with bass
    float coronaMult = glowMult * (1.0 + bassFft * sunPulseAmt * 2.0);
    vec3 corona = 0.65 * glow * exp(-2.5 * d) * ss * coronaMult;
    col += corona;
    col = mix(col, sunCol * ss, smoothstep(-aa, aa, -d));
    col = mix(col, glow * 1.55, smoothstep(-aa, aa, -db));

    return col;
}

vec3 sceneColor(vec3 ww, vec3 uu, vec3 vv, vec3 ro, vec2 p) {
    float rdd = 2.0;
    vec3 rd = normalize(p.x * uu + p.y * vv + rdd * ww);
    vec3 nrd = normalize((p + 1.0 / resolution.xy).x * uu + (p + 1.0 / resolution.xy).y * vv + rdd * ww);

    const float planeDist = 0.5;
    const int furthest = 24;
    const int fadeFrom = max(furthest - 2, 0);

    float nz = floor(ro.z / planeDist);

    vec3 skyCol = skyColor(ro, rd);

    vec4 acol = vec4(0.0);
    const float cutOff = 0.95;

    for (int i = 1; i <= furthest; ++i) {
        float pz = planeDist * nz + planeDist * float(i);
        float pd = (pz - ro.z) / rd.z;
        vec3 pp = ro + rd * pd;

        if (pp.y < 1.25 && pd > 0.0 && acol.w < cutOff) {
            vec3 npp = ro + nrd * pd;
            float aa = 3.0 * length(pp - npp);

            vec3 off = offset(pp.z);

            // Frequency band: near=bass, far=highs (or reverse with 1.0 - ...)
            float freqBand = float(i - 1) / float(furthest - 1);

            vec4 pcol = plane(ro, rd, pp, off, aa, nz + float(i), freqBand);

            float nzDist = pp.z - ro.z;
            float fadeIn = smoothstep(planeDist * float(furthest), planeDist * float(fadeFrom), nzDist);
            float fadeOut = smoothstep(0.0, planeDist * 0.1, nzDist);
            pcol.xyz = mix(skyCol, pcol.xyz, fadeIn);
            pcol.w *= fadeOut;
            pcol = clamp(pcol, 0.0, 1.0);

            acol = alphaBlend(pcol, acol);
        } else {
            acol.w = acol.w > cutOff ? 1.0 : acol.w;
            break;
        }
    }

    vec3 col = alphaBlend(skyCol, acol);
    return col;
}

vec3 effect(vec2 p, vec2 q) {
    float tm = time * travelSpeed;
    vec3 ro = offset(tm);
    vec3 dro = doffset(tm);
    vec3 ddro = ddoffset(tm);

    vec3 ww = normalize(dro);
    vec3 uu = normalize(cross(normalize(vec3(0.0, 1.0, 0.0) + ddro), ww));
    vec3 vv = normalize(cross(ww, uu));

    vec3 col = sceneColor(ww, uu, vv, ro, p);

    return col;
}

void main(void) {
    // Initialize audio samples
    initAudio();

    float div = resolution.y / resolution.x;
    vec2 q = texCoord;
    vec2 p = -1.0 + 2.0 * q;
    p.x /= div;

    vec3 col = effect(p, q);
    col *= smoothstep(0.0, 4.0, time);
    col = postProcess(col, q);

    // Apply VS2 color tint
    col *= mix(vec3(1.0), color.rgb, 0.3);

    float brightness = dot(col, vec3(0.333));
    fragColor = vec4(col, alpha * brightness);
}
