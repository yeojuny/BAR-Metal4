#pragma once
#include "DecalDriver89.h"
#include "DriverTypeCore89.h"
#include <cstddef>
#include <cstdlib>
#include <cstring>
namespace rendering::driverexacttype89 {
using namespace drivertypecore89;
using Row=decaldriver89::Row;
static_assert(sizeof(Row)==192&&offsetof(Row,createParams5)==144);
using Core=Census<sizeof(Row),offsetof(Row,createParams5)>;
inline bool Enabled()noexcept{static const bool x=[](){const char* v=std::getenv("BAR_NATIVE_GROUND_DECAL_EXACT_TYPE89");return v&&std::strcmp(v,"1")==0;}();return x;}
inline bool QA()noexcept{static const bool x=[](){const char* v=std::getenv("BAR_QA_DECAL_DRIVER_TYPE89");return v&&std::strcmp(v,"1")==0;}();return x;}
struct Tag {
 const NativeGroundDecalInstances* owner=nullptr;
 uint64_t revision=0;size_t rows=0;
 Evidence evidence{};
};
// This PRIVATE derived interface leaves the existing BufferBlock/Published/
// Holder definitions and every previously linked consumer TU ABI untouched.
// One actual DriverBlock per generation even when a physical slot is reused.
struct TypeBlock:decaldriver89::BufferBlock {
 explicit TypeBlock(void* p,size_t n):BufferBlock(p,n){}
 mutable Tag tag;
};
inline const TypeBlock* Meta(const decaldriver89::Snapshot&s)noexcept{
 if(!s)return nullptr;
 const auto* p=decaldriver89::Owner(s);if(!p||!p->raw||!p->rows||!p->block)return nullptr;
 const auto* b=dynamic_cast<const TypeBlock*>(p->block.get());
 if(!b||b->contents!=p->raw||p->rows>SIZE_MAX/sizeof(Row)||b->logical!=p->rows*sizeof(Row))return nullptr;
 return b;
}
inline Evidence Get(const decaldriver89::Snapshot&s)noexcept{
 if(!Enabled())return {};
 const auto* b=Meta(s);if(!b)return {};
 const auto& t=b->tag;
 if(t.owner!=s.get()||!t.revision||t.revision!=s->revision||
    t.rows!=decaldriver89::Rows(s).size()||!t.evidence.known||
    (t.evidence.row!=All&&t.evidence.row>=t.rows))return {};
 return t.evidence;
}
// Capture-only, after actual copied bytes and resource revision are complete,
// before publication. No metadata is ever written after the owner's publication.
inline bool Seal(const decaldriver89::Snapshot&s,const TypeBlock* b,Evidence e)noexcept{
 if(!b||Meta(s)!=b||b->tag.owner||!s->revision||!e.known)return false;
 const auto n=decaldriver89::Rows(s).size();
 if(e.row!=All&&(e.row>=n||Core::Track(b->contents,e.row)))return false;
 b->tag={s.get(),s->revision,n,e};return true;
}
}
