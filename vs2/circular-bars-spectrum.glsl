/*
{
    "author": "Imaginando",
    "color": "#EDBA01",
    "movement": false,
    "parameters": [
        {
            "default": 0.5,
            "max": 1,
            "min": 0,
            "name": "x"
        },
        {
            "default": 0.5,
            "max": 1,
            "min": 0,
            "name": "y"
        },
        {
            "default": 0.186,
            "max": 1,
            "min": 0,
            "name": "radius"
        },
        {
            "default": 0.075,
            "max": 1,
            "min": 0,
            "name": "height"
        },
        {
            "default": 0.2,
            "max": 300,
            "min": 1,
            "name": "count"
        },
        {
            "default": 0.2,
            "max": 2,
            "min": 0.001,
            "name": "spacing"
        },
        {
            "default": 0.5,
            "name": "rotation"
        }
    ],
    "uuid": "8514b0b1-ad79-46af-a46b-d932911dcdc0"
}
*/

#ifdef GL_ES
precision highp float;
#endif

float TWO_PI = 6.28318530718;

mat2 rotate2d(float _angle)
{
    return mat2(-cos(_angle), -sin(_angle), sin(_angle), -cos(_angle));
}

void main() {
    float div = resolution.y / resolution.x;
    vec2 aspect = vec2(1.0, div);
    vec2 uv = texCoord * aspect;
	
	uv -= vec2(0.5, 0.5*div);
	uv *= rotate2d(-rotation*TWO_PI);
	uv += vec2(0.5, 0.5*div);

    vec2 center = vec2(x, y * div);
    vec2 diff = uv - center;
    float angle = atan(diff.y, diff.x);
    float dist = length(diff);

    float normAngle = (angle + 3.14159265) / (2.0 * 3.14159265);
    int barCount = int(count);
    float sp = spacing;
    float barIndex = floor(normAngle * float(barCount));
    float barAngle = (barIndex + 0.5) / float(barCount) * 6.2831853 - 3.14159265;

    float fft = texture(fftTex, vec2(float(barIndex) / float(barCount), 0.0)).r;
    float barHeight = fft * height;
    float startRadius = radius;
    float endRadius = radius + barHeight;

    float angleDelta = sp / count * 6.2831853;
    float angleDiff = abs(angle - barAngle);
    angleDiff = min(angleDiff, 6.2831853 - angleDiff);
    float insideAngle = step(angleDiff, angleDelta);

    // Rounded bar distance
    float barCenterDist = (startRadius + endRadius) * 0.5;
    float halfHeight = (endRadius - startRadius) * 0.5;
    float distToCenter = abs(dist - barCenterDist);
    float dx = max(distToCenter - halfHeight + 0.01, 0.0);
    float dy = max(angleDiff * barCenterDist - angleDelta * 0.5 * barCenterDist + 0.01, 0.0)*div;
    float roundedDist = length(vec2(dx, dy));
    float barShape = smoothstep(0.02 + 0.0025, 0.02, roundedDist);

    float intensity = insideAngle * barShape;

    vec3 finalColor = vec3(intensity);
    float coloredPixels = dot(clamp(finalColor, 0., 1.), vec3(1.0));

    fragColor = vec4(color.rgb * finalColor, alpha*coloredPixels);
}
