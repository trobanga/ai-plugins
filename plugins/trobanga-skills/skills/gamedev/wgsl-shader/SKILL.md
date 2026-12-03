---
name: wgsl-shader
description: Use when writing, reviewing, or debugging WGSL shaders, whether for Bevy game engine or general WebGPU. Covers WGSL language syntax (types, builtins, attributes, control flow), Bevy shader conventions (#import system, AsBindGroup mapping, shader defs, ExtendedMaterial), compute shaders, post-processing effects, and common shader recipes. Invoke this skill when working with .wgsl files, custom materials, render pipelines, or GPU compute.
---

# WGSL Shader Skill

Comprehensive guidance for writing WGSL shaders, with deep coverage of Bevy engine integration.

## When to Use This Skill

- Writing or modifying `.wgsl` shader files
- Creating custom Bevy materials (`AsBindGroup`, `Material` trait)
- Building compute shader pipelines
- Implementing post-processing effects
- Debugging shader compilation errors
- Extending `StandardMaterial` with custom logic

## Quick Decision Tree

**What kind of shader are you writing?**

| Goal | Pattern | Template |
|------|---------|----------|
| Custom surface look | Fragment-only material | `references/common_recipes.md` → Basic custom material |
| Custom vertex transformation | Vertex + fragment material | `references/common_recipes.md` → Custom vertex + fragment |
| Tweak PBR lighting | `ExtendedMaterial` | `references/bevy_shader_patterns.md` → ExtendedMaterial |
| Fullscreen effect | Post-processing | `references/common_recipes.md` → Post-processing |
| GPU computation | Compute shader | `references/common_recipes.md` → Compute shader |
| Pass bulk data to GPU | Storage buffer | `references/common_recipes.md` → Storage buffer |
| Animate over time | Use `globals.time` | `references/common_recipes.md` → Animated shader |

## Key WGSL Essentials

### Most-Used Types
```wgsl
// Scalars
f32, i32, u32, bool

// Vectors (2, 3, 4 components)
vec2<f32>, vec3<f32>, vec4<f32>
vec2f, vec3f, vec4f  // shorthand aliases

// Matrices
mat2x2<f32>, mat3x3<f32>, mat4x4<f32>
```

### Address Spaces
```wgsl
var<uniform>    // small, read-only, fast (uniforms)
var<storage>    // large arrays, read-only by default
var<storage, read_write>  // large arrays, mutable (compute)
var<private>    // per-invocation scratch
var<workgroup>  // shared within workgroup (compute)
```

### Entry Point Attributes
```wgsl
@vertex     fn vertex_main(...)  -> VertexOutput { ... }
@fragment   fn fragment(...)     -> @location(0) vec4<f32> { ... }
@compute @workgroup_size(8, 8, 1) fn main(...) { ... }
```

## Key Bevy Conventions

### The #import System
```wgsl
// Module path imports
#import bevy_pbr::forward_io::VertexOutput
#import bevy_pbr::mesh_view_bindings::globals

// Selective imports
#import bevy_pbr::{
    mesh_functions,
    view_transformations::position_world_to_clip
}

// Quoted path imports (from assets/)
#import "shaders/my_utils.wgsl"::my_function
```

### AsBindGroup ↔ WGSL Mapping
The Rust-side `AsBindGroup` attributes map directly to WGSL bindings:

| Rust attribute | WGSL declaration |
|----------------|-----------------|
| `#[uniform(0)]` | `@group(#{MATERIAL_BIND_GROUP}) @binding(0) var<uniform> val: Type` |
| `#[storage(0)]` | `@group(#{MATERIAL_BIND_GROUP}) @binding(0) var<storage> val: array<T>` |
| `#[storage(0, read_only)]` | `@group(#{MATERIAL_BIND_GROUP}) @binding(0) var<storage, read> val: array<T>` |
| `#[texture(1)]` | `@group(#{MATERIAL_BIND_GROUP}) @binding(1) var tex: texture_2d<f32>` |
| `#[sampler(2)]` | `@group(#{MATERIAL_BIND_GROUP}) @binding(2) var samp: sampler` |

`#{MATERIAL_BIND_GROUP}` is a Bevy placeholder — never hardcode the group number for materials.

### Shader Defs (Conditional Compilation)
```wgsl
#ifdef IS_RED
    return vec4<f32>(1.0, 0.0, 0.0, 1.0);
#else
    return material.color;
#endif
```

Controlled from Rust via `ShaderDefVal` in the `Material` trait's `specialize()` method.

## Common Pitfalls

1. **Hardcoding bind group numbers for materials** — Always use `#{MATERIAL_BIND_GROUP}`, not `@group(2)`
2. **WebGL2 struct alignment** — Structs must be 16-byte aligned on WebGL2. Add padding fields under `#ifdef SIXTEEN_BYTE_ALIGNMENT`
3. **Forgetting `read` qualifier on storage** — `var<storage>` defaults to read-only in WGSL, but Bevy's `#[storage(N, read_only)]` maps to `var<storage, read>` explicitly
4. **Mixing up `textureSample` vs `textureLoad`** — `textureSample` uses a sampler (filtering/interpolation); `textureLoad` reads exact texels (no sampler, requires integer coords)
5. **Swizzle gotcha** — `vec3(1.0)` creates `vec3(1.0, 1.0, 1.0)` (broadcast), but `vec3(v2, 1.0)` requires `v2` to be `vec2`

## References

Load these as needed for detailed information:

- `references/wgsl_language.md` — Full WGSL language reference (types, builtins, control flow, operators)
- `references/bevy_shader_patterns.md` — Bevy shader integration (#import, AsBindGroup, ExtendedMaterial, compute pipelines, shader defs)
- `references/common_recipes.md` — Copy-paste shader templates for common use cases
