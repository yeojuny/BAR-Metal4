// GPL-2.0-or-later. Scratch-only ②; no changes to the engine's public types.
#pragma once
#include "Rendering/Backend/NativeGroundDecalData.h"
#include <atomic>
#include <cstddef>
#include <cstdlib>
#include <cstring>
#include <span>
namespace rendering::decaldriver89 {
using Row=NativeGroundDecalInstance;
using Snapshot=std::shared_ptr<const NativeGroundDecalInstances>;
inline bool Enabled() noexcept {static const bool b=[](){auto v=std::getenv("BAR_NATIVE_GROUND_DECAL_DRIVER_SNAPSHOT89");return v&&std::strcmp(v,"1")==0;}();return b;}
inline bool QA() noexcept {static const bool b=[](){auto v=std::getenv("BAR_QA_DECAL_DRIVER89_GPU");return v&&std::strcmp(v,"1")==0;}();return b;}
struct BufferBlock {void* const contents;const size_t logical;BufferBlock(void*p,size_t n):contents(p),logical(n){} virtual ~BufferBlock()=default;};
struct Broker {virtual ~Broker()=default;virtual std::shared_ptr<const BufferBlock> Allocate(size_t,uint32_t)const=0;};
using Epoch=std::shared_ptr<const Broker>;
struct Channel {
 Epoch current;
 Epoch Get()const{return std::atomic_load_explicit(&current,std::memory_order_acquire);}
 void Set(Epoch e){std::atomic_store_explicit(&current,std::move(e),std::memory_order_release);}
};
using Mailbox=std::shared_ptr<Channel>;
template<class T> struct Scoped {
 static thread_local T active;T prior;
 explicit Scoped(T next):prior(std::move(active)){active=std::move(next);}~Scoped(){active=std::move(prior);}
 Scoped(const Scoped&)=delete;Scoped&operator=(const Scoped&)=delete;
};
template<class T> inline thread_local T Scoped<T>::active{};
using Attach=Scoped<Mailbox>;using Scope=Scoped<Epoch>;
inline const Epoch& Current() noexcept {return Scope::active;}
// On a driver snapshot the only C++ objects inside the MTLBuffer are bytes.
// Typed CPU consumers get properly constructed values via memcpy, never alias raw storage.
struct View {
 std::span<const std::byte> wire;
 size_t size()const{return wire.size()/sizeof(Row);}size_t size_bytes()const{return wire.size();}
 bool empty()const{return wire.empty();}const void* data()const{return wire.data();}
 View subspan(size_t i)const{return {wire.subspan(i*sizeof(Row))};}
 Row row(size_t i)const{Row x;std::memcpy(&x,wire.data()+i*sizeof(Row),sizeof(Row));return x;}
 bool allTracks()const{for(size_t i=0;i<size();++i){uint32_t word;std::memcpy(&word,wire.data()+i*sizeof(Row)+offsetof(Row,createParams5),sizeof(word));if((word&15u)!=3u)return false;}return true;}
};
struct Published {Epoch epoch;std::shared_ptr<const BufferBlock> block;const std::byte* raw;size_t rows;};
struct Holder {std::shared_ptr<const Published> pin; void operator()(NativeGroundDecalInstances* obj)noexcept{delete obj;pin.reset();}};
inline const Published* Owner(const Snapshot&s){auto d=std::get_deleter<Holder>(s);return d?d->pin.get():nullptr;}
inline View Rows(const Snapshot&s){if(!s)return {};if(auto* p=Owner(s))return {std::span<const std::byte>(p->raw,p->rows*sizeof(Row))};return {std::as_bytes(std::span(s->values))};}
std::shared_ptr<NativeGroundDecalInstances> Make(size_t,uint32_t,std::byte*&);
}
namespace rendering::metal4 {class RuntimeLease;
decaldriver89::Epoch MakeDecalDriverBroker89(RuntimeLease&);
bool DecalMatchesLease89(const decaldriver89::Epoch&,RuntimeLease&) noexcept;
}
