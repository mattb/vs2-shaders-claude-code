/*
{
    "author": "",
    "color": "lime",
    "movement": false,
    "parameters": [
        {
            "default": 0.0,
            "name": "mode"
        },
        {
            "default": 0.5,
            "name": "scale"
        }
    ],
    "uuid": "debug-fft-0001-0001-0001-000000000001"
}
*/

#ifdef GL_ES
precision highp float;
#endif

void main(void) {
    float div = resolution.y / resolution.x;
    vec2 uv = texCoord;

    // Sample FFT at this X position
    float fft = texture(fftTex, vec2(uv.x, 0.0)).r;

    // Scale the FFT value
    float scaledFft = fft * (0.5 + scale * 2.0);

    vec3 col = vec3(0.0);

    if (mode < 0.33) {
        // Mode 0: Bar graph - vertical bars showing spectrum
        float barHeight = scaledFft;
        float inBar = step(1.0 - uv.y, barHeight);

        // Color by frequency (blue=bass, green=mid, red=high)
        vec3 freqColor = vec3(uv.x, 1.0 - abs(uv.x - 0.5) * 2.0, 1.0 - uv.x);
        col = freqColor * inBar;

    } else if (mode < 0.66) {
        // Mode 1: Raw texture - show what fftTex actually contains
        // Sample at various Y values to see if there's data there
        float r = texture(fftTex, vec2(uv.x, 0.0)).r;
        float g = texture(fftTex, vec2(uv.x, uv.y)).g;
        float b = texture(fftTex, vec2(uv.x, uv.y)).b;
        float a = texture(fftTex, vec2(uv.x, uv.y)).a;

        // Show all channels
        col = vec3(r, g, b) * (0.5 + scale * 2.0);

    } else {
        // Mode 2: Waveform style - centered line
        float linePos = 0.5 + (scaledFft - 0.5) * 0.8;
        float dist = abs(uv.y - linePos);
        float line = smoothstep(0.02, 0.0, dist);

        // Also show mirrored
        float linePos2 = 0.5 - (scaledFft - 0.5) * 0.8;
        float dist2 = abs(uv.y - linePos2);
        float line2 = smoothstep(0.02, 0.0, dist2);

        vec3 freqColor = vec3(uv.x, 0.5, 1.0 - uv.x);
        col = freqColor * max(line, line2);
    }

    // Add grid lines for reference
    float gridX = smoothstep(0.003, 0.0, abs(fract(uv.x * 10.0) - 0.5) - 0.49);
    float gridY = smoothstep(0.003, 0.0, abs(fract(uv.y * 10.0) - 0.5) - 0.49);
    col += vec3(0.1) * (gridX + gridY);

    // Mark frequency regions
    float bassLine = smoothstep(0.005, 0.0, abs(uv.x - 0.1));
    float midLine = smoothstep(0.005, 0.0, abs(uv.x - 0.5));
    float highLine = smoothstep(0.005, 0.0, abs(uv.x - 0.9));
    col += vec3(0.0, 0.0, 0.3) * bassLine;  // Blue = bass region
    col += vec3(0.0, 0.3, 0.0) * midLine;   // Green = mid region
    col += vec3(0.3, 0.0, 0.0) * highLine;  // Red = high region

    float brightness = max(max(col.r, col.g), col.b);
    fragColor = vec4(col, alpha * max(brightness, 0.1));
}
