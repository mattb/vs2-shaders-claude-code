# VS2 Shader Conversion Guide

Converting GLSL shaders (Shadertoy, GLSL Sandbox, etc.) to Imaginando VS2 format.

## VS2 Manifest (Required)

Every shader must start with a JSON manifest in a comment block:

```glsl
/*
{
    "author": "",
    "color": "steelblue",
    "movement": true,
    "parameters": [
        {
            "default": 0.5,
            "name": "myParam"
        }
    ],
    "url": "https://source-url",
    "uuid": "generate-unique-id"
}
*/
```

### Manifest Fields

| Field | Required | Description |
|-------|----------|-------------|
| `uuid` | Yes | Unique identifier (generate at uuidgenerator.net) |
| `color` | Yes | SVG color name or hex (`"aqua"`, `"#ff0000"`) |
| `movement` | Yes | `true` if shader uses `time` variable |
| `parameters` | No | Array of custom parameter objects |
| `author` | No | Author name |
| `url` | No | Source URL |

### Parameters

Parameters declared in the manifest **automatically become variables** - no `uniform` declaration needed.

```json
{
    "default": 0.5,
    "name": "intensity",
    "min": 0,
    "max": 1
}
```

Values are normalized 0-1 by default. Map to useful ranges in code:
```glsl
float speed = 0.1 + intensity * 2.0;  // Maps 0-1 to 0.1-2.1
```

## Syntax Conversions

### Variable Replacements

| Shadertoy / Generic GLSL | VS2 |
|--------------------------|-----|
| `iTime`, `u_time` | `time` |
| `iResolution`, `u_resolution` | `resolution` |
| `gl_FragColor` | `fragColor` |
| `gl_FragCoord.xy / resolution` | `texCoord` |
| `uniform float myVar;` | Declare in manifest `parameters` |

### Function Signature

**Shadertoy:**
```glsl
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = fragCoord / iResolution.xy;
}
```

**VS2:**
```glsl
void main(void) {
    vec2 uv = texCoord;  // Already normalized 0-1
}
```

### Aspect Ratio

VS2's `texCoord` is normalized 0-1. For centered, aspect-correct coordinates:

```glsl
float div = resolution.y / resolution.x;
vec2 uv = (texCoord - 0.5) * vec2(1.0, div);  // Centered, aspect-correct
```

Or for Shadertoy-style (centered, Y-normalized):
```glsl
vec2 uv = (texCoord * resolution - resolution.xy * 0.5) / resolution.y;
```

## Built-in VS2 Variables

| Variable | Type | Description |
|----------|------|-------------|
| `time` | `highp float` | Animation time (linked to Speed parameter) |
| `alpha` | `highp float` | Layer opacity (0-1) |
| `color` | `highp vec4` | Layer color from color picker |
| `resolution` | `highp vec2` | Viewport size in pixels |
| `texCoord` | `highp vec2` | Normalized UV coordinates (0-1) |
| `fragColor` | `highp vec4` | Output pixel color |

## Audio Reactivity: `fftTex`

VS2 provides `fftTex`, a texture containing the audio spectrum:

```glsl
float fft = texture(fftTex, vec2(frequency, 0.0)).r;
```

- **X coordinate (0.0 → 1.0)**: Frequency band (low → high)
- **Y coordinate**: Ignored (texture is 1D, same data at all Y values)
- **Channels**: Monochrome - R, G, B all contain identical data. Just use `.r`
- **Returns**: Amplitude of that frequency (0.0 → 1.0, normalized)

### Frequency Band Characteristics

Based on real-world testing, the spectrum behaves as follows:

| X Range | Frequency | Characteristics | Best For |
|---------|-----------|-----------------|----------|
| 0.0 - 0.15 | Sub-bass / Bass | Smooth, broad energy. Kick drums, bass lines | Big visual impacts, pulsing |
| 0.15 - 0.4 | Low-mid | Snares, vocals (low), guitars | Moderate motion, fills |
| 0.4 - 0.6 | Mid | Vocals, melodic content | Color shifts, mid-level effects |
| 0.6 - 0.8 | High-mid | Vocals (high), synths | Detail, texture |
| 0.8 - 1.0 | Highs / Treble | Hi-hats, cymbals, sibilance. **Very noisy/spiky** | Needs smoothing! |

### Sampling Patterns

```glsl
// Direct samples - good for bass/mids
float bass = texture(fftTex, vec2(0.05, 0.0)).r;   // Sub-bass
float kick = texture(fftTex, vec2(0.1, 0.0)).r;    // Kick drum region
float mids = texture(fftTex, vec2(0.4, 0.0)).r;    // Mids

// Highs are noisy - average multiple samples!
float highs = (
    texture(fftTex, vec2(0.8, 0.0)).r +
    texture(fftTex, vec2(0.85, 0.0)).r +
    texture(fftTex, vec2(0.9, 0.0)).r +
    texture(fftTex, vec2(0.95, 0.0)).r
) * 0.25;

// Sweep across spectrum (for visualizers)
float freq = texture(fftTex, vec2(uv.x, 0.0)).r;
```

### Smoothing High Frequencies

The high end (0.7+) is very spiky. For smoother response:

```glsl
// Multi-sample average
float smoothHighs(float center, float width) {
    float sum = 0.0;
    for (float i = -2.0; i <= 2.0; i += 1.0) {
        sum += texture(fftTex, vec2(center + i * width * 0.1, 0.0)).r;
    }
    return sum / 5.0;
}

// Or weighted toward center
float highs = texture(fftTex, vec2(0.85, 0.0)).r * 0.5 +
              texture(fftTex, vec2(0.8, 0.0)).r * 0.25 +
              texture(fftTex, vec2(0.9, 0.0)).r * 0.25;
```

### Using FFT to Modulate Effects

```glsl
// Modulate rotation speed with bass (punchy, on-beat)
float t = time * (0.5 + bass * 2.0);

// Modulate glow with mids (tracks melody/vocals)
float glow = 100.0 + mids * 500.0;

// Modulate color with smoothed highs (shimmer, not spastic)
vec3 col = mix(baseColor, accentColor, smoothedHighs);

// Scale/zoom on kick hits
float scale = 1.0 + kick * 0.3;

// Combine multiple bands for complex response
float energy = bass * 0.5 + mids * 0.3 + highs * 0.2;
```

### Debug Shader

Use `vs2/fftTex-debug.glsl` to visualize the spectrum in real-time. It has three modes (bar graph, raw texture, waveform) controlled by the `mode` parameter.

## Transparency & Compositing

VS2 layers composite together. Use `alpha` and calculate pixel brightness for proper transparency:

```glsl
vec3 finalColor = /* your color calculation */;
float brightness = dot(finalColor, vec3(0.333));  // Or length(finalColor), max component, etc.
fragColor = vec4(finalColor, alpha * brightness);
```

This makes dark areas transparent for clean layer blending.

## Integrating VS2's Color Uniform

Use the layer's color picker to tint output:

```glsl
// Multiply final color
fragColor = vec4(finalColor * color.rgb, alpha * brightness);

// Or blend with procedural color
vec3 tinted = mix(proceduralColor, color.rgb, 0.5);
```

## Precision Header

Always include for compatibility:

```glsl
#ifdef GL_ES
precision highp float;
#endif
```

## Complete Conversion Example

**Before (Shadertoy):**
```glsl
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (fragCoord - 0.5 * iResolution.xy) / iResolution.y;
    float d = length(uv) - 0.3;
    vec3 col = vec3(1.0 - smoothstep(0.0, 0.02, d));
    col *= 0.5 + 0.5 * cos(iTime + uv.xyx + vec3(0, 2, 4));
    fragColor = vec4(col, 1.0);
}
```

**After (VS2):**
```glsl
/*
{
    "color": "coral",
    "movement": true,
    "parameters": [
        { "default": 0.5, "name": "size" },
        { "default": 0.5, "name": "colorSpeed" }
    ],
    "uuid": "12345678-1234-1234-1234-123456789abc"
}
*/

#ifdef GL_ES
precision highp float;
#endif

void main(void) {
    float div = resolution.y / resolution.x;
    vec2 uv = (texCoord - 0.5) * vec2(1.0, div);

    float radius = 0.1 + size * 0.5;
    float d = length(uv) - radius;
    vec3 col = vec3(1.0 - smoothstep(0.0, 0.02, d));

    float cSpeed = 0.5 + colorSpeed * 2.0;
    col *= 0.5 + 0.5 * cos(time * cSpeed + uv.xyx + vec3(0, 2, 4));
    col *= color.rgb;

    float brightness = dot(col, vec3(0.333));
    fragColor = vec4(col, alpha * brightness);
}
```

## Validation

**Always validate shaders before testing in VS2.** Use the validation script:

```bash
tools/validate-vs2.sh path/to/shader.glsl
```

The validator:
- Prepends VS2 built-in variable declarations
- Runs `glslangValidator` to check for syntax/type errors
- Catches issues like missing function overloads, undeclared variables, type mismatches

Common validation errors:
- **`no matching overloaded function`**: You're calling a function with a type it doesn't accept (e.g., `saturate(vec3)` when only `float saturate(float)` exists)
- **`undeclared identifier`**: Missing variable/function definition, or VS2 built-in spelled wrong
- **`syntax error`**: Check semicolons, braces, commas in manifest JSON

## Reserved Names

**Do not name functions after VS2 built-in variables.** These are reserved:
- `time`, `alpha`, `color`, `resolution`, `texCoord`, `fragColor`

Example problem:
```glsl
vec3 color(float t) { ... }  // BAD: conflicts with built-in `uniform vec4 color`
```

Solution:
```glsl
vec3 computeColor(float t) { ... }  // OK
vec3 sceneColor(float t) { ... }    // OK
```

## Performance Optimization

VS2 runs in real-time alongside audio. Target 30+ FPS. For complex raymarching shaders:

### Raymarch Settings
```glsl
// Reduce iterations (120 is expensive, 64 often sufficient)
for (int i = 0; i < 64; i++) { ... }

// Increase step size (0.7 is conservative, 0.85 faster)
t += h.x * 0.85;

// Relax hit threshold (less precision = faster)
if (h.x < 0.001 * t) { ... }  // Instead of 0.0005

// Reduce max distance
if (t > 50.0) break;  // Instead of 100.0
```

### Noise Functions
```glsl
// Reduce FBM octaves (4 is expensive, 2 often sufficient)
float fbm(vec2 p) {
    float f = 0.0;
    f += 0.5 * noise(p); p *= 2.0;
    f += 0.25 * noise(p);  // Stop here instead of 4 iterations
    return f / 0.75;
}
```

### Normal Calculation
```glsl
// Use larger epsilon for normals (6 map() calls!)
vec2 e = vec2(0.01, 0.0);  // Instead of 0.002
```

### General Tips
- Avoid nested loops in hot paths
- Precompute constants outside loops
- Use `smoothstep` instead of `if` statements where possible
- Sample `fftTex` once at start, store in variables

## Multi-Buffer Shadertoy Conversions

VS2 is **single-pass only** - no persistent state between frames. When converting multi-buffer Shadertoy shaders:

### What to Remove
- Game state (AppState structs, scoring, collision detection)
- Keyboard/mouse input handling
- Buffer dependencies (`iChannel0` reading previous frame)
- Blur passes (no feedback possible)
- FXAA (requires previous frame)

### What to Keep
- Core rendering functions (raymarching, SDFs, shading)
- Sky/sun/background calculations
- Color grading and post-processing
- Camera movement (drive with `time` instead of state)

### Strategy
1. Identify the main rendering buffer (usually largest file)
2. Extract visual elements, drive movement with `time`
3. Replace state-based animation with time-based formulas
4. Add audio reactivity via `fftTex` where state used to drive things

## Checklist

- [ ] Add JSON manifest with uuid, color, movement
- [ ] Add `#ifdef GL_ES` precision header
- [ ] Replace `mainImage()` with `void main(void)`
- [ ] Replace `iTime` → `time`
- [ ] Replace `iResolution` → `resolution`
- [ ] Replace `fragCoord` math → `texCoord` (adjust UV calculation)
- [ ] Remove `uniform` declarations, add to manifest `parameters`
- [ ] Replace texture samplers (`iChannel0`) with procedural or `fftTex`
- [ ] Integrate `color.rgb` for layer color support
- [ ] Add `alpha * brightness` for proper transparency
- [ ] Set `"movement": true` if using `time`
- [ ] **Run `tools/validate-vs2.sh` before testing**
- [ ] Check performance (target 30+ FPS on M1)
