/*
{
    "author": "",
    "color": "aqua",
    "movement": false,
    "parameters": [
        {
            "default": 0.5,
            "name": "x"
        },
        {
            "default": 0.5,
            "name": "y"
        },
        {
            "default": 0.6,
            "name": "size"
        },
        {
            "default": 0,
            "name": "rotX"
        },
        {
            "default": 0,
            "name": "rotY"
        },
        {
            "default": 0.3,
            "name": "thickness"
        }
    ],
    "url": "http://glslsandbox.com/e#69524.2",
    "uuid": "de697dcd-6bb5-47df-896b-7b555b99a2f1"
}
*/

#ifdef GL_ES
precision highp float;
#endif

//uniform sampler2D qt_Texture;

float thick = thickness*0.1+0.001;

float sdBoundingBox( vec3 p, vec3 b, float e )
{
    p = abs(p)-b;
    vec3 q = abs(p+e)-e;

    return min(min(length(max(vec3(p.x,q.y,q.z),0.0))+min(max(p.x,max(q.y,q.z)),0.0),length(max(vec3(q.x,p.y,q.z),0.0))+min(max(q.x,max(p.y,q.z)),0.0)),length(max(vec3(q.x,q.y,p.z),0.0))+min(max(q.x,max(q.y,p.z)),0.0));
}

void main( void )
{
    float div = resolution.y/resolution.x;
    vec2 aspect = vec2(1.,div);

    vec3 dir = vec3(rotX, rotY, 1.0);
    dir = normalize(vec3((rotX-.5)*-4.,(rotY-.5)*4.,1.0));

    vec3 left = normalize(cross(dir,vec3(0,1,0)));
    vec3 up = cross(dir,left);
    vec2 screen = texCoord*aspect-vec2(x, y*div);
    vec3 ray = normalize(dir+left*screen.x-up*screen.y);
    float d, dsum = 0.;
    vec3 pos = -dir*5.;

    for (int i = 0; i < 25; i++)
    {
        d = sdBoundingBox(pos,vec3(size),thick);
        dsum += d;
        pos += d*ray;
    }

    vec3 finalColor = (1.0-vec3(dsum)*0.14)*4.;
    float coloredPixels = dot(clamp(finalColor, 0., 1.), vec3(1.0));

    fragColor = vec4(finalColor*color.rgb, alpha*coloredPixels);
}

