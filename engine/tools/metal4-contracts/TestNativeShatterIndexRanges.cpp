// Offline proof against the actual shipped S3O members, using the engine's
// pinned S3O decoder. Split groups are deterministic fixture groups, NOT a
// claim to reproduce the global RNG directions of a historical battle.
#include "Rendering/Backend/NativeShatterIndexRanges.h"
#include "Rendering/Models/S3OData.h"
#include <algorithm>
#include <cassert>
#include <fstream>
#include <iostream>
#include <iterator>
#include <vector>

struct Geometry {
 std::vector<s3o::DecodedVertex> vertices;
 std::vector<uint32_t> indices;
};
using Book = rendering::NativeShatterIndexBook<Geometry>;
using Identity = rendering::NativeShatterPieceIdentity;
struct Piece {
 Identity key;
 uint32_t ordinaryStart, ordinaryCount, vertexStart, vertexCount, shatterStart;
 std::vector<uint32_t> local;
 std::vector<std::pair<uint32_t,uint32_t>> splits;
};
static s3o::DecodedModel Read(const char* name) {
 std::ifstream f(name, std::ios::binary);
 assert(f.good());
 std::vector<uint8_t> bytes{std::istreambuf_iterator<char>(f), {}};
 return s3o::Decode(bytes);
}
static std::vector<Piece> AppendModel(Book& book, Geometry& geometry,
      s3o::DecodedModel& model, int id) {
 std::vector<Piece> pieces;
 std::vector<uint32_t> starts(model.pieces.size());
 for (size_t ordinal=0;ordinal<model.pieces.size();++ordinal) {
  auto& p=model.pieces[ordinal];
  s3o::Triangulate(p.primitiveType,p.indices);
  starts[ordinal]=static_cast<uint32_t>(geometry.vertices.size());
  geometry.vertices.insert(geometry.vertices.end(),p.vertices.begin(),p.vertices.end());
 }
 for (size_t ordinal=0;ordinal<model.pieces.size();++ordinal) {
  auto& p=model.pieces[ordinal];
  if (p.indices.size()<3) continue;
  assert(p.indices.size()%3==0);
  Piece result{{&model,&p,id,ordinal},static_cast<uint32_t>(geometry.indices.size()),
    static_cast<uint32_t>(p.indices.size()),starts[ordinal],static_cast<uint32_t>(p.vertices.size()),0,{},{}};
  for (auto index:p.indices) geometry.indices.push_back(result.vertexStart+index);
  // Two variations with deterministic, nontrivial groups. Each group retains
  // the triangle order of the authoritative normal piece list.
  for (unsigned v=0;v<2;++v) for (unsigned bucket=0;bucket<3;++bucket) {
   uint32_t first=static_cast<uint32_t>(result.local.size());
   for (size_t i=0;i<p.indices.size();i+=3) if ((i/3+v)%3==bucket)
    result.local.insert(result.local.end(),p.indices.begin()+i,p.indices.begin()+i+3);
   uint32_t count=static_cast<uint32_t>(result.local.size())-first;
   if(count) result.splits.emplace_back(first,count);
  }
  assert(result.local.size()==p.indices.size()*2);
  pieces.push_back(std::move(result));
 }
 for (auto& p:pieces) {
  p.shatterStart=static_cast<uint32_t>(geometry.indices.size());
  for (uint32_t i:p.local) geometry.indices.push_back(p.vertexStart+i);
  assert(book.Stage(p.key,p.shatterStart,p.vertexStart,p.vertexCount,p.local,
     std::span<const uint32_t>(geometry.indices).subspan(p.shatterStart,p.local.size())));
 }
 return pieces;
}
static void Check(Book& book,const Book::Snapshot& snapshot,const std::vector<Piece>& pieces) {
 assert(snapshot);
 size_t tested=0, oldWrong=0, oldOutsidePiece=0;
 for(const auto& p:pieces) {
  for(auto [start,count]:p.splits) {
   auto draw=book.Resolve(snapshot,p.key,start,count);
   assert(draw && draw->publication==snapshot && draw->first==p.shatterStart+start && draw->count==count);
   for(size_t n=0;n<count;++n) {
    const auto value=snapshot->source->indices[draw->first+n];
    assert(value==p.vertexStart+p.local[start+n]);
    assert(value>=p.vertexStart && value-p.vertexStart<p.vertexCount);
   }
   uint32_t wrong=p.ordinaryStart+p.ordinaryCount+start;
   if(wrong!=draw->first) ++oldWrong;
   bool outside=false;
   for(size_t n=0;n<count && wrong+n<snapshot->source->indices.size();++n) {
    auto index=snapshot->source->indices[wrong+n];
    outside |= index<p.vertexStart || index-p.vertexStart>=p.vertexCount;
   }
   oldOutsidePiece+=outside;
   ++tested;
  }
  assert(!book.Resolve(snapshot,p.key,static_cast<uint32_t>(p.local.size()-3),6));
  assert(!book.Resolve(snapshot,p.key,1,3));
  assert(!book.Resolve(snapshot,p.key,0,2));
  auto wrong=p.key; ++wrong.ordinal;
  assert(!book.Resolve(snapshot,wrong,0,3));
  wrong=p.key; ++wrong.modelId;
  assert(!book.Resolve(snapshot,wrong,0,3));
  wrong=p.key; wrong.model=nullptr;
  assert(!book.Resolve(snapshot,wrong,0,3));
 }
 assert(oldWrong && oldOutsidePiece);
 std::cout<<"pieces="<<pieces.size()<<" split draws="<<tested<<" wrong old offsets="<<oldWrong
    <<" old cross-piece reads="<<oldOutsidePiece<<'\n';
}
int main(int argc,char** argv) {
 assert(argc==3);
 auto a=Read(argv[1]); auto b=Read(argv[2]);
 Book book;Geometry upload;
 auto first=AppendModel(book,upload,a,1);
 assert(first.size()>1);
 assert(!book.Current() && !book.Resolve({},first.front().key,0,3));
 auto src1=std::make_shared<const Geometry>(upload);
 auto gen1=book.Publish(src1,upload.indices,upload.vertices.size());
 assert(gen1 && gen1->generation==1 && gen1->source==src1);
 Check(book,gen1,first);
 auto pin=book.Resolve(gen1,first.front().key,0,3);assert(pin);
 auto second=AppendModel(book,upload,b,2);
 assert(second.size()>1);
 assert(!book.Resolve(gen1,second.front().key,0,3)); // staged but not published
 auto src2=std::make_shared<const Geometry>(upload);
 auto gen2=book.Publish(src2,upload.indices,upload.vertices.size());
 assert(gen2 && gen2->generation==2 && gen2->source==src2);
 assert(!book.Resolve(gen1,first.front().key,0,3)); // stale
 auto forged=std::make_shared<const Book::Publication>(*gen2);
 assert(!book.Resolve(forged,first.front().key,0,3)); // equal values, wrong owner
 Check(book,gen2,first); Check(book,gen2,second);
 // A source with reordered indices, even inside the same piece, must not publish.
 auto corrupt=std::make_shared<Geometry>(upload);
 auto& i=corrupt->indices;
 const auto offset=first.front().shatterStart;
 i[offset]=i[offset]+1; // differs from actual upload bytes
 assert(!book.Publish(corrupt,upload.indices,upload.vertices.size()));
 assert(!book.Current() && !book.Resolve(gen2,second.front().key,0,3));
 // Retired snapshots still own already captured geometry, but new resolves fail.
 assert(pin->publication->source==src1 && pin->publication->source->indices[pin->first]==first.front().vertexStart+first.front().local[0]);
 book.Reset();assert(!book.Current() && !book.Resolve(gen1,first.front().key,0,3));
 Geometry fresh;auto reuse=AppendModel(book,fresh,a,1);
 auto gen3=book.Publish(std::make_shared<const Geometry>(fresh),fresh.indices,fresh.vertices.size());
 assert(gen3 && gen3->generation==3 && !book.Resolve(gen2,first.front().key,0,3));
 Check(book,gen3,reuse);
 // A new stage for the same pointer cannot re-admit an ambiguous piece.
 const auto& p=reuse.front();
 assert(!book.Stage(p.key,p.shatterStart,p.vertexStart,p.vertexCount,p.local,
    std::span<const uint32_t>(fresh.indices).subspan(p.shatterStart,p.local.size())));
 assert(!book.Resolve(gen3,p.key,0,3));
 std::cout<<"PASS: exact append, owner, generation, stale, unpublished, overlap, corrupt upload and range bounds\n";
}
