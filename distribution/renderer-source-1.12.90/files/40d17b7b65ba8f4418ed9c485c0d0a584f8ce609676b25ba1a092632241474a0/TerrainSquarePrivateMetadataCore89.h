/* Private immutable Metal terrain array metadata certificate. No policy or owner retention. */
#pragma once
#include <cstdint>
#include <memory>
namespace rendering::metal4::squaremeta89 {
struct Identity {
 uintptr_t owner=0,array=0,device=0,context=0,cache=0;
 uint64_t first=0;
 bool operator==(const Identity&) const noexcept=default;
};
inline bool Valid(const Identity& x) noexcept {
 return x.owner&&x.array&&x.device&&x.context&&x.cache&&x.first%2048==0;
}
struct Certificate {
 Identity key{};
 std::weak_ptr<const void> owner;
 template<class T> bool Matches(const Identity& x,const std::shared_ptr<const T>& live)const noexcept{
  return Valid(x)&&x==key&&live&&reinterpret_cast<uintptr_t>(live.get())==x.owner&&!owner.expired()&&
   !owner.owner_before(live)&&!live.owner_before(owner);
 }
 void Clear() noexcept {key={};owner.reset();}
 template<class T> bool Publish(const Identity& x,const std::shared_ptr<const T>& live,bool emptyBefore,bool fullyValidated) noexcept {
  if(!emptyBefore||!fullyValidated||!Valid(x)||!live||reinterpret_cast<uintptr_t>(live.get())!=x.owner)return false;
  key=x;owner=live;return true;
 }
};
inline bool UseArray(bool product,bool match)noexcept{return product&&match;}
inline bool UseView(bool product,bool match,bool hit)noexcept{return product&&match&&hit;}
} // namespace rendering::metal4::squaremeta89
