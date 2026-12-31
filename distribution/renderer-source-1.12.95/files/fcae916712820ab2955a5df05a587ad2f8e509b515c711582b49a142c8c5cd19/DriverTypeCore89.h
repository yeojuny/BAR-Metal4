#pragma once
// Exact source type predicate over already copied 192-byte original game rows.
// This does not change geometry, upload size, ownership or visibility.
#include <algorithm>
#include <cstddef>
#include <cstdint>
#include <cstring>
#include <limits>
namespace rendering::drivertypecore89 {
inline constexpr size_t All=std::numeric_limits<size_t>::max();
struct Evidence{size_t row=All;bool known=false;};
struct Result{Evidence ev{};size_t scanned=0;unsigned route=0;};
template<size_t Stride,size_t Offset>
struct Census {
 static_assert(Offset+sizeof(uint32_t)<=Stride);
 static bool Track(const void* data,size_t i)noexcept{
  uint32_t word;auto* p=static_cast<const unsigned char*>(data);
  std::memcpy(&word,p+i*Stride+Offset,sizeof(word));return (word&15u)==3u;
 }
 static Evidence Scan(const void* data,size_t lo,size_t hi,size_t& scanned)noexcept{
  for(size_t i=lo;i<hi;++i){++scanned;if(!Track(data,i))return {i,true};}return {All,true};
 }
 // Growth/initial/reorder: stock copies every raw live byte. No dirty-prefix
 // completeness assumption. If the old mixed row remains mixed, it's enough;
 // otherwise examine each copied cache-sized chunk before copying the next.
 static Result CopyAll(void* dst,const void* src,size_t n,Evidence prior)noexcept{
  Result r;auto* d=static_cast<unsigned char*>(dst);auto* s=static_cast<const unsigned char*>(src);
  if(!n){r.ev={All,true};return r;}
  if(prior.known&&prior.row<n){
   ++r.scanned;if(!Track(s,prior.row)){std::memcpy(d,s,n*Stride);r.ev=prior;r.route=3;return r;}
  }
  constexpr size_t ChunkRows=128; // Cache tiling only; never a row-count eligibility gate.
  r.route=1;r.ev={All,true};
  for(size_t i=0;i<n;){
   const size_t k=std::min(ChunkRows,n-i);
   std::memcpy(d+i*Stride,s+i*Stride,k*Stride);
   r.ev=Scan(d,i,i+k,r.scanned);i+=k;
   if(r.ev.row!=All){if(i<n)std::memcpy(d+i*Stride,s+i*Stride,(n-i)*Stride);break;}
  }
  return r;
 }
 // Same-size stock output = previous immutable rows plus exact latest writes.
 // Only the producer calls this after each actual copy (no skipped writes).
 static void Dirty(Result& r,const void* dst,size_t off,size_t count)noexcept{
  if(r.route==2&&r.ev.row==All&&count)r.ev=Scan(dst,off,off+count,r.scanned);
 }
 static Result SameBegin(Evidence prior)noexcept{
  Result r;if(prior.known&&prior.row==All){r.ev=prior;r.route=2;}return r;
 }
 static void SameEnd(Result& r,const void* dst,size_t n,Evidence prior)noexcept{
  if(r.route==2)return;
  if(prior.known&&prior.row<n){++r.scanned;if(!Track(dst,prior.row)){r.ev=prior;r.route=3;return;}}
  r.ev=Scan(dst,0,n,r.scanned);r.route=4;
 }
};
}
