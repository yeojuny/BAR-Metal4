// Original shipped ARM/CORE S3O decoder fixtures. Visibility and time are
// deterministic fixture inputs; actual camera/LOS is the production
// DrawFlyingPieces visitor. No game or Metal device is started here.
#include "Rendering/Backend/NativeVisibleShatterOrder.h"
#include "Rendering/Backend/NativeShatterIndexRanges.h"
#include "Rendering/Models/S3OData.h"
#include <algorithm>
#include <array>
#include <cassert>
#include <cmath>
#include <fstream>
#include <iostream>
#include <iterator>
#include <memory>
#include <vector>
using namespace rendering;
struct Geometry {
 std::vector<s3o::DecodedVertex> vertices;
 std::vector<uint32_t> indices;
};
using Book=NativeShatterIndexBook<Geometry>;
struct Piece {
 NativeShatterPieceIdentity identity;
 uint32_t vertexFirst=0;
 std::vector<uint32_t> local;
 std::vector<std::pair<uint32_t,uint32_t>> splits;
 int team,bin;
};
static s3o::DecodedModel Read(const char* n){
 std::ifstream f(n,std::ios::binary);assert(f.good());return s3o::Decode(std::vector<uint8_t>{std::istreambuf_iterator<char>(f),{}});
}
static std::vector<Piece> Append(Book& book,Geometry& g,s3o::DecodedModel& model,int id,int team,int bin){
 std::vector<Piece> out;
 for(size_t i=0;i<model.pieces.size();++i){
  auto& p=model.pieces[i];s3o::Triangulate(p.primitiveType,p.indices);if(p.indices.size()<3)continue;assert(p.indices.size()%3==0);
  Piece x;x.identity={&model,&p,id,i};x.vertexFirst=g.vertices.size();x.team=team;x.bin=bin;
  g.vertices.insert(g.vertices.end(),p.vertices.begin(),p.vertices.end());
  // Preserve original rebasing and an ordinary range which is NOT the shatter range.
  for(auto index:p.indices)g.indices.push_back(x.vertexFirst+index);
  for(unsigned variation=0;variation<2;++variation)for(unsigned bucket=0;bucket<3;++bucket){
   const uint32_t start=x.local.size();
   for(size_t j=0;j<p.indices.size();j+=3)if((j/3+variation)%3==bucket)x.local.insert(x.local.end(),p.indices.begin()+j,p.indices.begin()+j+3);
   const uint32_t n=x.local.size()-start;if(n)x.splits.emplace_back(start,n);
  }
  out.push_back(std::move(x));
 }
 for(auto& x:out){
  const auto first=g.indices.size();for(auto index:x.local)g.indices.push_back(x.vertexFirst+index);
  const auto* p=static_cast<const s3o::DecodedPiece*>(x.identity.piece);
  assert(book.Stage(x.identity,first,x.vertexFirst,p->vertices.size(),x.local,std::span<const uint32_t>(g.indices).subspan(first,x.local.size())));
 }
 return out;
}
static void Transition(){
 using K=NativeVisibleProjectileEventKind;
 // Include zero-selected nonempty bin, two draws in a second ordinary bin,
 // an empty-visible flying scope, and a later type whose team writer must
 // still be observed after the S3O flying draws.
 const std::vector<NativeVisibleProjectileEvent> events{
  {K::TypeBegin,0},{K::BinBegin,0,11},{K::BinEnd},{K::FlyingBegin,0},{K::FlyingEnd,0},{K::TypeEnd,0},
  {K::TypeBegin,1},{K::BinBegin,1,55},{K::OrdinaryTeam,1,2},{K::OrdinaryTeam,1,-1},{K::BinEnd},
  {K::BinBegin,1,77},{K::BinEnd},{K::FlyingBegin,1},{K::Piece,1,-1,0},{K::Piece,1,-1,1},{K::FlyingEnd,1},{K::TypeEnd,1},
  {K::TypeBegin,2},{K::BinBegin,2,99},{K::OrdinaryTeam,2,4},{K::BinEnd},{K::TypeEnd,2}};
 assert(ValidateNativeVisibleProjectileEvents(events,0,3,2,3));
 auto bad=events;bad[2].kind=K::FlyingBegin;assert(!ValidateNativeVisibleProjectileEvents(bad,0,3,2,3));
 bad=events;bad[15].piece=0;assert(!ValidateNativeVisibleProjectileEvents(bad,0,3,2,3));
 bad=events;bad.erase(bad.begin()+2);assert(!ValidateNativeVisibleProjectileEvents(bad,0,3,2,3));
 assert(!ValidateNativeVisibleProjectileEvents(events,0,3,3,3));
 auto c=NativeVisibleShatterChanges(1,1,22,false,0,0,0);assert(c.teamChanged&&c.textureChanged);
 c=NativeVisibleShatterChanges(1,1,22,true,1,1,22);assert(!c.teamChanged&&!c.textureChanged);
 c=NativeVisibleShatterChanges(2,1,22,true,1,1,22);assert(c.teamChanged&&!c.textureChanged);
 c=NativeVisibleShatterChanges(2,1,33,true,2,1,22);assert(!c.teamChanged&&c.textureChanged);
 c=NativeVisibleShatterChanges(2,2,33,true,2,1,33);assert(!c.teamChanged&&c.textureChanged);
 c=NativeVisibleShatterChanges(2,2,-1,true,2,2,33);assert(!c.teamChanged&&!c.textureChanged);
}
struct Packet {NativeVisibleShatterSlot slot;Book::DrawRange draw;std::array<float,16> matrix;size_t piece;int team,bin;};
static size_t View(Book& book,const Book::Snapshot& pub,std::span<const Piece> x,unsigned view,unsigned time){
 // Three distinct views/time masks feed the SAME order/ownership validator.
 // The four IDs are the fixture's original per-type ordinary bins, with
 // zero-, one- and multi-piece ordinary models representing actual omissions.
 const std::vector<int32_t> ordinary{101,202,303,404};
 const std::array<unsigned,4> ordinaryDraws{2,0,1,2};
 const size_t insertionOrdinal=3; // S3O bin ends before next model type.
 std::vector<Packet> packets;std::vector<NativeVisibleShatterSlot> slots;
 size_t serial=0;int currentTeam=-1,currentBin=-1;bool prev=false;
 for(size_t n=0;n<x.size();++n){
  // Synthetic outcomes of the original observer's visibility tests (no approximation in production).
  const bool inLos=(n+time)%4!=0, inView=(n+view+time)%5!=0;if(!inLos||!inView)continue;
  const auto& p=x[n];auto transition=NativeVisibleShatterChanges(p.team,1,p.bin,prev,currentTeam,1,currentBin);
  if(transition.teamChanged)currentTeam=p.team;if(transition.textureChanged)currentBin=p.bin;
  assert(currentTeam==p.team&&currentBin==p.bin);prev=true;
  size_t splitOrdinal=0;
  for(const auto [first,count]:p.splits){
   const auto draw=book.Resolve(pub,p.identity,first,count);assert(draw&&NativeVisibleShatterOwnsRange(*draw,p.identity,p.identity.ordinal));
   const auto bytes=NativeVisibleShatterByteRange(draw->first,draw->count,pub->source->indices.size(),pub->source->indices.size()*sizeof(uint32_t));
   assert(bytes&&bytes->offset==static_cast<size_t>(draw->first)*4&&bytes->length==static_cast<size_t>(count)*4&&bytes->count==count);
   const uint32_t* raw=pub->source->indices.data()+bytes->offset/4;
   for(size_t j=0;j<count;++j)assert(raw[j]==p.vertexFirst+p.local[first+j]);
   auto badIdentity=p.identity;++badIdentity.ordinal;assert(!NativeVisibleShatterOwnsRange(*draw,badIdentity,p.identity.ordinal));
   auto bad=*draw;bad.count=2;assert(!NativeVisibleShatterOwnsRange(bad,p.identity,p.identity.ordinal));
   assert(!NativeVisibleShatterByteRange(draw->first,draw->count,pub->source->indices.size(),bytes->offset+bytes->length-1));
   // A per-split affine matrix is carried unchanged, never multiplied by an
   // original piece/bind pose again by the transport. Real GetMatrixOf is
   // called by production; the synthetic matrices deliberately differ by view/time/split.
   const float a=float(time+view+splitOrdinal)*.11f,c=std::cos(a),s=std::sin(a);
   const std::array<float,16> m{c,s,0,0,-s,c,0,0,0,0,1,0,float(n),float(time),float(view),1};
   NativeVisibleShatterSlot slot{insertionOrdinal,1,serial,splitOrdinal++};
   packets.push_back({slot,*draw,m,p.identity.ordinal,p.team,p.bin});slots.push_back(slot);
   assert(packets.back().matrix==m);
  }
  ++serial;
 }
 assert(!packets.empty()&&ValidateNativeVisibleShatterOrder(ordinary,ordinary,slots));
 auto changed=ordinary;std::swap(changed[1],changed[2]);assert(!ValidateNativeVisibleShatterOrder(changed,ordinary,slots));
 auto wrong=slots;wrong.front().splitOrdinal=1;assert(!ValidateNativeVisibleShatterOrder(ordinary,ordinary,wrong));
 wrong=slots;wrong.front().ordinaryBefore=ordinary.size()+1;assert(!ValidateNativeVisibleShatterOrder(ordinary,ordinary,wrong));
 size_t cursor=0,last=0;std::vector<int> actual,expected;
 const auto emit=[&](size_t next){auto r=NativeVisibleShatterEmitThrough(slots,cursor,last,next,ordinary.size());assert(r);for(size_t i=r->first;i<r->second;++i)actual.push_back(-int(i)-1);};
 for(size_t i=0;i<ordinary.size();++i){
  if(i==insertionOrdinal)for(size_t j=0;j<packets.size();++j)expected.push_back(-int(j)-1);
  for(unsigned p=0;p<ordinaryDraws[i];++p){emit(i); actual.push_back(ordinary[i]);expected.push_back(ordinary[i]);}
 }
 emit(ordinary.size());assert(cursor==slots.size()&&actual==expected);
 assert(!NativeVisibleShatterEmitThrough(slots,cursor,last,0,ordinary.size()));
 return packets.size();
}
int main(int argc,char**argv){
 assert(argc==3);Transition();
 auto arm=Read(argv[1]),core=Read(argv[2]);Book book;Geometry g;
 auto a=Append(book,g,arm,1,2,55);auto b=Append(book,g,core,2,4,77);
 std::vector<Piece> all=a;all.insert(all.end(),b.begin(),b.end());
 auto pub=book.Publish(std::make_shared<const Geometry>(g),g.indices,g.vertices.size());assert(pub);
 size_t splits=0;for(unsigned v=0;v<3;++v)for(unsigned t=0;t<3;++t)splits+=View(book,pub,all,v,t);
 std::weak_ptr<const Geometry> old=pub->source;
 auto pinned=book.Resolve(pub,all.front().identity,all.front().splits[0].first,all.front().splits[0].second);assert(pinned);
 const auto oldIndex=pinned->publication->source->indices[pinned->first];
 // Captured packet owns previous immutable upload until retired; new fetch of
 // a stale owner's range is forbidden. Reset + new publication never mutates it.
 book.Reset();assert(!book.Resolve(pub,all.front().identity,0,3));
 pub.reset();assert(!old.expired()&&pinned->publication->source->indices[pinned->first]==oldIndex);
 Geometry next;auto fresh=Append(book,next,arm,1,2,55);auto gen2=book.Publish(std::make_shared<const Geometry>(next),next.indices,next.vertices.size());assert(gen2&&gen2->generation==2);
 assert(!book.Resolve(pinned->publication,all.front().identity,0,3));assert(pinned->publication->source->indices[pinned->first]==oldIndex);
 pinned.reset();assert(old.expired());
 std::cout<<"PASS: ARM/CORE original decoded pieces="<<all.size()<<", 9 distinct view/time inputs, exact scheduled split draws="<<splits<<", transition/primitive/byte range/retired owner negatives passed\n";
}
