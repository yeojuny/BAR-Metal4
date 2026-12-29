/* Private exact pristine ordinary screen root ownership-transfer contract. */
#pragma once
#include <array>
#include <cstdint>
#include <cstddef>
#include <limits>
#include <span>
#include <type_traits>
#include <utility>
#include <vector>
namespace rendering::iconowned89 {
using Four=std::array<size_t,4>;
struct Shape{Four size{},capacity{};};
inline bool Pristine(const Shape&s)noexcept{return s.size==Four{}&&s.capacity==Four{};}
struct Range{uintptr_t first=0,last=0;};
template<class T>inline Range ByteRange(std::span<const T> x)noexcept{
 const uintptr_t p=reinterpret_cast<uintptr_t>(x.data());
 if(!p||!x.size()||x.size()>std::numeric_limits<uintptr_t>::max()/sizeof(T))return {};
 const auto n=uintptr_t(x.size())*sizeof(T);if(n>std::numeric_limits<uintptr_t>::max()-p)return {};
 return {p,p+n};
}
inline bool Disjoint(Range a,Range b)noexcept{return a.first&&b.first&&a.last>a.first&&b.last>b.first&&(a.last<=b.first||b.last<=a.first);}
template<class V,class U,class I>inline bool ExactInputs(size_t icons,const std::vector<V>&v,const std::vector<U>&uv,const std::vector<I>&i,
 std::span<const V> sv,std::span<const U> su,std::span<const I> si)noexcept{
 if(!icons||icons>4096||v.size()!=4*icons||uv.size()!=4*icons||i.size()!=6*icons||
    v.capacity()!=v.size()||uv.capacity()!=uv.size()||i.capacity()!=i.size()||
    sv.data()!=v.data()||su.data()!=uv.data()||si.data()!=i.data()||sv.size()!=v.size()||su.size()!=uv.size()||si.size()!=i.size())return false;
 const auto a=ByteRange(sv),b=ByteRange(su),c=ByteRange(si);return Disjoint(a,b)&&Disjoint(a,c)&&Disjoint(b,c);
}
template<class V,class U,class I>inline bool Admit(bool ordinary,const void*expectedRoot,const void*actualRoot,const Shape&root,size_t icons,
 const std::vector<V>&v,const std::vector<U>&uv,const std::vector<I>&i,std::span<const V> sv,std::span<const U> su,std::span<const I> si)noexcept{
 return ordinary&&expectedRoot&&expectedRoot==actualRoot&&Pristine(root)&&ExactInputs(icons,v,uv,i,sv,su,si);
}
// Caller has performed every original validation, constructed the exact
// command, and reserved its single destination slot before transfer. Default
// allocator vectors are uniquely owned; no allocation or element copy here.
template<class V,class U,class I,class C>inline void Commit(std::vector<V>&v,std::vector<U>&uv,std::vector<I>&i,
 std::vector<V>&sv,std::vector<U>&su,std::vector<I>&si,std::vector<C>&commands,C&&command)noexcept{
 static_assert(noexcept(v.swap(sv))&&noexcept(uv.swap(su))&&noexcept(i.swap(si))&&std::is_nothrow_move_constructible_v<C>);
 // Preconditions are private and checked before the original reserve.
 // With capacity already reserved, emplacement of the nothrow-movable
 // command performs no allocation and cannot fail after the swaps.
 v.swap(sv);uv.swap(su);i.swap(si);commands.emplace_back(std::move(command));
}
} // namespace rendering::iconowned89
