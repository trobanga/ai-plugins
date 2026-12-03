# Bevy Shader Patterns

## The #import System

Bevy extends WGSL with a module import system. Shaders are not standalone — they can import from Bevy's built-in shader modules or from your own files.

### Module Path Imports (Bevy built-ins)
```wgsl
// Single item
#import bevy_pbr::forward_io::VertexOutput

// Multiple items from one module
#import bevy_pbr::{
    mesh_functions,
    view_transformations::position_world_to_clip
}

// Nested selective imports
#import bevy_pbr::{
    pbr_fragment::pbr_input_from_standard_material,
    pbr_functions::alpha_discard,
}
```

### Quoted Path Imports (your own files)
```wgsl
// Import from assets/ directory
#import "shaders/my_utils.wgsl"::my_function
#import "shaders/noise.wgsl"::{fbm, perlin}
```

### Commonly Used Bevy Imports

| Import | Provides |
|--------|----------|
| `bevy_pbr::forward_io::VertexOutput` | Standard vertex output struct (position, uv, normals, etc.) |
| `bevy_pbr::forward_io::FragmentOutput` | Standard fragment output struct |
| `bevy_pbr::mesh_functions` | `get_world_from_local()`, `mesh_position_local_to_world()`, `get_tag()` |
| `bevy_pbr::view_transformations::position_world_to_clip` | World-to-clip projection |
| `bevy_pbr::mesh_view_bindings::globals` | `globals.time` (seconds since startup), `globals.delta_time` |
| `bevy_pbr::pbr_fragment::pbr_input_from_standard_material` | Generate PBR input from standard bindings |
| `bevy_pbr::pbr_functions::apply_pbr_lighting` | Apply full PBR lighting pipeline |
| `bevy_pbr::pbr_functions::alpha_discard` | Alpha cutoff discard |
| `bevy_pbr::pbr_functions::main_pass_post_lighting_processing` | Fog, tonemapping, debanding |
| `bevy_core_pipeline::fullscreen_vertex_shader::FullscreenVertexOutput` | For post-processing (fullscreen triangle) |
| `bevy_pbr::prepass_io::{VertexOutput, FragmentOutput}` | Prepass variants |
| `bevy_pbr::pbr_deferred_functions::deferred_output` | Deferred rendering output |

## #{MATERIAL_BIND_GROUP} Placeholder

Bevy dynamically assigns the bind group index for material data. **Never hardcode it.**

```wgsl
// Correct — Bevy substitutes the actual group number
@group(#{MATERIAL_BIND_GROUP}) @binding(0) var<uniform> color: vec4<f32>;

// Wrong — may conflict with Bevy's internal groups
@group(2) @binding(0) var<uniform> color: vec4<f32>;
```

For non-material shaders (compute, post-processing), you manage groups yourself:
```wgsl
@group(0) @binding(0) var screen_texture: texture_2d<f32>;
@group(0) @binding(1) var texture_sampler: sampler;
```

## AsBindGroup ↔ WGSL Mapping

The Rust `AsBindGroup` derive macro generates GPU bindings from struct fields. Each attribute maps to a WGSL declaration:

### Uniform Binding
```rust
// Rust side
#[derive(AsBindGroup)]
struct MyMaterial {
    #[uniform(0)]
    color: LinearRgba,
    #[uniform(0)]  // same binding = same struct
    intensity: f32,
}
```
```wgsl
// WGSL side
struct MyMaterial {
    color: vec4<f32>,
    intensity: f32,
};
@group(#{MATERIAL_BIND_GROUP}) @binding(0) var<uniform> material: MyMaterial;
```

When multiple fields share the same `#[uniform(N)]` index, they're packed into one struct.

### Storage Buffer Binding
```rust
// Rust side
#[derive(AsBindGroup)]
struct MyMaterial {
    #[storage(0, read_only)]
    colors: Handle<ShaderBuffer>,
}
```
```wgsl
// WGSL side
@group(#{MATERIAL_BIND_GROUP}) @binding(0) var<storage, read> colors: array<vec4<f32>, 5>;
```

### Texture and Sampler Bindings
```rust
// Rust side
#[derive(AsBindGroup)]
struct MyMaterial {
    #[uniform(0)]
    color: LinearRgba,
    #[texture(1)]
    #[sampler(2)]
    color_texture: Option<Handle<Image>>,
}
```
```wgsl
// WGSL side
@group(#{MATERIAL_BIND_GROUP}) @binding(0) var<uniform> material_color: vec4<f32>;
@group(#{MATERIAL_BIND_GROUP}) @binding(1) var material_color_texture: texture_2d<f32>;
@group(#{MATERIAL_BIND_GROUP}) @binding(2) var material_color_sampler: sampler;
```

## Implementing the Material Trait

```rust
#[derive(Asset, TypePath, AsBindGroup, Debug, Clone)]
struct CustomMaterial {
    #[uniform(0)]
    color: LinearRgba,
}

impl Material for CustomMaterial {
    fn fragment_shader() -> ShaderRef {
        "shaders/custom_material.wgsl".into()
    }

    // Override vertex_shader() only if you need custom vertex processing
    fn vertex_shader() -> ShaderRef {
        "shaders/custom_material.wgsl".into()
    }

    // Override for shader defs, blend modes, etc.
    fn specialize(
        _pipeline: &MaterialPipeline<Self>,
        descriptor: &mut RenderPipelineDescriptor,
        _layout: &MeshVertexBufferLayoutRef,
        key: MaterialPipelineKey<Self>,
    ) -> Result<(), SpecializedMeshPipelineError> {
        // Add shader defs
        if some_condition {
            descriptor.vertex.shader_defs.push("MY_FEATURE".into());
            if let Some(ref mut frag) = descriptor.fragment {
                frag.shader_defs.push("MY_FEATURE".into());
            }
        }
        Ok(())
    }
}
```

Register the plugin:
```rust
app.add_plugins(MaterialPlugin::<CustomMaterial>::default());
```

## Shader Defs (Conditional Compilation)

### WGSL Side
```wgsl
#ifdef IS_RED
    return vec4<f32>(1.0, 0.0, 0.0, 1.0);
#else
    return material.color;
#endif

// Bevy also provides some built-in shader defs:
#ifdef SIXTEEN_BYTE_ALIGNMENT
    // WebGL2 padding
    _padding: vec3<f32>
#endif

#ifdef PREPASS_PIPELINE
    // Prepass-specific code
#endif
```

### Rust Side — Controlling Shader Defs
```rust
// Boolean def (presence = true)
descriptor.vertex.shader_defs.push("IS_RED".into());

// Value def
descriptor.vertex.shader_defs.push(ShaderDefVal::Int("MAX_LIGHTS".into(), 16));
```

## ExtendedMaterial Pattern

Extend `StandardMaterial` with custom shader logic without reimplementing PBR:

### Rust Side
```rust
#[derive(Asset, AsBindGroup, TypePath, Debug, Clone)]
struct MyExtension {
    #[uniform(100)]  // high binding number to avoid conflicts
    quantize_steps: u32,
}

impl MaterialExtension for MyExtension {
    fn fragment_shader() -> ShaderRef {
        "shaders/extended_material.wgsl".into()
    }

    fn deferred_fragment_shader() -> ShaderRef {
        "shaders/extended_material.wgsl".into()
    }
}

// Register as ExtendedMaterial
app.add_plugins(MaterialPlugin::<ExtendedMaterial<StandardMaterial, MyExtension>>::default());
```

### WGSL Side
```wgsl
#import bevy_pbr::{
    pbr_fragment::pbr_input_from_standard_material,
    pbr_functions::alpha_discard,
}

#ifdef PREPASS_PIPELINE
#import bevy_pbr::{
    prepass_io::{VertexOutput, FragmentOutput},
    pbr_deferred_functions::deferred_output,
}
#else
#import bevy_pbr::{
    forward_io::{VertexOutput, FragmentOutput},
    pbr_functions::{apply_pbr_lighting, main_pass_post_lighting_processing},
}
#endif

struct MyExtendedMaterial {
    quantize_steps: u32,
#ifdef SIXTEEN_BYTE_ALIGNMENT
    _webgl2_padding_8b: u32,
    _webgl2_padding_12b: u32,
    _webgl2_padding_16b: u32,
#endif
}

@group(#{MATERIAL_BIND_GROUP}) @binding(100)
var<uniform> my_extended_material: MyExtendedMaterial;

@fragment
fn fragment(in: VertexOutput, @builtin(front_facing) is_front: bool) -> FragmentOutput {
    var pbr_input = pbr_input_from_standard_material(in, is_front);

    // Modify PBR input before lighting
    pbr_input.material.base_color.b = pbr_input.material.base_color.r;
    pbr_input.material.base_color = alpha_discard(pbr_input.material, pbr_input.material.base_color);

#ifdef PREPASS_PIPELINE
    let out = deferred_output(in, pbr_input);
#else
    var out: FragmentOutput;
    out.color = apply_pbr_lighting(pbr_input);

    // Custom post-lighting modification
    out.color = vec4<f32>(vec4<u32>(out.color * f32(my_extended_material.quantize_steps))) / f32(my_extended_material.quantize_steps);

    out.color = main_pass_post_lighting_processing(pbr_input, out.color);
#endif

    return out;
}
```

## Compute Shader Pipeline

### WGSL Side
```wgsl
@group(0) @binding(0) var<uniform> config: MyConfig;
@group(0) @binding(1) var<storage, read_write> data: array<f32>;

struct MyConfig {
    count: u32,
}

@compute @workgroup_size(64, 1, 1)
fn main(@builtin(global_invocation_id) gid: vec3<u32>) {
    if gid.x >= config.count { return; }
    data[gid.x] = data[gid.x] * 2.0;
}
```

### Rust Side (simplified)
Compute shaders in Bevy use `ComputePipeline` with a custom node in the render graph. See `examples/shader/compute_shader_game_of_life.rs` for the full setup involving:
- `AsBindGroup` for compute bindings
- `ComputePipelineDescriptor`
- Render graph node implementation
- Workgroup dispatch

### Workgroup Size Guidelines
- **1D data** (arrays): `@workgroup_size(64, 1, 1)` or `(256, 1, 1)`
- **2D data** (images): `@workgroup_size(8, 8, 1)` or `(16, 16, 1)`
- **3D data** (volumes): `@workgroup_size(4, 4, 4)`
- Total threads per workgroup should be 64-256 for best GPU occupancy

## WebGL2 Alignment

WebGL2 requires uniform structs to be 16-byte aligned. Use Bevy's built-in shader def:

```wgsl
struct PostProcessSettings {
    intensity: f32,
#ifdef SIXTEEN_BYTE_ALIGNMENT
    _webgl2_padding: vec3<f32>
#endif
}
```

This padding is only included when targeting WebGL2, keeping native builds clean.

## MeshTag for Per-Instance Data

Use `MeshTag` to pass a `u32` identifier per mesh instance, accessible in shaders via `mesh_functions::get_tag()`:

```rust
// Rust side
commands.spawn((
    Mesh3d(mesh.clone()),
    MeshMaterial3d(material.clone()),
    MeshTag(color_index),
));
```

```wgsl
// WGSL side
#import bevy_pbr::mesh_functions

@vertex
fn vertex(vertex: Vertex) -> VertexOutput {
    let tag = mesh_functions::get_tag(vertex.instance_index);
    out.color = colors[tag];
    // ...
}
```
