# WGSL Language Reference

## Scalar Types

| Type | Description |
|------|-------------|
| `f32` | 32-bit float |
| `f16` | 16-bit float (requires `f16` extension) |
| `i32` | 32-bit signed integer |
| `u32` | 32-bit unsigned integer |
| `bool` | Boolean |

## Vector Types

```wgsl
vec2<f32>, vec3<f32>, vec4<f32>   // float vectors
vec2<i32>, vec3<i32>, vec4<i32>   // signed int vectors
vec2<u32>, vec3<u32>, vec4<u32>   // unsigned int vectors
vec2<bool>, vec3<bool>, vec4<bool> // boolean vectors

// Shorthand aliases
vec2f, vec3f, vec4f   // = vec2<f32>, vec3<f32>, vec4<f32>
vec2i, vec3i, vec4i   // = vec2<i32>, vec3<i32>, vec4<i32>
vec2u, vec3u, vec4u   // = vec2<u32>, vec3<u32>, vec4<u32>
vec2h, vec3h, vec4h   // = vec2<f16>, vec3<f16>, vec4<f16>
```

### Constructors
```wgsl
vec3<f32>(1.0, 2.0, 3.0)   // explicit components
vec3(1.0, 2.0, 3.0)         // type inferred
vec3(1.0)                    // broadcast: vec3(1.0, 1.0, 1.0)
vec3(v2, 1.0)                // from vec2 + scalar
vec4(v3, 1.0)                // from vec3 + scalar
vec4(v2, v2)                 // from two vec2s
```

### Swizzling
```wgsl
let v = vec4(1.0, 2.0, 3.0, 4.0);
v.xy      // vec2(1.0, 2.0)
v.zw      // vec2(3.0, 4.0)
v.rgb     // vec3(1.0, 2.0, 3.0)  — rgba aliases
v.xyx     // vec3(1.0, 2.0, 1.0)  — repeats allowed
```

## Matrix Types

```wgsl
mat2x2<f32>   // 2 columns, 2 rows
mat3x3<f32>   // 3 columns, 3 rows
mat4x4<f32>   // 4 columns, 4 rows
mat2x3<f32>   // 2 columns, 3 rows (non-square)

// Shorthand
mat2x2f, mat3x3f, mat4x4f
```

Matrix access: `m[col]` returns a column vector, `m[col][row]` returns a scalar.

## Variable Declarations

```wgsl
let x = 5.0;              // immutable, type inferred
let x: f32 = 5.0;         // immutable, explicit type
var y = 5.0;               // mutable (function scope)
var y: f32 = 5.0;          // mutable, explicit type
const PI = 3.14159;        // compile-time constant
override SPEED: f32 = 1.0; // pipeline-overridable constant
```

- `let` — immutable, evaluated at runtime
- `var` — mutable, evaluated at runtime
- `const` — evaluated at shader-creation time (compile-time)
- `override` — set when creating the pipeline, constant during execution

## Address Spaces

```wgsl
// Module scope (global)
@group(0) @binding(0) var<uniform> data: MyStruct;        // small, read-only, fast
@group(0) @binding(1) var<storage> buf: array<vec4<f32>>;  // large, read-only
@group(0) @binding(2) var<storage, read_write> out: array<f32>; // large, mutable

// Function scope
var<private> scratch: f32;     // per-invocation private data
var<function> local: f32;      // same as bare `var` in function

// Compute only
var<workgroup> shared: array<f32, 64>;  // shared within workgroup
```

### Texture and Sampler Variables
```wgsl
var tex: texture_2d<f32>;                          // 2D sampled texture
var tex3d: texture_3d<f32>;                        // 3D texture
var tex_cube: texture_cube<f32>;                   // cubemap
var tex_arr: texture_2d_array<f32>;                // 2D texture array
var depth_tex: texture_depth_2d;                   // depth texture
var storage_tex: texture_storage_2d<rgba8unorm, write>;  // storage texture
var samp: sampler;                                 // filtering sampler
var samp_cmp: sampler_comparison;                  // depth comparison sampler
```

## Structs

```wgsl
struct VertexInput {
    @location(0) position: vec3<f32>,
    @location(1) normal: vec3<f32>,
    @location(2) uv: vec2<f32>,
};

struct VertexOutput {
    @builtin(position) clip_position: vec4<f32>,
    @location(0) world_position: vec4<f32>,
    @location(1) uv: vec2<f32>,
};
```

## Arrays

```wgsl
// Fixed-size
var arr: array<f32, 5>;
let a = array<f32, 3>(1.0, 2.0, 3.0);

// Runtime-sized (only in storage buffers, must be last struct member)
var<storage> data: array<vec4<f32>>;
let len = arrayLength(&data);
```

## Attributes

### Entry Point Attributes
```wgsl
@vertex       // vertex shader entry point
@fragment     // fragment shader entry point
@compute      // compute shader entry point
@workgroup_size(x, y, z)  // compute workgroup dimensions
```

### Binding Attributes
```wgsl
@group(N)     // bind group index
@binding(N)   // binding index within group
@location(N)  // vertex attribute or inter-stage variable location
```

### Built-in Values
```wgsl
// Vertex builtins
@builtin(vertex_index) vid: u32          // vertex index
@builtin(instance_index) iid: u32       // instance index
@builtin(position) pos: vec4<f32>       // output clip position

// Fragment builtins
@builtin(position) frag_coord: vec4<f32> // fragment coordinates (pixel)
@builtin(front_facing) is_front: bool    // face orientation
@builtin(sample_index) sample: u32       // MSAA sample index

// Compute builtins
@builtin(global_invocation_id) gid: vec3<u32>    // global thread ID
@builtin(local_invocation_id) lid: vec3<u32>     // thread ID within workgroup
@builtin(workgroup_id) wid: vec3<u32>            // workgroup ID
@builtin(num_workgroups) nwg: vec3<u32>          // total workgroups dispatched
@builtin(local_invocation_index) idx: u32        // flattened local ID
```

### Other Attributes
```wgsl
@align(N)        // struct member alignment
@size(N)         // struct member size
@interpolate(type, sampling)  // interpolation mode
  // types: perspective, linear, flat
  // sampling: center, centroid, sample
@invariant       // exact same result for same input (prevents z-fighting)
@must_use        // function return value must be used
```

## Control Flow

```wgsl
// If/else
if condition {
    // ...
} else if other {
    // ...
} else {
    // ...
}

// For loop
for (var i = 0u; i < 10u; i++) {
    // ...
}

// While loop
while condition {
    // ...
}

// Loop (infinite, use break)
loop {
    if !condition { break; }
    // ...
    continuing {
        // runs at end of each iteration (like for-loop increment)
    }
}

// Switch
switch value {
    case 0u: { /* ... */ }
    case 1u, 2u: { /* multiple values */ }
    default: { /* ... */ }
}

// Special statements
break;       // exit loop
continue;    // next iteration
return expr; // return from function
discard;     // discard fragment (fragment shader only)
```

## Operators

### Arithmetic
`+`, `-`, `*`, `/`, `%` — work on scalars and vectors (component-wise)

### Comparison
`==`, `!=`, `<`, `>`, `<=`, `>=` — return `bool` for scalars, `vec<bool>` for vectors

### Logical
`&&`, `||`, `!` — short-circuit for scalars only

### Bitwise
`&`, `|`, `^`, `~`, `<<`, `>>`

### Assignment
`=`, `+=`, `-=`, `*=`, `/=`, `%=`, `&=`, `|=`, `^=`, `<<=`, `>>=`

## Built-in Functions

### Math — Scalar and Vector
```wgsl
abs(x)              // absolute value
ceil(x), floor(x)   // rounding
round(x)            // round to nearest even
clamp(x, lo, hi)    // clamp to range
min(a, b), max(a, b)
sign(x)             // -1, 0, or 1
step(edge, x)       // 0 if x < edge, else 1
smoothstep(lo, hi, x) // Hermite interpolation
mix(a, b, t)        // linear interpolation: a*(1-t) + b*t
fract(x)            // fractional part
saturate(x)         // clamp(x, 0.0, 1.0)
```

### Math — Trigonometric
```wgsl
sin(x), cos(x), tan(x)
asin(x), acos(x), atan(x)
atan2(y, x)         // two-argument arctangent
sinh(x), cosh(x), tanh(x)
radians(deg), degrees(rad)
```

### Math — Exponential
```wgsl
exp(x), exp2(x)     // e^x, 2^x
log(x), log2(x)     // natural log, log base 2
pow(base, exp)       // base^exp
sqrt(x), inverseSqrt(x)
```

### Vector Operations
```wgsl
dot(a, b)            // dot product
cross(a, b)          // cross product (vec3 only)
length(v)            // magnitude
distance(a, b)       // distance between points
normalize(v)         // unit vector
reflect(incident, normal)
refract(incident, normal, eta)
faceForward(n, i, nref)
```

### Matrix Operations
```wgsl
transpose(m)         // transpose
determinant(m)       // determinant (square matrices)
```

### Texture Functions
```wgsl
// Sampled textures (use with sampler)
textureSample(tex, samp, coords)                    // basic sample
textureSample(tex, samp, coords, offset)            // with texel offset
textureSampleBias(tex, samp, coords, bias)          // with mip bias
textureSampleLevel(tex, samp, coords, level)        // specific mip level
textureSampleGrad(tex, samp, coords, ddx, ddy)      // explicit gradients
textureSampleCompare(depth_tex, samp_cmp, coords, ref) // depth comparison

// Direct texel access (no sampler)
textureLoad(tex, coords, mip_level)                 // load exact texel
textureStore(storage_tex, coords, value)             // write texel (storage only)

// Texture info
textureDimensions(tex)                               // returns vec2<u32> or u32
textureDimensions(tex, mip_level)                    // at specific mip
textureNumLevels(tex)                                // number of mip levels
textureNumLayers(tex)                                // array texture layers
textureNumSamples(tex)                               // MSAA sample count
```

### Compute Synchronization
```wgsl
storageBarrier()      // memory barrier for storage variables
workgroupBarrier()    // synchronize workgroup threads
textureBarrier()      // memory barrier for texture operations
```

### Data Packing/Unpacking
```wgsl
pack4x8snorm(v)      // vec4<f32> → u32 (signed normalized)
pack4x8unorm(v)      // vec4<f32> → u32 (unsigned normalized)
pack2x16snorm(v)     // vec2<f32> → u32
pack2x16unorm(v)     // vec2<f32> → u32
pack2x16float(v)     // vec2<f32> → u32 (half floats)
unpack4x8snorm(u)    // u32 → vec4<f32>
unpack4x8unorm(u)    // u32 → vec4<f32>
unpack2x16snorm(u)   // u32 → vec2<f32>
unpack2x16unorm(u)   // u32 → vec2<f32>
unpack2x16float(u)   // u32 → vec2<f32>
```

### Type Conversion
```wgsl
f32(x)    // convert to f32
i32(x)    // convert to i32
u32(x)    // convert to u32
bool(x)   // convert to bool
vec3<f32>(vec3<i32>(1, 2, 3))  // vector type conversion
bitcast<u32>(float_val)        // reinterpret bits (no conversion)
```

### Logical on Vectors
```wgsl
all(bool_vec)   // true if all components true
any(bool_vec)   // true if any component true
select(f, t, cond)  // component-wise ternary: cond ? t : f
```

## Alignment and Size Rules

WGSL has strict alignment requirements for uniform and storage buffers:

| Type | Alignment | Size |
|------|-----------|------|
| `f32`, `i32`, `u32` | 4 | 4 |
| `vec2<f32>` | 8 | 8 |
| `vec3<f32>` | 16 | 12 |
| `vec4<f32>` | 16 | 16 |
| `mat4x4<f32>` | 16 | 64 |
| `array<T, N>` | align of T | N * roundUp(alignOf(T), sizeOf(T)) |

**Key gotcha:** `vec3<f32>` has alignment 16 but size 12. In arrays and structs, each element is padded to 16 bytes. Prefer `vec4<f32>` with an unused `.w` if you need predictable layout.
