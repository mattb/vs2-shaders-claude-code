#!/bin/bash
# Validate VS2 GLSL shaders by adding implicit declarations

if [ -z "$1" ]; then
    echo "Usage: ./validate-vs2.sh <shader.glsl>"
    exit 1
fi

SHADER="$1"

# Extract parameter names from JSON manifest
PARAMS=$(grep -o '"name": *"[^"]*"' "$SHADER" | sed 's/"name": *"\([^"]*\)"/uniform float \1;/' | tr '\n' ' ')

# Create temp file with VS2 built-in declarations prepended
TEMP="/tmp/vs2_validate_$$.frag"

cat > "$TEMP" << 'HEADER'
#version 330
precision highp float;

// VS2 built-in uniforms
uniform float time;
uniform float alpha;
uniform vec4 color;
uniform vec2 resolution;
uniform sampler2D fftTex;

// VS2 varying (use global for desktop GL)
vec2 texCoord;

// VS2 output
out vec4 fragColor;

// Custom parameters from manifest
HEADER

echo "$PARAMS" >> "$TEMP"
echo "" >> "$TEMP"

# Strip the manifest comment block and precision block, append shader body
sed -n '/\*\//,$ p' "$SHADER" | tail -n +2 | \
    grep -v "#ifdef GL_ES" | \
    grep -v "precision highp float;" | \
    grep -v "#endif" >> "$TEMP"

echo "Validating: $SHADER"
echo "---"
glslangValidator -S frag "$TEMP" 2>&1
RESULT=$?

if [ $RESULT -eq 0 ]; then
    echo "✓ Shader is valid"
    rm "$TEMP"
else
    echo ""
    echo "Temp file for debugging: $TEMP"
fi

exit $RESULT
