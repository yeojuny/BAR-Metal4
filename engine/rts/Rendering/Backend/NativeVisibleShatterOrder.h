/* This file is part of the Spring engine (GPL v2 or later, see LICENSE.html) */
#pragma once
#include <array>
#include <cstdint>
#include <cstddef>
#include <limits>
#include <optional>
#include <span>
#include <utility>
#include <vector>

namespace rendering {
// Pure primitive/ordering contract. Ordinary-model positions are indices in
// the actual per-view opaque projectile roster, not game/simulation IDs.
struct NativeVisibleShatterSlot {
 size_t ordinaryBefore=0;
 int modelType=-1;
 size_t pieceOrdinal=0, splitOrdinal=0;
 bool operator==(const NativeVisibleShatterSlot&) const = default;
};
enum class NativeVisibleProjectileEventKind { TypeBegin,TypeEnd,BinBegin,BinEnd,OrdinaryTeam,FlyingBegin,FlyingEnd,Piece };
struct NativeVisibleProjectileEvent {
 NativeVisibleProjectileEventKind kind;
 int type=-1,value=-1;
 size_t piece=0;
};
// Exact source state writers. Type order, even nonempty bins with zero
// selected ordinary projectiles, and empty-visible flying scopes all matter.
inline bool ValidateNativeVisibleProjectileEvents(std::span<const NativeVisibleProjectileEvent> events,
 int firstType,int endType,size_t pieces,size_t ordinary){
 using K=NativeVisibleProjectileEventKind;
 int type=-1,nextType=firstType;bool bin=false,flying=false,finishedFlying=false;
 size_t selected=0,shards=0;
 for(const auto& e:events)switch(e.kind){
  case K::TypeBegin:
   if(type!=-1||bin||flying||e.type!=nextType||nextType>=endType)return false;
   type=nextType++;finishedFlying=false;break;
  case K::TypeEnd:
   if(type<0||e.type!=type||bin||flying)return false;
   type=-1;break;
  case K::BinBegin:
   if(type<0||e.type!=type||bin||flying||finishedFlying)return false;
   bin=true;break;
  case K::BinEnd:
   if(!bin||flying)return false;
   bin=false;break;
  case K::OrdinaryTeam:
   if(!bin||flying||e.type!=type)return false;
   ++selected;break;
  case K::FlyingBegin:
   if(type<0||e.type!=type||bin||flying||finishedFlying)return false;
   flying=true;break;
  case K::FlyingEnd:
   if(!flying||bin||e.type!=type)return false;
   flying=false;finishedFlying=true;break;
  case K::Piece:
   if(!flying||bin||e.type!=type||e.piece!=shards)return false;
   ++shards;break;
 }
 return type==-1&&!bin&&!flying&&nextType==endType&&shards==pieces&&selected==ordinary;
}
struct NativeVisibleShatterTransition {
 bool teamChanged=false,textureChanged=false;
};
inline NativeVisibleShatterTransition NativeVisibleShatterChanges(int team,int type,int texture,bool previous,
 int previousTeam,int previousType,int previousTexture){
 return {!previous||team!=previousTeam,texture!=-1&&(!previous||type!=previousType||texture!=previousTexture)};
}
struct NativeVisibleShatterIndexBytes {
 size_t offset=0,length=0;
 uint32_t count=0;
};
inline std::optional<NativeVisibleShatterIndexBytes> NativeVisibleShatterByteRange(
 uint32_t first,uint32_t count,size_t totalIndices,size_t actualBufferLength) {
 if(!count||count%3||first>totalIndices||count>totalIndices-first
    || totalIndices>std::numeric_limits<size_t>::max()/sizeof(uint32_t))
  return {};
 const auto bytes=totalIndices*sizeof(uint32_t);
 const auto offset=size_t(first)*sizeof(uint32_t);
 const auto length=size_t(count)*sizeof(uint32_t);
 if(bytes>actualBufferLength||offset>actualBufferLength||length>actualBufferLength-offset)
  return {};
 return NativeVisibleShatterIndexBytes{offset,length,count};
}
// Verify each range belongs to its original piece identity and publication.
template<class DrawRange,class PieceIdentity>
inline bool NativeVisibleShatterOwnsRange(const DrawRange& draw,const PieceIdentity& identity,size_t ordinal){
 const auto& pub=draw.publication;
 if(!pub||!pub->source||!pub->generation||identity.ordinal!=ordinal)return false;
 const auto found=pub->pieces.find(identity.piece);
 if(found==pub->pieces.end()||found->second.identity!=identity)return false;
 const auto& r=found->second;
 return draw.first>=r.first&&draw.first-r.first<=r.count&&draw.count<=r.count-(draw.first-r.first)&&
  draw.count&&draw.count%3==0&&(draw.first-r.first)%3==0;
}
// Shards are attached at the end of the original type's ordinary bins. No
// sorting/rebatching is permissible; multiple shards at a slot remain ordered.
inline bool ValidateNativeVisibleShatterOrder(
 std::span<const int32_t> actualOrdinary,std::span<const int32_t> capturedOrdinary,
 std::span<const NativeVisibleShatterSlot> shards) {
 if(actualOrdinary.size()!=capturedOrdinary.size())return false;
 for(size_t i=0;i<actualOrdinary.size();++i)if(actualOrdinary[i]!=capturedOrdinary[i])return false;
 for(size_t i=0;i<shards.size();++i) {
  const auto& s=shards[i];
  if(s.ordinaryBefore>actualOrdinary.size()||s.modelType<0)return false;
  if(i==0) {if(s.splitOrdinal!=0)return false;continue;}
  const auto& p=shards[i-1];
  if(s.ordinaryBefore<p.ordinaryBefore||s.modelType<p.modelType)return false;
  if(s.modelType==p.modelType&&s.ordinaryBefore!=p.ordinaryBefore)return false;
  if(s.modelType==p.modelType&&s.pieceOrdinal==p.pieceOrdinal) {
   if(s.splitOrdinal!=p.splitOrdinal+1)return false;
  }else if(s.pieceOrdinal<=p.pieceOrdinal||s.splitOrdinal!=0)return false;
 }
 return true;
}
// Advance only at an actually selected ordinary projectile's ordinal or at
// the end of that view. Multiple visible pieces of one ordinary model do not
// advance or repeat a shatter draw. Skipped zero-geometry ones are accounted
// for by the caller's verified whole roster.
inline std::optional<std::pair<size_t,size_t>> NativeVisibleShatterEmitThrough(
 std::span<const NativeVisibleShatterSlot> slots,size_t& cursor,size_t& lastOrdinal,size_t ordinaryOrdinal,size_t ordinaryCount){
 if(cursor>slots.size()||ordinaryOrdinal>ordinaryCount||ordinaryOrdinal<lastOrdinal)return {};
 lastOrdinal=ordinaryOrdinal;
 const size_t begin=cursor;
 while(cursor<slots.size()&&slots[cursor].ordinaryBefore<=ordinaryOrdinal)++cursor;
 return std::pair{begin,cursor};
}
}
