/* Private immutable tile storage admission. No graphics API or resource owner. */
#pragma once
#include <cstdint>
#include <cstddef>
#include <limits>
#include <memory>
namespace rendering::metal4::ssaotile89 {
inline constexpr size_t IndexBytes=6*sizeof(uint32_t),InstanceStride=2*sizeof(float);
static_assert(IndexBytes==24&&InstanceStride==8);
struct Key {
 uintptr_t owner=0,indexData=0,instanceData=0,device=0,context=0;
 size_t count=0,indexBytes=0,instanceBytes=0;
 uint64_t draw=0,submit=0;
};
enum class Decision:unsigned { Fresh=1,Hit=2,Invalid=3,ForeignLive=4,Rewind=5,Context=6,OwnerShape=7,Buffer=8,Allocation=9,NotIndexed=10 };
inline bool ValidShape(const Key& k,size_t maximum)noexcept{
 return k.owner&&k.indexData&&k.instanceData&&k.device&&k.context&&k.draw&&k.submit&&k.count&&
  k.count<=std::numeric_limits<size_t>::max()/InstanceStride&&k.indexBytes==IndexBytes&&
  k.instanceBytes==k.count*InstanceStride&&k.indexBytes<=maximum&&k.instanceBytes<=maximum&&
  k.indexData%alignof(uint32_t)==0&&k.instanceData%alignof(float)==0&&
  k.indexBytes<=std::numeric_limits<uintptr_t>::max()-k.indexData&&
  k.instanceBytes<=std::numeric_limits<uintptr_t>::max()-k.instanceData;
}
template<class T>inline bool SameLive(const std::weak_ptr<const void>& weak,const std::shared_ptr<const T>& current,uintptr_t raw)noexcept{
 return current&&reinterpret_cast<uintptr_t>(current.get())==raw&&!weak.expired()&&!weak.owner_before(current)&&!current.owner_before(weak);
}
struct Certificate {
 std::weak_ptr<const void> owner;Key key{};bool occupied=false;
 template<class T>Decision Inspect(const std::shared_ptr<const T>& current,const Key& requested,size_t maximum)const noexcept{
  if(!ValidShape(requested,maximum)||!current||reinterpret_cast<uintptr_t>(current.get())!=requested.owner)return Decision::Invalid;
  if(!occupied)return Decision::Fresh;
  if(key.device!=requested.device||key.context!=requested.context)return Decision::Context;
  if(requested.draw<key.draw||requested.submit<key.submit)return Decision::Rewind;
  if(owner.expired())return Decision::Fresh;
  if(!SameLive(owner,current,key.owner))return Decision::ForeignLive;
  if(key.indexData!=requested.indexData||key.instanceData!=requested.instanceData||key.count!=requested.count||
     key.indexBytes!=requested.indexBytes||key.instanceBytes!=requested.instanceBytes)return Decision::OwnerShape;
  return Decision::Hit;
 }
 template<class T>void Commit(const std::shared_ptr<const T>& current,const Key& requested)noexcept{
  owner=current;key=requested;occupied=true;
 }
 void Clear()noexcept{owner.reset();key={};occupied=false;}
};
}
