/* BAR Metal4 isolated QA candidate. Shader and descriptors shared by the
 * live opt-in path and independent exhaustive raw R16F GPU probe. */
#pragma once
#import <Foundation/Foundation.h>
#import <Metal/Metal.h>

namespace rendering::metal4::jammerseed87 {
inline constexpr const char Source[] = R"MSL(
#include <metal_stdlib>
using namespace metal;
// The single oversized triangle covers every physical pixel center.
vertex float4 OriginalJammerSeed87Vertex(uint vid [[vertex_id]]) {
    const float2 position[3] = {float2(-1,-1), float2(3,-1), float2(-1,3)};
    return float4(position[vid],0,1);
}
fragment float4 OriginalJammerSeed87Fragment(float4 position [[position]],
    texture2d<float, access::read> prior [[texture(0)]]) {
    // Metal [[position]].xy is the physical attachment pixel center (origin
    // top left); integer conversion enumerates exactly its stored texel.
    // No normalized UV, interpolation, arithmetic on value, or filter.
    const float r = prior.read(uint2(position.xy)).r;
    return float4(r,0,0,1);
}
)MSL";

inline MTL4LibraryDescriptor* LibraryDescriptor() {
    auto descriptor=[MTL4LibraryDescriptor new];
    descriptor.name=@"QA original Jammer R16F prior seed87";
    descriptor.source=[NSString stringWithUTF8String:Source];
    auto options=[MTLCompileOptions new];
    options.mathMode=MTLMathModeSafe;
    options.mathFloatingPointFunctions=MTLMathFloatingPointFunctionsPrecise;
    descriptor.options=options;
    return descriptor;
}

inline MTL4RenderPipelineDescriptor* PipelineDescriptor(id<MTLLibrary> library,
    MTLShaderValidation shaderValidation) {
    auto descriptor=[MTL4RenderPipelineDescriptor new];
    auto vertex=[MTL4LibraryFunctionDescriptor new];
    auto fragment=[MTL4LibraryFunctionDescriptor new];
    vertex.library=fragment.library=library;
    vertex.name=@"OriginalJammerSeed87Vertex";
    fragment.name=@"OriginalJammerSeed87Fragment";
    descriptor.vertexFunctionDescriptor=vertex;
    descriptor.fragmentFunctionDescriptor=fragment;
    descriptor.inputPrimitiveTopology=MTLPrimitiveTopologyClassTriangle;
    descriptor.rasterSampleCount=1;
    descriptor.alphaToCoverageState=MTL4AlphaToCoverageStateDisabled;
    auto attachment=descriptor.colorAttachments[0];
    attachment.pixelFormat=MTLPixelFormatR16Float;
    attachment.blendingState=MTL4BlendStateDisabled;
    attachment.writeMask=MTLColorWriteMaskRed;
    auto options=[MTL4PipelineOptions new];
    options.shaderValidation=shaderValidation;
    descriptor.options=options;
    return descriptor;
}

inline id<MTL4ArgumentTable> Arguments(id<MTLDevice> device,id<MTLTexture> previous,NSError** error) {
    auto descriptor=[MTL4ArgumentTableDescriptor new];
    descriptor.maxTextureBindCount=1;
    descriptor.initializeBindings=YES;
    auto arguments=[device newArgumentTableWithDescriptor:descriptor error:error];
    if(arguments)[arguments setTexture:previous.gpuResourceID atIndex:0];
    return arguments;
}

inline void Encode(id<MTL4RenderCommandEncoder> encoder,id<MTLRenderPipelineState> pipeline,
    id<MTL4ArgumentTable> arguments,id<MTLDepthStencilState> noDepthStencil,
    uint32_t width,uint32_t height) {
    // The original scalar-only RT has no depth/stencil. Full physical
    // viewport/scissor and fixed no-cull fill are restored by original draw.
    [encoder setViewport:MTLViewport{0,0,double(width),double(height),0,1}];
    [encoder setScissorRect:MTLScissorRect{0,0,width,height}];
    [encoder setCullMode:MTLCullModeNone];
    [encoder setFrontFacingWinding:MTLWindingCounterClockwise];
    [encoder setTriangleFillMode:MTLTriangleFillModeFill];
    [encoder setDepthClipMode:MTLDepthClipModeClip];
    [encoder setDepthBias:0 slopeScale:0 clamp:0];
    [encoder setStencilFrontReferenceValue:0 backReferenceValue:0];
    [encoder setDepthStencilState:noDepthStencil];
    [encoder setRenderPipelineState:pipeline];
    [encoder setArgumentTable:arguments atStages:MTLRenderStageFragment];
    [encoder drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
}
} // namespace rendering::metal4::jammerseed87
