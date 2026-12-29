/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */
#pragma once
#include "Metal4PublishedRequestCache.h"
#include "Metal4DepthStateCache.h"
#include "Metal4ResidencyCommit.h"
#include <map>
#include "Rendering/Backend/NativeCPUPhaseTrace.h"
#include <functional>
#include <new>
#include <vector>

namespace rendering::metal4 {
struct PostprocessTextureStorage181;

// Reusable command memory and residency have the same retirement boundary.
// Each slot is reset/rebound only after its event AND feedback have retired.
// The primary may own one spare for CPU recording while the other executes.
// The spare never owns the primary: there is no cycle or unbounded frame queue.
struct RuntimeFrameSlot {
	std::shared_ptr<RuntimeFrameSlot> spare;
	std::shared_ptr<RuntimeFrameSlot> third; // independent allocator/residency, no cycles
 unsigned long long submittedAtThree=0,threeOutstanding=0;
	__strong id<MTL4CommandAllocator> allocator = nil;
	__strong id<MTL4CommandBuffer> command = nil;
	__strong id<MTLResidencySet> residency = nil;
	__strong NSHashTable* residentAllocations = nil;
	DepthStateCache depthStates;
	// A private packed-sensor allocation belongs to this exact physical slot.
	// At most 3 slots can exist per Runtime, including while recording.
	__strong id<MTLBuffer> sensorInvariantArena84 = nil;
	bool sensorInvariantArenaTried84=false;
	dispatch_queue_t residencyWorker = dispatch_queue_create("org.beyondallreason.metal4.residency",
		dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL,QOS_CLASS_USER_INITIATED,0));
};

// One serialized render request may contain several submissions (e.g. a prefix
// followed by the main pass). Keep all its publication pins until the request
// ends AND every submission owner has retired; not just its first submission.
// This is a lifetime boundary, not a simulation-frame counter or an async queue.
struct RuntimeFrameResources {
	explicit RuntimeFrameResources(std::shared_ptr<RuntimeFrameSlot> selected): slot(std::move(selected)) {}
	const std::shared_ptr<RuntimeFrameSlot> slot;
 NativeCPUTraceIdentity traceIdentity{}; // Scalars only; no extra completion/source owner.
	__strong NSMutableArray* retained = nil;
	__strong NSHashTable* requestedAllocations = nil;
 // Optional one initial actual strong table in the original graph.
 // No new resource owner after a request/graph publication, and no rearm.
 enum class OwnerGraphAction89 : unsigned {Raw,PinInitial,Covered};
 // Observer only; never influences the request/table/graph or pin decision.
 struct OwnerGraphTrace89 {bool active=false;uint64_t raw=0,table=0,covered=0,appendNS=0,duplicate=0,persistent=0,unique=0;} ownerGraphTrace89;
 unsigned ownerGraphState89=0; // 0 closed, 1 first unique candidate, 2 pinned
 bool ownerGraphInitialized89=false;
 const void* ownerGraphTable89=nullptr;
 const void* ownerGraphArray89=nullptr;
 void InitializeOwnerGraph89(bool on) noexcept{if(ownerGraphInitialized89){CloseOwnerGraph89();return;}ownerGraphInitialized89=true;ownerGraphState89=on?1u:0u;}
 void CloseOwnerGraph89() noexcept{ownerGraphState89=0;ownerGraphTable89=nullptr;ownerGraphArray89=nullptr;}
 OwnerGraphAction89 DecideOwnerGraph89() noexcept{
  if(ownerGraphState89==0)return OwnerGraphAction89::Raw;
  if(requestsPublished||graphPublished||!requestedAllocations||!retained){CloseOwnerGraph89();return OwnerGraphAction89::Raw;}
  if(ownerGraphState89==2){
   if(ownerGraphTable89==(__bridge const void*)requestedAllocations&&ownerGraphArray89==(__bridge const void*)retained)return OwnerGraphAction89::Covered;
   CloseOwnerGraph89();return OwnerGraphAction89::Raw;
  }
  if(requestedAllocations.count!=1){CloseOwnerGraph89();return OwnerGraphAction89::Raw;}
  return OwnerGraphAction89::PinInitial;
 }
 // Called only AFTER successful actual normal graph append of the table.
 bool ConfirmOwnerGraph89(NSHashTable* table,NSMutableArray* graph) noexcept{
  if(ownerGraphState89!=1||requestsPublished||graphPublished||!table||!graph||requestedAllocations!=table||retained!=graph||graph.lastObject!=table){CloseOwnerGraph89();return false;}
  ownerGraphTable89=(__bridge const void*)table;ownerGraphArray89=(__bridge const void*)graph;ownerGraphState89=2;return true;
 }
 NSArray* CopySynchronousOwnerGraph89(){CloseOwnerGraph89();return [retained copy];}
	// Published containers stay immutable even if a later prefix in this lease
	// registers more resources. The frame's caller serializes these mutations.
	NSHashTable* PublishRequestedAllocations() {
  CloseOwnerGraph89();
		requestsPublished = true;
		return requestedAllocations;
	}
	void AddUniqueRequestedAllocation(id<MTLAllocation> allocation) {
		if (requestsPublished) {
   CloseOwnerGraph89();
			NSHashTable* next = [requestedAllocations copy];
			if (!next) throw std::bad_alloc();
			requestedAllocations = next;
			requestsPublished = false;
		}
		[requestedAllocations addObject:allocation];
	}
	NSArray* PublishDeferredGraph() {
  CloseOwnerGraph89();
		graphPublished = true;
		return retained;
	}
	NSMutableArray* WritableRetained() {
		if (graphPublished) {
   CloseOwnerGraph89();
			NSMutableArray* next = [retained mutableCopy];
			if (!next) throw std::bad_alloc();
			retained = next;
			graphPublished = false;
		}
		return retained;
	}
	bool requestsPublished = false;
	bool graphPublished = false;
	std::uint64_t allocationRequests148 = 0;
	PublishedRequestState publications;
	ResidencyCommitTask residencyCommit;
	// Receipt is applied exactly once, after actual retirement, never on encode.
 std::function<void()> previousRetired;
 // Immutable prior producers may be encoded as inputs now, but must actually
 // complete before this command buffer can be submitted. Keys are retained by
 // the closures; repeated consumers do not add repeated completion work.
 std::map<const void*,std::function<void()>,std::less<const void*>> priorReadChecks;
 // Exact private image dependencies are ordered by the GPU queue. Their
 // producer success checks still precede the consumer's retirement receipt.
 std::map<const void*,std::function<void()>,std::less<const void*>> orderedGPUReadChecks;
 bool orderedGameFrame = false;
 unsigned priorReadClasses = 0;
 bool orderedCubeRead = false;
 uint64_t rankAtlasEvent = 0;
 uint64_t simulationFrame = 0;
 bool recordedWhilePending = false;
 bool keepResidency = false;
	bool recording = false;
	bool pending = false;
	bool completionTransferred = false;
	// Append-only for the whole request, including synchronous prefixes. Every
	// RuntimeSubmissionResources owns this frame, so feedback/failure retains
	// these pins without per-version Objective-C holders or graph-array appends.
	std::vector<std::shared_ptr<PostprocessTextureStorage181>> postprocessTextureOwners181;
};

// The feedback handler receives its own immutable object graph and a shared
// frame owner. Retaining an MTLBuffer alone does NOT pin a mutable pool slot:
// publications.used also prevents that storage from being overwritten.
struct RuntimeSubmissionResources {
	explicit RuntimeSubmissionResources(const std::shared_ptr<RuntimeFrameResources>& frame):
		owner(frame), retained(frame->CopySynchronousOwnerGraph89()) {}
	// The deferred path seals its own graph. A synchronous prefix still gets
	// an independent snapshot, including when its lease continues recording.
	struct DeferredPresentation {};
	RuntimeSubmissionResources(const std::shared_ptr<RuntimeFrameResources>& frame, DeferredPresentation):
		owner(frame), retained(frame->PublishDeferredGraph()) {}
	const std::shared_ptr<RuntimeFrameResources> owner;
	__strong NSArray* retained = nil;
};

} // namespace rendering::metal4
