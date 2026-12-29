#pragma once
#include <array>
#include <cstdio>
#include <cstdlib>
#include <cstdint>
#include <cstring>
#include <memory>
#include <string_view>
namespace stock89 {
inline bool one(const char* key) { const auto v=std::getenv(key);return v && v[0]=='1' && !v[1]; }
struct Settings {
 bool audit=one("BAR_LOCAL_CPU_STOCK89");
 bool record=one("BAR_LOCAL_CPU_SAMPLE89");
 bool overlay=one("BAR_LOCAL_CPU_PIP_EDGE89");
 bool flash=one("BAR_LOCAL_CPU_PIP_ACCENT89");
 bool anyPip=overlay||flash;
};
inline const Settings& cfg(){static const Settings s;return s;}
inline bool on(){return cfg().audit;}
inline bool go(unsigned n){
 const auto& s=cfg();
 return n==11375?s.flash:n==11682?s.overlay:false;
}
// Metadata on the owner only. No padding, UV, width, alpha or other payload is repurposed.
struct Origin {
 unsigned kind;
 template<class T>void operator()(T* p)const{delete p;}
};
template<class T> inline unsigned tag(const std::shared_ptr<T>& p){
 auto* d=std::get_deleter<Origin>(p);return d?d->kind:0;
}
inline thread_local unsigned caller=0;
struct Scoped {
 unsigned prior;
 explicit Scoped(unsigned value) : prior(caller){caller=value;}
 ~Scoped(){caller=prior;}
};
inline void hit(const char* name,uint64_t frame,unsigned root,unsigned n,unsigned instances,float width=0,unsigned flags=0){
 if(!on())return;
 static auto* fp=std::fopen("stock89.csv","w");
 if(fp)std::fprintf(fp,"%s,%llu,%u,%u,%u,%g,%u\n",name,(unsigned long long)frame,root,n,instances,double(width),flags);
}
inline void facts(const char* who,unsigned tag,unsigned n,float w,float a,unsigned flags,unsigned tx,unsigned ty,unsigned tw,unsigned th,unsigned samples,const char* at=""){
 if(!on())return;
 static auto* fp=std::fopen("stock-facts.csv","w");
 if(fp)std::fprintf(fp,"%s,%u,%u,%g,%g,%u,%u,%u,%u,%u,%u,%s\n",who,tag,n,double(w),double(a),flags,tx,ty,tw,th,samples,at);
}
inline void issued(unsigned route,bool actual,unsigned n,float w,unsigned tw,unsigned th){
 if(!on())return;
 static auto* fp=std::fopen("line-issued.csv","w");
 if(fp)std::fprintf(fp,"%u,%u,%u,%g,%u,%u\n",route,unsigned(actual),n,double(w),tw,th);
}
}
#include <mutex>
namespace stock89 {
inline void packet(unsigned route,unsigned w,unsigned h,unsigned format,unsigned n,
 const std::array<unsigned,7>& blend,const std::array<unsigned,5>& sizes,
 const std::array<const void*,5>& data){
 if(!cfg().record)return;
 static std::mutex mutex;
 std::lock_guard<std::mutex> l(mutex);
 static auto* fp=std::fopen("line-visual.bin","wb");
 if(!fp)return;
 static_assert(sizeof(unsigned)==4);
 unsigned header[]{0xba890001,route,w,h,format,n};
 std::fwrite(header,4,6,fp);std::fwrite(blend.data(),4,7,fp);std::fwrite(sizes.data(),4,5,fp);
 for(unsigned i=0;i<5;++i)if(sizes[i])std::fwrite(data[i],1,sizes[i],fp);
}
}
