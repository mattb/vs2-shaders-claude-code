/*
{
    "author": "",
    "color": "magenta",
    "movement": true,
    "parameters": [
        {
            "default": 0.5,
            "name": "rotSpeed"
        },
        {
            "default": 0.5,
            "name": "zoom"
        },
        {
            "default": 0.5,
            "name": "fold"
        },
        {
            "default": 0.5,
            "name": "glow"
        },
        {
            "default": 0.5,
            "name": "colorMix"
        }
    ],
    "url": "https://www.shadertoy.com/view/fractal-pyramid",
    "uuid": "b4e8d3c2-9f5a-4e8b-a7d6-2e3f4a5b6c7d"
}
*/

#ifdef GL_ES
precision highp float;
#endif

// Parameter mappings
float speed = 0.05 + rotSpeed * 0.4;
float camDist = 20.0 + zoom * 60.0;
float foldAmt = 0.2 + fold * 0.8;
float glowInt = 200.0 + glow * 600.0;

vec3 palette(float d) {
    vec3 col1 = vec3(0.2, 0.7, 0.9);
    vec3 col2 = color.rgb;
    return mix(col1, col2, d + colorMix - 0.5);
}

vec2 rotate(vec2 p, float a) {
    float c = cos(a);
    float s = sin(a);
    return p * mat2(c, s, -s, c);
}

float map(vec3 p) {
    for (int i = 0; i < 8; ++i) {
        float t = time * speed;
        p.xz = rotate(p.xz, t);
        p.xy = rotate(p.xy, t * 1.89);
        p.xz = abs(p.xz);
        p.xz -= foldAmt;
    }
    return dot(sign(p), p) / 5.0;
}

vec4 rm(vec3 ro, vec3 rd) {
    float t = 0.0;
    vec3 col = vec3(0.0);
    float d;
    for (float i = 0.0; i < 64.0; i++) {
        vec3 p = ro + rd * t;
        d = map(p) * 0.5;
        if (d < 0.02) {
            break;
        }
        if (d > 100.0) {
            break;
        }
        col += palette(length(p) * 0.1) / (glowInt * d);
        t += d;
    }
    return vec4(col, 1.0 / (d * 100.0));
}

void main(void) {
    float div = resolution.y / resolution.x;
    vec2 uv = (texCoord - 0.5) * vec2(1.0, div);

    vec3 ro = vec3(0.0, 0.0, -camDist);
    ro.xz = rotate(ro.xz, time * speed);

    vec3 cf = normalize(-ro);
    vec3 cs = normalize(cross(cf, vec3(0.0, 1.0, 0.0)));
    vec3 cu = normalize(cross(cf, cs));

    vec3 uuv = ro + cf * 3.0 + uv.x * cs + uv.y * cu;
    vec3 rd = normalize(uuv - ro);

    vec4 col = rm(ro, rd);

    float brightness = dot(col.rgb, vec3(0.333));
    fragColor = vec4(col.rgb, alpha * brightness);
}
