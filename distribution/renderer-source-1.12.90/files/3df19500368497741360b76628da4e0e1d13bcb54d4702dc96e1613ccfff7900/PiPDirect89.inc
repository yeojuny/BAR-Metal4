R"MSL(
vertex PipLineStage PlainPip89(uint tip [[vertex_id]],uint seg [[instance_id]],device const float* v [[buffer(1)]],
 constant PipUniformBlock& u [[buffer(3)]],constant PiPSourceRaster130& r [[buffer(4)]]){
 return PipOriginalLineVertex130(r.options.y+seg*2u+tip,v,u);
}
fragment float4 PlainPipColor89(PipLineStage v [[stage_in]]) {return v.f_color;}
)MSL"
