/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */
#pragma once
#include <algorithm>
#include <cstddef>
#include <cstdint>
#include <cstring>
#include <optional>
#include <span>
#include <stdexcept>
#include <type_traits>
#include <unordered_map>
#include <vector>

namespace rendering::metal4 {

struct ProjectileShadowRange {
 std::size_t firstVertex=0, vertexCount=0;
 std::vector<std::uint32_t> indices;
 // Only dense plans own a gather list. Indices still have the original order,
 // including repeated or degenerate triangles; their numbers select this list.
 std::vector<std::uint32_t> sourceVertices;
};

enum class ProjectileShadowRangePath : std::uint8_t {
 Contiguous, Dense, IndexBudget, VertexBudget, WholeSource, InvalidStride, WindowBudget, WindowSparse, Count
};

struct ProjectileShadowRangeProbe {
 ProjectileShadowRangePath path=ProjectileShadowRangePath::Contiguous;
 std::size_t vertexWindow=0, byteLimit=0;
 bool windowTooLarge=false, windowTooSparse=false;
};

inline std::optional<ProjectileShadowRange> RebaseProjectileShadowRange(
 std::span<const std::uint32_t> source, std::size_t firstIndex, std::size_t indexCount,
 std::size_t sourceVertexCount, std::size_t vertexStride, std::size_t maxBufferLength,
 ProjectileShadowRangeProbe* probe=nullptr, bool allowDense=false)
{
 if(firstIndex>source.size()||indexCount>source.size()-firstIndex||!indexCount||indexCount%3)
  throw std::runtime_error("Original projectile shadow index range differs from its immutable geometry");
 const auto indices=source.subspan(firstIndex,indexCount);
 const auto [first,last]=std::minmax_element(indices.begin(),indices.end());
 if(*last>=sourceVertexCount)
  throw std::runtime_error("Original projectile shadow index exceeds actual vertices");

 constexpr std::size_t maxRangeBytes=4*1024*1024;
 const auto byteLimit=std::min(maxRangeBytes,maxBufferLength);
 const std::size_t vertexCount=std::size_t(*last)-*first+1;
 if(probe)*probe={ProjectileShadowRangePath::Contiguous,vertexCount,byteLimit};
 const auto reject=[probe](ProjectileShadowRangePath path)->std::optional<ProjectileShadowRange>{
  if(probe)probe->path=path;
  return std::nullopt;
 };
 if(indexCount>byteLimit/sizeof(std::uint32_t))
  return reject(ProjectileShadowRangePath::IndexBudget);
 if(!vertexStride)
  return reject(ProjectileShadowRangePath::InvalidStride);
 if(vertexCount==sourceVertexCount&&indexCount==source.size())
  return reject(ProjectileShadowRangePath::WholeSource);
 const auto indexBytes=indexCount*sizeof(std::uint32_t);
 const auto vertexLimit=(byteLimit-indexBytes)/vertexStride;
 const bool tooLarge=vertexCount>vertexLimit;
 const bool tooSparse=vertexCount>2*indexCount;
 if(probe){probe->windowTooLarge=tooLarge;probe->windowTooSparse=tooSparse;}

 // Keep the existing straight copy and index rebase when its proof fits.
 if(!tooLarge&&!tooSparse){
  ProjectileShadowRange result{*first,vertexCount,{},{}};
  result.indices.reserve(indexCount);
  for(auto index:indices)result.indices.push_back(index-*first);
  return result;
 }

 // Baseline remains the original single contiguous fast path.
 if(!allowDense)return reject(tooLarge?ProjectileShadowRangePath::WindowBudget:ProjectileShadowRangePath::WindowSparse);

 // An index range can touch a few far-apart vertices, notably a shatter
 // partition. Gather only referenced vertices instead of uploading the
 // complete global VAO. Each emitted index selects its identical source
 // record; vertex_id is only a fetch address in OriginalShadowVertex.
 if(!vertexLimit)return reject(ProjectileShadowRangePath::VertexBudget);
 ProjectileShadowRange result;
 result.indices.reserve(indexCount);
 std::unordered_map<std::uint32_t,std::uint32_t> remap;
 const auto initialCount=std::min({indexCount,vertexLimit,std::size_t{4096}});
 remap.reserve(initialCount);
 result.sourceVertices.reserve(initialCount);
 for(auto original:indices){
  if(result.sourceVertices.size()==vertexLimit){
   auto known=remap.find(original);
   if(known==remap.end())return reject(ProjectileShadowRangePath::VertexBudget);
   result.indices.push_back(known->second);
   continue;
  }
  // The 4 MiB range limit bounds indexCount well inside uint32_t.
  const auto [it,added]=remap.try_emplace(original,std::uint32_t(result.sourceVertices.size()));
  if(added)result.sourceVertices.push_back(original);
  result.indices.push_back(it->second);
 }
 result.vertexCount=result.sourceVertices.size();
 if(probe)probe->path=ProjectileShadowRangePath::Dense;
 return result;
}

template<class Vertex>
std::vector<Vertex> GatherProjectileShadowVertices(std::span<const Vertex> source,
 const ProjectileShadowRange& range)
{
 static_assert(std::is_trivially_copyable_v<Vertex>);
 std::vector<Vertex> result(range.sourceVertices.size());
 for(std::size_t i=0;i<result.size();++i){
  auto original=range.sourceVertices[i];
  if(original>=source.size())
   throw std::runtime_error("Original projectile shadow dense range lost its source vertices");
  std::memcpy(&result[i], &source[original], sizeof(Vertex));
 }
 return result;
}

} // namespace rendering::metal4
