#version 440
// Procedural starfield: the wallpaper fallback when no telescope image is
// available. Three layers of hash-placed stars plus two faint nebula glows in
// the LCARS blue and coral. Static (no time uniform) so it costs nothing idle.
// Compile with scripts/build-shaders.sh → starfield.frag.qsb

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 resolution;
    float seed;
};

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// One layer: the screen is split into cells of `cell` px; a `density` share of
// cells holds one star of radius `size` px at a random spot in the cell.
vec3 stars(vec2 uv, float cell, float density, float size) {
    vec2 g = uv * resolution / cell;
    vec2 id = floor(g);
    vec2 f = fract(g);
    float h = hash(id + seed);
    if (h > density) return vec3(0.0);
    vec2 pos = vec2(hash(id + 1.3 + seed), hash(id + 7.1 + seed));
    float d = length(f - pos) * cell;
    float b = smoothstep(size, 0.0, d) * (0.35 + 0.65 * hash(id + 3.7 + seed));
    vec3 tint = mix(vec3(0.85, 0.90, 1.0), vec3(1.0, 0.82, 0.72), hash(id + 9.2 + seed));
    return tint * b;
}

void main() {
    vec2 uv = qt_TexCoord0;
    vec3 c = stars(uv, 6.0, 0.03, 0.9)
           + stars(uv, 19.0, 0.10, 1.4)
           + stars(uv, 53.0, 0.22, 2.2);
    float aspect = resolution.x / max(resolution.y, 1.0);
    float n1 = smoothstep(0.75, 0.0, length((uv - vec2(0.68, 0.42)) * vec2(aspect, 1.0) * 0.9));
    float n2 = smoothstep(0.60, 0.0, length((uv - vec2(0.30, 0.82)) * vec2(aspect, 1.0) * 0.9));
    c += 0.10 * n1 * vec3(0.216, 0.651, 0.820) + 0.06 * n2 * vec3(1.0, 0.592, 0.482);
    fragColor = vec4(c, 1.0) * qt_Opacity;
}
