/* Exact private R8 visual type-only certificate; no payload ownership. */
#pragma once
#include "DecalDriver89.h"
#include <cstddef>
#include <cstdint>
namespace rendering::metal4::typecert89 {
using View=decaldriver89::View;
inline constexpr size_t RowBytes=sizeof(decaldriver89::Row);
static_assert(RowBytes==192);
struct Certificate {
 uint64_t source=0,revision=0,buffer=0,address=0,length=0,bytes=0,device=0,context=0;
 bool positive=false;
};
inline bool Admissible(const Certificate& c,uint64_t buffer,uint64_t address,uint64_t length,uint64_t bytes,uint64_t device,uint64_t context) noexcept {
 return c.positive&&c.source&&c.revision&&buffer&&address&&length&&bytes&&device&&context&&bytes<=length&&bytes%RowBytes==0&&
  c.buffer==buffer&&c.address==address&&c.length==length&&c.bytes==bytes&&c.device==device&&c.context==context;
}
struct Scan {bool all=true;uint64_t requestedRows=0,provenRows=0,rangeCount=0;bool unknownFalse=false;};
inline bool Check(Scan& s,View rows,size_t offset,size_t length) noexcept {
 if(!s.all)return false;
 if(offset%RowBytes||length%RowBytes||offset>rows.size_bytes()||length>rows.size_bytes()-offset){s.all=false;s.unknownFalse=true;return false;}
 if(!length)return true;
 const auto n=length/RowBytes;s.requestedRows+=n;++s.rangeCount;
 const bool all=View{rows.wire.subspan(offset,length)}.allTracks();
 if(all)s.provenRows+=n;else{s.all=false;s.unknownFalse=true;}
 return s.all;
}
} // namespace rendering::metal4::typecert89
