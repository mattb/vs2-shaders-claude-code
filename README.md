# VS2 Shader Conversions

Converting beautiful Shadertoy demos into audio-reactive visuals for [Imaginando VS2](https://www.imaginando.pt/products/vs-visual-synthesizer) using Claude Code.

## What is this?

[VS2 (Visual Synthesizer)](https://www.imaginando.pt/products/vs-visual-synthesizer) is a real-time visual synthesizer that responds to audio. It supports custom GLSL shaders, but has its own format with specific built-in variables and an audio spectrum texture (`fftTex`).

[Shadertoy](https://www.shadertoy.com) has thousands of incredible shader demos, but they use different conventions and don't respond to audio.

This project uses [Claude Code](https://claude.ai/claude-code) to bridge that gap — converting static shader art into reactive music visualizers.

## How It Works

Claude Code reads the source shader, understands its visual components, and rewrites it for VS2:

1. **Syntax conversion** — `iTime` → `time`, `iResolution` → `resolution`, etc.
2. **Audio reactivity** — Adds `fftTex` sampling so visuals respond to bass, mids, and highs
3. **Parameters** — Exposes interesting values as VS2 sliders for real-time tweaking
4. **Optimization** — Simplifies expensive operations for real-time performance
5. **Transparency** — Adds proper alpha handling for layer compositing

The conversion knowledge is documented in [`CLAUDE.md`](CLAUDE.md), which Claude Code reads to understand VS2's format and best practices.

## Project Structure

```
vs2-shaders/
├── shadertoy/          # Source shaders (Shadertoy format)
├── vs2/                # Converted shaders (VS2 format)
├── tools/              # Validation scripts
├── CLAUDE.md           # Conversion guide for Claude Code
└── README.md
```

### `shadertoy/`
Original shader source files, typically copied from Shadertoy or other GLSL playgrounds. These use standard Shadertoy conventions (`mainImage`, `iTime`, `iResolution`, `iChannel0`, etc.).

### `vs2/`
Converted shaders ready to load in VS2. Each has:
- JSON manifest with uuid, parameters, and metadata
- VS2 variable conventions (`time`, `texCoord`, `fragColor`)
- Audio reactivity via `fftTex` sampling
- Proper alpha transparency for layer blending

### `tools/`
- `validate-vs2.sh` — Validates shader syntax before loading in VS2

## Converted Visuals

| Shader | Description | Audio Response |
|--------|-------------|----------------|
| **synthwave-drive** | Neon car driving through synthwave landscape with mountains, grid road, and striped sun | Bass pulses sun/fog, mids control grid glow and speed |
| **synthwave-canyon** | Layered terrain planes with depth fog | Each layer responds to different frequency band |
| **fractal-pyramid** | Raymarched fractal geometry with glow | Bass affects zoom, mids control rotation speed |
| **bumped-sinusoidal-warp** | Metallic warped surface with specular highlights | Multiple parameters tied to spectrum bands |
| **fftTex-debug** | Debug visualizer showing raw audio spectrum | Three display modes for understanding fftTex |

## Setting Up Your Own Conversion Workflow

Want to convert your own favorite Shadertoy shaders? Here's how:

### 1. Install Claude Code

Follow the setup at [claude.ai/claude-code](https://claude.ai/claude-code)

### 2. Create Project Structure

```bash
mkdir my-vs2-shaders
cd my-vs2-shaders
mkdir shadertoy vs2 tools
```

### 3. Add the CLAUDE.md Guide

Copy the [`CLAUDE.md`](CLAUDE.md) file from this repo into your project root. This teaches Claude Code how to:
- Convert Shadertoy syntax to VS2 format
- Add audio reactivity with `fftTex`
- Handle VS2's built-in variables
- Optimize for real-time performance

### 4. Add the Validator

Copy [`tools/validate-vs2.sh`](tools/validate-vs2.sh) and make it executable:

```bash
chmod +x tools/validate-vs2.sh
```

You'll need `glslangValidator` installed:
```bash
# macOS
brew install glslang

# Ubuntu/Debian
apt install glslang-tools
```

### 5. Find a Shader to Convert

Browse [Shadertoy](https://www.shadertoy.com) for something interesting. Good candidates:
- Single-pass shaders (avoid multi-buffer unless you want a challenge)
- Visually striking with clear geometric elements
- Not too computationally expensive

Save the shader code to `shadertoy/my-shader.glsl`

### 6. Run Claude Code

```bash
cd my-vs2-shaders
claude
```

Then ask:
> "Convert shadertoy/my-shader.glsl to VS2 format with audio reactivity. Make the [describe visual element] respond to bass."

Claude Code will:
1. Read your source shader
2. Consult CLAUDE.md for conversion rules
3. Create a new file in `vs2/` with the converted shader
4. Run the validator to check for errors

### 7. Load in VS2

1. Open VS2
2. Go to Material Editor
3. Load your converted `.glsl` file
4. Play some music and enjoy!

## Tips for Good Conversions

**Start simple** — Single-pass shaders with clear visual structure convert best.

**Identify reactive elements** — Before converting, think about what should respond to audio:
- Size/scale → Bass (kick drums)
- Rotation/movement speed → Mids (melody)
- Color/brightness → Highs (hi-hats, texture)
- Glow/bloom → Any band for impact

**Performance matters** — VS2 runs alongside your DAW. If a shader runs at 15 FPS, ask Claude to optimize it (reduce iterations, simplify noise functions).

**Iterate** — First conversion might not be perfect. Show Claude a screenshot, describe what's wrong, and ask for adjustments.

## Example Conversation

```
You: Convert shadertoy/cool-fractal.glsl to VS2.
     I want the fractal to pulse with the bass and
     change colors with the mids.

Claude: [Reads shader, creates vs2/cool-fractal.glsl with
        fftTex integration, validates, explains what
        each parameter does]

You: It's running at 12 FPS, can you optimize it?

Claude: [Reduces raymarch iterations, simplifies FBM,
        increases step size, re-validates]

You: The colors are too dark. Can you boost saturation?

Claude: [Adjusts color grading in postProcess function]
```

## Resources

- [VS2 Visual Synthesizer](https://www.imaginando.pt/products/vs-visual-synthesizer) — The target platform
- [Shadertoy](https://www.shadertoy.com) — Source of amazing shaders
- [The Book of Shaders](https://thebookofshaders.com) — Learn GLSL fundamentals
- [Claude Code](https://claude.ai/claude-code) — AI coding assistant

## License

Converted shaders retain their original licenses (typically CC BY-NC-SA for Shadertoy content). Original authors are credited in each shader's manifest.

Tools and documentation in this repo are MIT licensed.
