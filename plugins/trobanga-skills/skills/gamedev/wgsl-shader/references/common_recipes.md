# Common Shader Recipes

Copy-paste templates for common Bevy shader use cases.

## Basic Custom Material (Fragment Only)

The simplest custom material — just a fragment shader with a uniform color.

**Rust:**
```rust
#[derive(Asset, TypePath, AsBindGroup, Debug, Clone)]
struct CustomMaterial {
    #[uniform(0)]
    color: LinearRgba,
    #[texture(1)]
    #[sampler(2)]
    color_texture: Option<Handle<Image>>,
}

impl Material for CustomMaterial {
    fn fragment_shader() -> ShaderRef {
        "shaders/custom_material.wgsl".into()
    }
}
```

**WGSL:**
```wgsl
#import bevy_pbr::forward_io::VertexOutput

@group(#{MATERIAL_BIND_GROUP}) @binding(0) var<uniform> material_color: vec4<f32>;
@group(#{MATERIAL_BIND_GROUP}) @binding(1) var material_color_texture: texture_2d<f32>;
@group(#{MATERIAL_BIND_GROUP}) @binding(2) var material_color_sampler: sampler;

@fragment
fn fragment(mesh: VertexOutput) -> @location(0) vec4<f32> {
    return material_color * textureSample(material_color_texture, material_color_sampler, mesh.uv);
}
```

## Custom Vertex + Fragment Shader

When you need to transform vertices (e.g., per-instance coloring via storage buffer).

**WGSL:**
```wgsl
#import bevy_pbr::{
    mesh_functions,
    view_transformations::position_world_to_clip
}

@group(#{MATERIAL_BIND_GROUP}) @binding(0) var<storage, read> colors: array<vec4<f32>, 5>;

struct Vertex {
    @builtin(instance_index) instance_index: u32,
    @location(0) position: vec3<f32>,
};

struct VertexOutput {
    @builtin(position) clip_position: vec4<f32>,
    @location(0) world_position: vec4<f32>,
    @location(1) color: vec4<f32>,
};

@vertex
fn vertex(vertex: Vertex) -> VertexOutput {
    var out: VertexOutput;
    let tag = mesh_functions::get_tag(vertex.instance_index);
    var world_from_local = mesh_functions::get_world_from_local(vertex.instance_index);
    out.world_position = mesh_functions::mesh_position_local_to_world(world_from_local, vec4(vertex.position, 1.0));
    out.clip_position = position_world_to_clip(out.world_position.xyz);
    out.color = colors[tag];
    return out;
}

@fragment
fn fragment(mesh: VertexOutput) -> @location(0) vec4<f32> {
    return mesh.color;
}
```

## Storage Buffer Access

Pass large arrays of data to the GPU.

**Rust:**
```rust
#[derive(Asset, TypePath, AsBindGroup, Debug, Clone)]
struct CustomMaterial {
    #[storage(0, read_only)]
    colors: Handle<ShaderBuffer>,
}

impl Material for CustomMaterial {
    fn vertex_shader() -> ShaderRef { "shaders/my_shader.wgsl".into() }
    fn fragment_shader() -> ShaderRef { "shaders/my_shader.wgsl".into() }
}

// Creating the buffer
let colors = buffers.add(ShaderBuffer::from(vec![
    [1.0f32, 0.0, 0.0, 1.0],
    [0.0, 1.0, 0.0, 1.0],
]));

// Updating at runtime
let buffer = buffers.get_mut(&material.colors).unwrap();
buffer.set_data(new_color_data);
```

**WGSL:**
```wgsl
@group(#{MATERIAL_BIND_GROUP}) @binding(0) var<storage, read> colors: array<vec4<f32>, 5>;
```

## Animated Shader (Using globals.time)

Animate effects using Bevy's built-in time uniform.

**WGSL:**
```wgsl
#import bevy_pbr::{
    mesh_view_bindings::globals,
    forward_io::VertexOutput,
}

@fragment
fn fragment(in: VertexOutput) -> @location(0) vec4<f32> {
    let speed = 2.0;
    let t = globals.time * speed;

    let r = sin(t) * 0.5 + 0.5;
    let g = sin(t + 2.094) * 0.5 + 0.5;  // +2π/3
    let b = sin(t + 4.189) * 0.5 + 0.5;  // +4π/3

    let distance_to_center = distance(in.uv, vec2<f32>(0.5)) * 1.4;

    return vec4<f32>(r, g, b, 1.0) * (1.0 - distance_to_center);
}
```

## Post-Processing Effect

Fullscreen shader applied after the scene is rendered.

**WGSL:**
```wgsl
#import bevy_core_pipeline::fullscreen_vertex_shader::FullscreenVertexOutput

@group(0) @binding(0) var screen_texture: texture_2d<f32>;
@group(0) @binding(1) var texture_sampler: sampler;

struct PostProcessSettings {
    intensity: f32,
#ifdef SIXTEEN_BYTE_ALIGNMENT
    _webgl2_padding: vec3<f32>
#endif
}
@group(0) @binding(2) var<uniform> settings: PostProcessSettings;

@fragment
fn fragment(in: FullscreenVertexOutput) -> @location(0) vec4<f32> {
    let offset = settings.intensity;

    // Chromatic aberration
    return vec4<f32>(
        textureSample(screen_texture, texture_sampler, in.uv + vec2<f32>(offset, -offset)).r,
        textureSample(screen_texture, texture_sampler, in.uv + vec2<f32>(-offset, 0.0)).g,
        textureSample(screen_texture, texture_sampler, in.uv + vec2<f32>(0.0, offset)).b,
        1.0
    );
}
```

Note: Post-processing requires a custom render graph node on the Rust side. See `examples/shader/post_processing.rs`.

## Compute Shader (Game of Life Style)

GPU compute with double-buffered textures.

**WGSL:**
```wgsl
@group(0) @binding(0) var input: texture_storage_2d<rgba32float, read>;
@group(0) @binding(1) var output: texture_storage_2d<rgba32float, write>;

fn hash(value: u32) -> u32 {
    var state = value;
    state = state ^ 2747636419u;
    state = state * 2654435769u;
    state = state ^ (state >> 16u);
    state = state * 2654435769u;
    state = state ^ (state >> 16u);
    state = state * 2654435769u;
    return state;
}

fn random_float(value: u32) -> f32 {
    return f32(hash(value)) / 4294967295.0;
}

@compute @workgroup_size(8, 8, 1)
fn init(@builtin(global_invocation_id) id: vec3<u32>) {
    let location = vec2<i32>(i32(id.x), i32(id.y));
    let rand = random_float((id.y << 16u) | id.x);
    let alive = f32(rand > 0.9);
    textureStore(output, location, vec4(1.0, 1.0, 1.0, alive));
}

@compute @workgroup_size(8, 8, 1)
fn update(@builtin(global_invocation_id) id: vec3<u32>) {
    let loc = vec2<i32>(i32(id.x), i32(id.y));

    // Count alive neighbors
    var n = 0;
    for (var dx = -1; dx <= 1; dx++) {
        for (var dy = -1; dy <= 1; dy++) {
            if dx == 0 && dy == 0 { continue; }
            n += i32(textureLoad(input, loc + vec2(dx, dy)).a);
        }
    }

    let currently_alive = textureLoad(input, loc).a > 0.5;
    let alive = (n == 3) || (n == 2 && currently_alive);
    textureStore(output, loc, vec4(1.0, 1.0, 1.0, f32(alive)));
}
```

## Color Space Conversion (Oklab)

Perceptually uniform color blending.

```wgsl
fn oklab_to_linear_srgb(c: vec3<f32>) -> vec3<f32> {
    let L = c.x;
    let a = c.y;
    let b = c.z;

    let l_ = L + 0.3963377774 * a + 0.2158037573 * b;
    let m_ = L - 0.1055613458 * a - 0.0638541728 * b;
    let s_ = L - 0.0894841775 * a - 1.2914855480 * b;

    let l = l_ * l_ * l_;
    let m = m_ * m_ * m_;
    let s = s_ * s_ * s_;

    return vec3<f32>(
        4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
       -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
       -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s,
    );
}

fn linear_srgb_to_oklab(c: vec3<f32>) -> vec3<f32> {
    let l = 0.4122214708 * c.r + 0.5363325363 * c.g + 0.0514459929 * c.b;
    let m = 0.2119034982 * c.r + 0.6806995451 * c.g + 0.1073969566 * c.b;
    let s = 0.0883024619 * c.r + 0.2817188376 * c.g + 0.6299787005 * c.b;

    let l_ = pow(l, 1.0 / 3.0);
    let m_ = pow(m, 1.0 / 3.0);
    let s_ = pow(s, 1.0 / 3.0);

    return vec3<f32>(
        0.2104542553 * l_ + 0.7936177850 * m_ - 0.0040720468 * s_,
        1.9779984951 * l_ - 2.4285922050 * m_ + 0.4505937099 * s_,
        0.0259040371 * l_ + 0.7827717662 * m_ - 0.8086757660 * s_,
    );
}
```

**Usage:** Blend colors in oklab for perceptually smooth gradients:
```wgsl
let color_a_lab = linear_srgb_to_oklab(color_a.rgb);
let color_b_lab = linear_srgb_to_oklab(color_b.rgb);
let blended = oklab_to_linear_srgb(mix(color_a_lab, color_b_lab, t));
```

## Noise Functions

### Simple Hash-Based Noise
```wgsl
fn hash21(p: vec2<f32>) -> f32 {
    var p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

fn hash22(p: vec2<f32>) -> vec2<f32> {
    let n = vec3(dot(p, vec2(127.1, 311.7)),
                 dot(p, vec2(269.5, 183.3)),
                 dot(p, vec2(419.2, 371.9)));
    return fract(sin(n.xy) * 43758.5453);
}
```

### Value Noise
```wgsl
fn value_noise(p: vec2<f32>) -> f32 {
    let i = floor(p);
    let f = fract(p);
    let u = f * f * (3.0 - 2.0 * f); // smoothstep

    return mix(
        mix(hash21(i + vec2(0.0, 0.0)), hash21(i + vec2(1.0, 0.0)), u.x),
        mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
        u.y
    );
}
```

### Fractal Brownian Motion (FBM)
```wgsl
fn fbm(p: vec2<f32>, octaves: i32) -> f32 {
    var value = 0.0;
    var amplitude = 0.5;
    var pos = p;
    for (var i = 0; i < octaves; i++) {
        value += amplitude * value_noise(pos);
        pos *= 2.0;
        amplitude *= 0.5;
    }
    return value;
}
```

## Screen-Space UV Patterns

### Aspect-Corrected UVs
```wgsl
@fragment
fn fragment(in: VertexOutput) -> @location(0) vec4<f32> {
    // in.uv is 0..1, but may be stretched
    let dims = vec2<f32>(textureDimensions(screen_texture));
    let aspect = dims.x / dims.y;
    var uv = in.uv;
    uv.x *= aspect;  // correct for aspect ratio
    // ...
}
```

### Distance Field Circle
```wgsl
let center = vec2(0.5);
let d = distance(in.uv, center);
let circle = smoothstep(0.3, 0.29, d);  // radius 0.3, soft edge
return vec4(vec3(circle), 1.0);
```

### Grid Pattern
```wgsl
let grid_size = 10.0;
let grid = step(0.05, fract(in.uv * grid_size));  // thin lines
let pattern = grid.x * grid.y;  // 1 inside cells, 0 on lines
return vec4(vec3(pattern), 1.0);
```
