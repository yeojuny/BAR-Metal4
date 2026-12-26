// Local CPU-side original-library transformation, done only during optional initial library build.
static bool ApplyExactMajorSlab89(std::string& live) {
 constexpr std::string_view entry=R"MAJ(inline bool Sensor31657LineCoveredExactInterior()MAJ", next=R"MAJ(inline bool SensorAlpha()MAJ", key=R"MAJ( const long crossing=long(major)*256+128;
)MAJ", stockTail=R"MAJ( const long mb=ma+dm,first=dm>0?ma:mb,last=dm>0?mb:ma;
 // A nonintegral minor crossing at the major pixel center lies strictly
 // inside the diamond at floor(crossingMinor). Endpoints more than half a
 // pixel away on the major axis guarantee entry and exit before the end.
 // Keep the exact predicate for endpoints, tangencies and subpixel segments.
 bool covered=remainder!=0&&crossing>first+128&&crossing<last-128;
 if(!covered){
  for(int minor=center-1;minor<=center+1;++minor)
   if(SensorDiamond(a,b,xMajor?int2(major,minor):int2(minor,major))){covered=true;break;}
 }
 if(!covered)return false;
 const float2 d=originalB.xy-originalA.xy;
 const float t=xMajor?(fragmentPosition.x-originalA.x)/d.x:(fragmentPosition.y-originalA.y)/d.y;
 depth=originalA.z+(originalB.z-originalA.z)*t;return depth>=0.0f&&depth<=1.0f;)MAJ";
 constexpr std::string_view add=R"MAJ( // Strict major-axis separation after the existing finite and quantization guards. Touching slabs keep stock.
 const int loMajor89=major*256;
 const int maMajor89=xMajor?a.x:a.y,mbMajor89=xMajor?b.x:b.y;
 if(max(maMajor89,mbMajor89)<loMajor89||min(maMajor89,mbMajor89)>loMajor89+256)return false;
)MAJ";
 const std::string_view view(live);
 const auto a=view.find(entry),b=view.find(next);
 if(a==view.npos||b==view.npos||a>=b||view.find(entry,a+entry.size())!=view.npos||view.find(next,b+next.size())!=view.npos)return false;
 const auto f=view.substr(a,b-a);const auto p=f.find(key),t=f.find(stockTail);
 if(p==f.npos||t==f.npos||p+key.size()>t||f.find(key,p+key.size())!=f.npos||f.find(stockTail,t+stockTail.size())!=f.npos)return false;
 try{std::string out=live;out.insert(a+p+key.size(),add.data(),add.size());live.swap(out);}
 catch(const std::bad_alloc&){return false;}
 catch(const std::length_error&){return false;}
 return true;
}
