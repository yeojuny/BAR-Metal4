// Only the original AA0 HeightSkip entry. The other entry points and the untreated library are never rewritten.
static bool Sensor31657CoverageFirstBody89(std::string_view stock,std::string& result) {
 constexpr std::string_view entry="fragment Sensor31657Fragment OriginalSensor31657CircleFragment(";
 constexpr std::string_view msaa="fragment Sensor31657Fragment OriginalSensor31657CircleFragmentMSAA(";
 constexpr std::string_view marker="\tconst float phasePerPixel=length(float2(dfdx(phase),dfdy(phase)));\n\tconst bool heightMasked=";
 constexpr std::string_view line="\tif(!viewportCovered||!lineCovered){discard_fragment();return {float4(0.0f),0.0f};}\n";
 const size_t a=stock.find(entry),b=stock.find(msaa);
 if(a==std::string_view::npos||b==std::string_view::npos||a>=b||
    stock.find(entry,a+entry.size())!=std::string_view::npos||stock.find(msaa,b+msaa.size())!=std::string_view::npos)return false;
 auto original=stock.substr(a,b-a);const size_t i=original.find(marker);
 if(i==std::string_view::npos||original.find(marker,i+marker.size())!=std::string_view::npos)return false;
 result.assign(stock);result.insert(a+i+marker.find('\n')+1,line);return true;
}
