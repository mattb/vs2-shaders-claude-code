/*
{
    "author": "Based on Michal Klos - Sunset Drive Unlimited",
    "color": "magenta",
    "movement": true,
    "parameters": [
        {
            "default": 0.5,
            "name": "speed"
        },
        {
            "default": 0.5,
            "name": "sunPulse"
        },
        {
            "default": 0.5,
            "name": "gridGlow"
        },
        {
            "default": 0.5,
            "name": "fogAmt"
        },
        {
            "default": 0.5,
            "name": "mountainHeight"
        },
        {
            "default": 0.5,
            "name": "camHeight"
        }
    ],
    "url": "https://www.shadertoy.com/view/3dfGR2",
    "uuid": "d6a0e5f4-2b3c-4d6e-9f8a-4b5c6d7e8f9a"
}
*/

#ifdef GL_ES
precision highp float;
#endif

#define PI 3.14159265

// Parameter mappings
float travelSpeed = 0.5 + speed * 1.5;
float sunPulseAmt = sunPulse * 0.5;
float gridGlowAmt = 1.0 + gridGlow * 2.0;
float fogIntensity = 0.3 + fogAmt * 0.7;
float terrainHeight = 0.5 + mountainHeight * 1.5;
float cameraHeightVal = 0.6 + camHeight * 0.8;

// Audio
float bassFft, midsFft, highsFft;

void initAudio() {
    bassFft = (texture(fftTex, vec2(0.05, 0.0)).r +
               texture(fftTex, vec2(0.1, 0.0)).r) * 0.5;
    midsFft = (texture(fftTex, vec2(0.3, 0.0)).r +
               texture(fftTex, vec2(0.4, 0.0)).r +
               texture(fftTex, vec2(0.5, 0.0)).r) * 0.33;
    highsFft = (texture(fftTex, vec2(0.7, 0.0)).r +
                texture(fftTex, vec2(0.8, 0.0)).r +
                texture(fftTex, vec2(0.9, 0.0)).r) * 0.33;
}

// Color constants - MORE VIBRANT
const vec3 SKY_COLOR_1 = vec3(60., 30., 80.) / 255.;
const vec3 SKY_COLOR_2 = vec3(10., 5., 40.) / 255.;
const vec3 SUN_COLOR_1 = vec3(1.0, 0.2, 0.1);
const vec3 SUN_COLOR_2 = vec3(1.0, 1.0, 0.2);
const vec3 GRID_COLOR_1 = vec3(5., 2., 20.) / 255.;
const vec3 GRID_COLOR_2 = vec3(80., 40., 200.) / 255.;
const vec3 FOG_COLOR = vec3(220., 50., 150.) / 255.;
const vec3 CAR_COLOR_1 = vec3(0.1, 0.8, 0.5) * 0.2;
const vec3 CAR_COLOR_2 = vec3(0.2, 1.0, 0.6) * 1.5;
const vec3 TERRAIN_COLOR = vec3(40., 20., 100.) / 255.;
const vec3 SUN_DIRECTION = vec3(0.0, 0.05, 1.0);

const float GRID_SIZE = 0.5;

// Glow accumulators
float g_glowPlayer = 1e10;
float g_glowPlayerLights = 1e10;
float g_glowPlayerFront = 1e10;
float g_glowTrail = 1e10;

// Utility functions
float saturate(float x) { return clamp(x, 0.0, 1.0); }
vec3 saturate(vec3 x) { return clamp(x, vec3(0.0), vec3(1.0)); }

mat2 rot(float a) {
    float s = sin(a), c = cos(a);
    return mat2(c, -s, s, c);
}

float hash(float n) { return fract(sin(n) * 43758.5453); }

vec2 hash22(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.xx + p3.yz) * p3.zy);
}

// Better noise for terrain
float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float a = hash(i.x + i.y * 57.0);
    float b = hash(i.x + 1.0 + i.y * 57.0);
    float c = hash(i.x + (i.y + 1.0) * 57.0);
    float d = hash(i.x + 1.0 + (i.y + 1.0) * 57.0);
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
    float f = 0.0;
    f += 0.5000 * noise(p); p *= 2.02;
    f += 0.2500 * noise(p);
    return f / 0.75;
}

mat3 setCamera(in vec3 ro, in vec3 ta, float cr) {
    vec3 cw = normalize(ta - ro);
    vec3 cp = vec3(sin(cr), cos(cr), 0.0);
    vec3 cu = normalize(cross(cw, cp));
    vec3 cv = cross(cu, cw);
    return mat3(cu, cv, cw);
}

// Road path - curves side to side
vec2 roadOffset(float z) {
    return vec2(
        sin(z * 0.1) * 1.5 + sin(z * 0.05) * 0.5,
        0.0
    );
}

// Terrain height with mountains on sides
float terrainHeightAt(vec2 p, float z) {
    // Road is at x=0, mountains grow with distance from road
    float roadDist = abs(p.x);

    // Wider flat road area - mountains start further out
    float mountainMask = smoothstep(2.5, 5.0, roadDist);

    // Simpler terrain - single fbm call
    float h = fbm(vec2(p.x * 0.2, z * 0.08)) * 2.5;

    // Height grows with distance from road, but starts lower
    h *= mountainMask * (0.2 + roadDist * 0.1) * terrainHeight;

    return h;
}

// SDF operations
void opRotate(inout vec2 p, float a) {
    p = cos(a) * p + sin(a) * vec2(p.y, -p.x);
}

float opUnion(float a, float b) { return min(a, b); }
float opSubstract(float a, float b) { return max(a, -b); }
float opIntersect(float a, float b) { return max(a, b); }

float opSubstractChamfer(float a, float b, float r) {
    return max(max(a, -b), (a + r - b) * 0.70711);
}

float sdPlane(vec3 p, vec4 n) { return dot(p, n.xyz) + n.w; }
float sdBox(vec3 p, vec3 b) {
    vec3 d = abs(p) - b;
    return min(max(d.x, max(d.y, d.z)), 0.0) + length(max(d, 0.0));
}
float sdSphere(vec3 p, float s) { return length(p) - s; }
float sdCylinder(vec3 p, float r, float h) {
    float d = length(p.xz) - r;
    return max(d, abs(p.y) - h);
}

// Car SDF
float car(vec3 p) {
    p *= 5.5;
    p.x = -p.x;
    p.y -= 0.3;

    float a = sdBox(p, vec3(4.2, 0.9, 1.8));

    vec3 t = p + vec3(-6.0, 0.0, 0.0);
    opRotate(t.yx, 0.2);
    float b = sdPlane(t, vec4(0.0, -1.0, 0.0, 0.0));

    t = p + vec3(-5.0, 0.0, 0.0);
    opRotate(t.yx, -0.4);
    float c = sdPlane(t, vec4(0.0, 1.0, 0.0, 0.0));

    t = p + vec3(2.0, -0.2, 0.0);
    opRotate(t.yx, -0.4);
    float d = sdPlane(t, vec4(0.0, -1.0, 0.0, 0.0));

    t = p + vec3(2.0, -0.3, 0.0);
    opRotate(t.yx, -0.05);
    float e = sdPlane(t, vec4(0.0, -1.0, 0.0, 0.0));

    t = p + vec3(2.0, 1.0, 0.0);
    opRotate(t.yx, 0.2);
    float f = sdPlane(t, vec4(0.0, 1.0, 0.0, 0.0));

    // Bloom
    float bloomF = sdBox(t + vec3(-0.5, 0.7, 0.0), vec3(0.1, 0.3, 1.5));
    t.z = abs(t.z);
    t.z -= 1.5;
    float bloomB = sdBox(t + vec3(-4.4, -0.2, 0.0), vec3(0.2, 0.4, 0.2));
    g_glowPlayer = min(g_glowPlayer, 1.0 / 5.5 * min(bloomF, bloomB));

    t = p + vec3(1.0, -0.6, 0.0);
    opRotate(t.yx, -0.4);
    float frontWindow = sdBox(t, vec3(0.6, 0.05, 1.6));

    t = p + vec3(-2.5, -0.7, 0.0);
    opRotate(t.yx, 0.2);
    float backWindow = sdBox(t, vec3(1.0, 0.05, 1.6));

    float body = opSubstract(a, opUnion(opUnion(opUnion(b, c), opIntersect(d, e)), f));

    t = p;
    t.z = -abs(t.z);
    t += vec3(0.0, -0.8, 1.2);
    opRotate(t.yz, -0.9);
    float sideCutPlanes = sdPlane(t, vec4(0.0, -1.0, 0.0, 0.0));

    body = opSubstractChamfer(body, opUnion(backWindow, frontWindow), 0.1);
    body = opSubstractChamfer(body, sideCutPlanes, 0.05);

    p.x += 0.1;
    p.xz = abs(p.xz);
    t = p.xzy - vec3(2.4, 1.5, -0.65);
    float wheel = sdCylinder(t, 0.7, 1.0);
    body = opSubstract(body, wheel);
    t.y -= 0.1;
    wheel = opSubstract(sdCylinder(t, 0.6, 0.3), sdSphere(t + vec3(0.0, -0.45, 0.0), 0.45));
    body = opUnion(body, wheel);

    return body / 5.5;
}

float carLights(vec3 p) {
    p.z = abs(p.z);
    p.z -= 0.2;
    float back = sdBox(p + vec3(0.75, -0.09, 0.0), vec3(0.02, 0.02, 0.075));
    g_glowPlayerLights = min(g_glowPlayerLights, back);
    return back;
}

float carFront(vec3 p) {
    p.z = abs(p.z);
    p.z -= 0.2;
    float front = sdCylinder(p.zxy + vec3(-0.06, -0.77, -0.02), 0.05, 0.01);
    g_glowPlayerFront = min(g_glowPlayerFront, front);
    return front;
}

// Scene map with terrain
vec2 map(vec3 pos, float travelDist) {
    vec2 res = vec2(1e10, -1.0);

    // Apply road curve to world position
    vec2 roadOff = roadOffset(pos.z + travelDist);
    vec3 p = pos;
    p.x -= roadOff.x;

    // Terrain with mountains
    float h = terrainHeightAt(vec2(p.x, pos.z + travelDist), pos.z + travelDist);
    float terrain = pos.y - h;
    if (terrain < res.x) res = vec2(terrain, 0.0);

    // Car
    vec3 pCar = pos - vec3(0.0, 0.15, 0.0);
    float sway = sin(time * 2.0) * 0.02 + bassFft * 0.08;
    pCar.xz *= rot(-0.5 * PI);
    pCar.yz *= rot(sway);
    pCar.xz *= rot(sway * 0.5);

    float carDist = car(pCar);
    if (carDist < res.x) res = vec2(carDist, 1.0);

    float lights = carLights(pCar);
    if (lights < res.x) res = vec2(lights, 1.5);

    float front = carFront(pCar);
    if (front < res.x) res = vec2(front, 1.6);

    // Light trail behind car
    vec3 pTrail = pos - vec3(0.0, 0.08, -0.5);
    pTrail.z = abs(pTrail.z + 0.3);
    float trail = sdBox(pTrail, vec3(0.15, 0.02, 0.8));
    g_glowTrail = min(g_glowTrail, trail);

    return res;
}

// Raymarching - optimized
vec2 castRay(vec3 ro, vec3 rd, float travelDist) {
    float t = 0.1;
    vec2 res = vec2(-1.0);

    for (int i = 0; i < 64; i++) {
        vec3 p = ro + rd * t;
        vec2 h = map(p, travelDist);
        if (h.x < 0.001 * t) {
            res = vec2(t, h.y);
            break;
        }
        if (t > 50.0) break;
        t += h.x * 0.85;
    }
    return res;
}

vec3 calcNormal(vec3 pos, float travelDist) {
    vec2 e = vec2(0.01, 0.0);
    return normalize(vec3(
        map(pos + e.xyy, travelDist).x - map(pos - e.xyy, travelDist).x,
        map(pos + e.yxy, travelDist).x - map(pos - e.yxy, travelDist).x,
        map(pos + e.yyx, travelDist).x - map(pos - e.yyx, travelDist).x
    ));
}

// Sky with sun
vec3 getSkyColor(vec3 rd) {
    // Gradient
    vec3 col = mix(FOG_COLOR * 0.8, SKY_COLOR_1, saturate(rd.y * 2.0 + 0.3));
    col = mix(col, SKY_COLOR_2, saturate(rd.y * 1.5));

    vec3 sunDir = normalize(SUN_DIRECTION);
    float sunDot = dot(rd, sunDir);

    // Sun glow (large)
    float sunGlow = pow(saturate(sunDot), 4.0);
    col += FOG_COLOR * sunGlow * 0.5;

    // Sun disc with stripes
    float sunSize = 0.15 + bassFft * sunPulseAmt * 0.05;
    float sun = smoothstep(sunSize + 0.01, sunSize, length(rd.xy - sunDir.xy * 0.3));

    // Horizontal stripes (only on lower half of sun)
    float stripeY = (rd.y - sunDir.y * 0.3 + sunSize) / (sunSize * 2.0);
    float stripes = 1.0;
    if (stripeY < 0.6) {
        stripes = smoothstep(0.4, 0.45, abs(fract(stripeY * 12.0) - 0.5));
    }

    // Sun color gradient (red at top, yellow at bottom)
    vec3 sunCol = mix(SUN_COLOR_2, SUN_COLOR_1, saturate(stripeY * 1.5));
    col = mix(col, sunCol * 2.0, sun * stripes);

    // Horizon glow
    float horizonGlow = exp(-abs(rd.y) * 8.0);
    col += FOG_COLOR * horizonGlow * 0.4 * (1.0 + bassFft * 0.5);

    // Stars
    vec2 starTile = floor(rd.xy * 50.0);
    vec2 starPos = fract(rd.xy * 50.0) * 2.0 - 1.0;
    vec2 starRand = hash22(starTile);
    starPos += (starRand - 0.5) * 1.5;
    float stars = saturate(1.0 - (5.0 + sin(time * 2.0 + starTile.x) - highsFft * 4.0) * length(starPos));
    stars *= step(0.92, starRand.x) * step(0.1, rd.y);
    col += stars * 2.0;

    return col;
}

// Shading
vec3 shade(vec3 pos, vec3 nor, vec3 rd, float m, float travelDist) {
    vec3 albedo = vec3(0.5);
    vec3 emissive = vec3(0.0);

    // Apply road curve for proper grid alignment
    vec2 roadOff = roadOffset(pos.z);
    vec3 gridPos = pos;
    gridPos.x -= roadOff.x;

    if (m < 0.5) {
        // Terrain/Ground
        float roadDist = abs(gridPos.x);
        float isRoad = smoothstep(2.6, 2.4, roadDist);

        // Grid pattern (on everything)
        vec2 uv = abs(mod(vec2(gridPos.x, pos.z) + GRID_SIZE / 2.0, GRID_SIZE) - GRID_SIZE / 2.0);
        uv /= fwidth(vec2(gridPos.x, pos.z)) + 0.001;
        float gln = min(min(uv.x, uv.y), 1.0) / GRID_SIZE;

        float glowMult = gridGlowAmt * (1.0 + midsFft * 0.8);
        vec3 gridCol = mix(GRID_COLOR_1, GRID_COLOR_2 * glowMult, 1.0 - smoothstep(0.0, 2.0, gln));

        // Terrain color (purple mountains)
        vec3 terrainCol = TERRAIN_COLOR * (0.5 + nor.y * 0.5);
        terrainCol += gridCol * 0.5;

        // Road color (darker with grid)
        vec3 roadCol = GRID_COLOR_1 * 0.5 + gridCol * 0.3;

        // Lane markings (bright yellow, glowing)
        float sideLine = 1.0 - smoothstep(0.02, 0.04, abs(roadDist - 2.4));
        float centerLine = 1.0 - smoothstep(0.02, 0.04, abs(abs(gridPos.x) - 0.8));
        float centerBreak = smoothstep(0.1, 0.12, abs(mod(pos.z + 0.25, 0.5) - 0.25));

        vec3 lineCol = vec3(1.0, 0.9, 0.3) * glowMult * 1.5;
        roadCol = mix(roadCol, lineCol, (sideLine + centerLine * centerBreak));

        albedo = mix(terrainCol, roadCol, isRoad);

        // Distance fog color blend
        emissive = albedo * 0.2;

    } else if (m < 1.25) {
        // Car body with neon grid
        vec2 uv = abs(mod(pos.xz * 4.0 + 0.25, 0.5) - 0.25);
        uv /= fwidth(pos.xz) + 0.001;
        float gln = min(uv.x, uv.y);
        albedo = mix(CAR_COLOR_1, CAR_COLOR_2, 1.0 - smoothstep(0.0, 3.0, gln));
        emissive = albedo * 0.3;

    } else if (m < 1.55) {
        // Car taillights - BRIGHT
        emissive = vec3(1.0, 0.3, 0.1) * 3.0 * (1.0 + bassFft);
        albedo = emissive;

    } else {
        // Car headlights
        emissive = vec3(0.3, 0.5, 1.0) * 2.0;
        albedo = emissive;
    }

    // Lighting
    vec3 lig = normalize(SUN_DIRECTION + vec3(0.0, 0.3, 0.0));
    float dif = saturate(dot(nor, lig));
    float amb = 0.3 + 0.4 * nor.y;

    vec3 col = albedo * (amb + 0.5 * dif);
    col += emissive;

    return col;
}

// Enhanced bloom
vec3 bloom() {
    vec3 b = vec3(0.0);
    float bassGlow = 1.0 + bassFft * 3.0;

    // Car body glow (orange)
    b += vec3(1.0, 0.4, 0.1) * 2.0 * exp(-saturate(g_glowPlayer) * 8.0) * bassGlow;

    // Taillights (red-orange)
    b += vec3(1.0, 0.2, 0.0) * 1.5 * exp(-saturate(g_glowPlayerLights) * 12.0) * bassGlow;

    // Headlights (blue-white)
    b += vec3(0.3, 0.5, 1.0) * 1.0 * exp(-saturate(g_glowPlayerFront) * 12.0);

    // Light trail
    b += vec3(1.0, 0.3, 0.1) * 0.8 * exp(-saturate(g_glowTrail) * 5.0) * bassGlow;

    return b;
}

// Volumetric fog - more intense
vec3 applyFog(vec3 col, float t, vec3 rd, vec3 ro, float travelDist) {
    // Distance fog
    float fog = 1.0 - exp(-t * t * 0.0008 * fogIntensity);

    // Height fog (thicker near ground)
    vec3 fogPoint = ro + rd * t * 0.5;
    float heightFog = exp(-fogPoint.y * 2.0) * 0.3 * fogIntensity;
    fog = saturate(fog + heightFog);

    // Fog color varies with height
    vec3 fogCol = mix(FOG_COLOR, FOG_COLOR * 0.5 + vec3(0.1, 0.0, 0.1), saturate(rd.y + 0.5));
    fogCol *= 1.0 + bassFft * 0.3;

    return mix(col, fogCol, fog);
}

// Post-processing - more contrast
vec3 postProcess(vec3 col, vec2 q) {
    // Tone mapping
    col = col / (col + vec3(0.5));

    // Gamma
    col = pow(col, vec3(0.9));

    // Contrast boost
    col = col * 1.1;
    col = mix(col, col * col * (3.0 - 2.0 * col), 0.3);

    // Saturation boost
    float grey = dot(col, vec3(0.33));
    col = mix(vec3(grey), col, 1.3);

    // Vignette
    col *= 0.4 + 0.6 * pow(16.0 * q.x * q.y * (1.0 - q.x) * (1.0 - q.y), 0.3);

    return saturate(col);
}

void main(void) {
    initAudio();

    // Reset glow
    g_glowPlayer = 1e10;
    g_glowPlayerLights = 1e10;
    g_glowPlayerFront = 1e10;
    g_glowTrail = 1e10;

    vec2 q = texCoord;
    vec2 p = (q - 0.5) * 2.0;
    p.x *= resolution.x / resolution.y;

    float travelDist = time * travelSpeed * (1.0 + midsFft * 0.5);

    // Camera with sway
    float camSway = sin(time * 0.7) * 0.15 + sin(time * 0.3) * 0.1;
    camSway *= 1.0 + bassFft * 0.5;

    vec3 ro = vec3(camSway * 0.3, cameraHeightVal + bassFft * 0.15, -3.0);
    vec3 ta = vec3(camSway * 0.1, 0.4, 5.0);

    mat3 ca = setCamera(ro, ta, camSway * 0.05);
    vec3 rd = ca * normalize(vec3(p.xy, 1.8));

    // Sky
    vec3 col = getSkyColor(rd);

    // Raymarch
    vec2 res = castRay(ro, rd, travelDist);
    float t = res.x;
    float m = res.y;

    if (m > -0.5) {
        vec3 pos = ro + rd * t;
        pos.z += travelDist;
        vec3 nor = calcNormal(ro + rd * t, travelDist);

        col = shade(pos, nor, rd, m, travelDist);
        col += bloom();
        col = applyFog(col, t, rd, ro, travelDist);
    } else {
        // Sky fog at horizon
        col = applyFog(col, 50.0, rd, ro, travelDist);
    }

    col = postProcess(col, q);

    // VS2 color tint
    col *= mix(vec3(1.0), color.rgb, 0.15);

    float brightness = dot(col, vec3(0.33));
    fragColor = vec4(col, alpha * max(brightness, 0.15));
}
