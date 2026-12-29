/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */
#include "Metal4TerrainSquareSource.h"
#include "CommonPrepProbe89.h"
#include "TerrainSquarePrivateMetadata89.h" // squaremeta89
#include "Rendering/Backend/NativeTerrainSourceData.h"
#include "Rendering/Backend/NativeSMFTextureData.h"
#include <algorithm>

namespace rendering::metal4 {
namespace {
struct SquareImageOwner {
	std::shared_ptr<const NativeCUSTextureObject> object;
	std::shared_ptr<const WorldTerrainTiles> tiles;
	__strong id<MTLTexture> array=nil,view=nil;
};
id<MTLTexture> CachedTerrainSquareView(TerrainSquareViewCache& cache,id<MTLTexture> array,
	id<MTLDevice> device,NSUInteger mip,NSUInteger count,NSUInteger layer)
{
	const auto* active89=commonprep89::current;auto* probe89=active89&&active89->view?commonprep89::current:nullptr;const auto time89=commonprep89::Now(probe89!=nullptr);
	const std::array<NSUInteger,3> key{layer,mip,count};
	const auto found=cache.find(key);const bool hit89=found!=cache.end();const bool evict89=!hit89&&cache.size()>=256;
	id<MTLTexture> view=found!=cache.end()?found->second:
		[array newTextureViewWithPixelFormat:MTLPixelFormatBC1_RGBA textureType:MTLTextureType2D
			levels:NSMakeRange(mip,count) slices:NSMakeRange(layer,1)];
	Require(view!=nil,"Cannot create the original terrain square's same-storage layer/mip view");
	const auto extent=NATIVE_SMF_SQUARE_TEXELS>>mip;
	Require(view.parentTexture==array&&view.parentRelativeLevel==mip&&view.parentRelativeSlice==layer&&
		view.device==device&&view.textureType==MTLTextureType2D&&view.pixelFormat==MTLPixelFormatBC1_RGBA&&
		view.width==extent&&view.height==extent&&view.depth==1&&view.arrayLength==1&&view.sampleCount==1&&view.mipmapLevelCount==count,
		"Original terrain square view differs from its actual source layer/mip allocation");
	if(found==cache.end()){
		if(cache.size()>=256)cache.erase(cache.begin());
		cache.emplace(key,view);
	}
	if(probe89)probe89->View({reinterpret_cast<uintptr_t>((__bridge void*)array),layer,mip,count},hit89,evict89,commonprep89::NS(time89));
	return view;
}
id<MTLTexture> CachedPrivateTerrainSquareView89(TerrainSquareViewCache& cache,id<MTLTexture> array, // squaremeta89
	id<MTLDevice> device,NSUInteger mip,NSUInteger count,NSUInteger layer,bool product,bool certMatch,squaremeta89::Call& qa) // squaremeta89
{ // squaremeta89
	const auto* active89=commonprep89::current;auto* probe89=active89&&active89->view?commonprep89::current:nullptr;const auto time89=commonprep89::Now(probe89!=nullptr); // squaremeta89
	const std::array<NSUInteger,3> key{layer,mip,count}; // squaremeta89
	const auto found=cache.find(key);const bool hit89=found!=cache.end();const bool evict89=!hit89&&cache.size()>=256; // squaremeta89
	id<MTLTexture> view=found!=cache.end()?found->second: // squaremeta89
		[array newTextureViewWithPixelFormat:MTLPixelFormatBC1_RGBA textureType:MTLTextureType2D // squaremeta89
			levels:NSMakeRange(mip,count) slices:NSMakeRange(layer,1)]; // squaremeta89
	Require(view!=nil,"Cannot create the original terrain square's same-storage layer/mip view"); // squaremeta89
	const auto extent=NATIVE_SMF_SQUARE_TEXELS>>mip; // squaremeta89
	qa.ViewBegin(); // squaremeta89
	const bool skip=squaremeta89::UseView(product,certMatch,hit89); // squaremeta89
	if(skip){ // squaremeta89
	 const bool parent=view.parentTexture==array&&view.parentRelativeLevel==mip&&view.parentRelativeSlice==layer&&view.device==device; // squaremeta89
	 if(parent&&qa.record){qa.OmittedBegin();qa.OmittedEnd(true,true);} // squaremeta89
	 Require(parent&&view.mipmapLevelCount==count,"Original terrain square view differs from its actual source layer/mip allocation"); // squaremeta89
	}else if(!product&&certMatch&&hit89&&qa.record){ // squaremeta89
	 const bool parent=view.parentTexture==array&&view.parentRelativeLevel==mip&&view.parentRelativeSlice==layer&&view.device==device; // squaremeta89
	 bool shape=false; // squaremeta89
	 if(parent){qa.OmittedBegin();shape=view.textureType==MTLTextureType2D&&view.pixelFormat==MTLPixelFormatBC1_RGBA&&view.width==extent&&view.height==extent&&view.depth==1&&view.arrayLength==1&&view.sampleCount==1;qa.OmittedEnd(true);} // squaremeta89
	 Require(parent&&shape&&view.mipmapLevelCount==count,"Original terrain square view differs from its actual source layer/mip allocation"); // squaremeta89
	}else{ // squaremeta89
	Require(view.parentTexture==array&&view.parentRelativeLevel==mip&&view.parentRelativeSlice==layer&& // squaremeta89
		view.device==device&&view.textureType==MTLTextureType2D&&view.pixelFormat==MTLPixelFormatBC1_RGBA&& // squaremeta89
		view.width==extent&&view.height==extent&&view.depth==1&&view.arrayLength==1&&view.sampleCount==1&&view.mipmapLevelCount==count, // squaremeta89
		"Original terrain square view differs from its actual source layer/mip allocation"); // squaremeta89
	} // squaremeta89
	qa.ViewEnd(hit89,skip,evict89); // squaremeta89
	if(found==cache.end()){ // squaremeta89
		if(cache.size()>=256)cache.erase(cache.begin()); // squaremeta89
		cache.emplace(key,view); // squaremeta89
	} // squaremeta89
	if(probe89)probe89->View({reinterpret_cast<uintptr_t>((__bridge void*)array),layer,mip,count},hit89,evict89,commonprep89::NS(time89)); // squaremeta89
	return view; // squaremeta89
} // squaremeta89
} // namespace

CUSSourceImage ResolveNativeTerrainSquareImage(RuntimeLease& lease,const NativeCUSTextureBinding& binding,
	std::shared_ptr<const WorldTerrainTiles> cachedOwner,id<MTLTexture> array,uint32_t first,id<MTLSamplerState> sampler,TerrainSquareViewCache& views)
{
	Require(binding.knowledge==NativeCUSBindingKnowledge::BoundObject&&binding.object&&cachedOwner&&array!=nil&&sampler!=nil,
		"Original terrain square requires its actual bound object, committed cache batch and source sampler");
	const auto& object=binding.object;
	const auto backing=std::dynamic_pointer_cast<const NativeTerrainSquareBacking>(object->backing);
	Require(object->contextGeneration&&object->identity&&object->name&&object->target==NativeCUSTextureTarget::Image2D&&
		object->storage==NativeTextureStorageKnowledge::Published&&!object->image&&backing&&
		backing->storageGeneration==object->identity&&backing->contentVersion&&backing->contentVersion<=object->version,
		"Original terrain square lacks its matching immutable logical object/content owner");
	ValidateNativeTerrainSquareBacking(*backing); // O(1): no repeated full tile payload/index scan.
	Require(backing->tiles==cachedOwner,"Original terrain square belongs to another actual map cache owner");
	const auto mip=backing->firstSourceMip,count=backing->sourceMipCount;
	const uint32_t extent=NATIVE_SMF_SQUARE_TEXELS>>mip;
	Require(object->allocation==NativeTextureAllocation{extent,extent,1,count,1,0x83F1},
		"Original terrain square allocation differs from its actual BC1_RGBA source mip interval");

	const uint64_t columns=cachedOwner->gridWidth/NATIVE_SMF_TILES_PER_SQUARE;
	const uint64_t total=columns*(cachedOwner->gridHeight/NATIVE_SMF_TILES_PER_SQUARE);
	const uint64_t sourceSquare=uint64_t(backing->squareZ)*columns+backing->squareX;
	Require(first%2048==0&&first<total&&sourceSquare>=first&&
		sourceSquare-first<array.arrayLength&&array.arrayLength==std::min(uint64_t(2048),total-first),
		"Original terrain square does not belong to the supplied committed map batch range");
	Require(array.device==lease.Device()&&sampler.device==lease.Device()&&array.textureType==MTLTextureType2DArray&&
		array.pixelFormat==MTLPixelFormatBC1_RGBA&&array.width==NATIVE_SMF_SQUARE_TEXELS&&array.height==NATIVE_SMF_SQUARE_TEXELS&&
		array.depth==1&&array.sampleCount==1&&array.mipmapLevelCount==4&&array.storageMode==MTLStorageModeShared&&
		(array.usage&MTLTextureUsageShaderRead),
		"Original terrain square batch is not the actual uploaded shared BC1_RGBA array on this device");
	const NSUInteger layer=NSUInteger(sourceSquare-first);
	// Same format, without a swizzle or channel reinterpretation. Select source
	// mip k as view level0, exactly like streamed LoadSquareTexture(k)->TexImage0.
	// MTLTextureUsagePixelFormatView is not needed for this unchanged format.
	id<MTLTexture> view=CachedTerrainSquareView(views,array,lease.Device(),mip,count,layer);
	lease.AddAllocation(array);lease.AddAllocation(view);lease.Retain(sampler);
	auto* ownerProbe89=commonprep89::current;const auto ownerStart89=commonprep89::Now(ownerProbe89&&ownerProbe89->view);
	auto owner=std::make_shared<SquareImageOwner>();owner->object=object;owner->tiles=std::move(cachedOwner);owner->array=array;owner->view=view;
	if(ownerProbe89&&ownerProbe89->view){++ownerProbe89->owners;ownerProbe89->ownerNS+=commonprep89::NS(ownerStart89);}
	CUSSourceImage out;out.texture=view;out.sampler=sampler;out.owner=std::move(owner);
	out.flipV=false;out.depthImage=false;out.clampDepthCompare=false;
	// The real cache uploader synchronously filled all four Shared mip levels
	// before this batch became visible. There is no future producer to encode,
	// fake readiness flag to advance, completion callback, submission or wait.
	return out;
}
CUSSourceImage squaremeta89::ResolvePrivateTerrainSquareImage89(RuntimeLease& lease,const NativeCUSTextureBinding& binding, // squaremeta89
	std::shared_ptr<const WorldTerrainTiles> cachedOwner,id<MTLTexture> array,uint32_t first,id<MTLSamplerState> sampler,TerrainSquareViewCache& views,squaremeta89::Certificate& certificate) // squaremeta89
{ // squaremeta89
	squaremeta89::Call qa(lease); // squaremeta89
	const bool product=squaremeta89::Product(); // squaremeta89
	Require(binding.knowledge==NativeCUSBindingKnowledge::BoundObject&&binding.object&&cachedOwner&&array!=nil&&sampler!=nil, // squaremeta89
		"Original terrain square requires its actual bound object, committed cache batch and source sampler"); // squaremeta89
	const auto& object=binding.object; // squaremeta89
	const auto backing=std::dynamic_pointer_cast<const NativeTerrainSquareBacking>(object->backing); // squaremeta89
	Require(object->contextGeneration&&object->identity&&object->name&&object->target==NativeCUSTextureTarget::Image2D&& // squaremeta89
		object->storage==NativeTextureStorageKnowledge::Published&&!object->image&&backing&& // squaremeta89
		backing->storageGeneration==object->identity&&backing->contentVersion&&backing->contentVersion<=object->version, // squaremeta89
		"Original terrain square lacks its matching immutable logical object/content owner"); // squaremeta89
	ValidateNativeTerrainSquareBacking(*backing); // O(1): no repeated full tile payload/index scan. // squaremeta89
	Require(backing->tiles==cachedOwner,"Original terrain square belongs to another actual map cache owner"); // squaremeta89
	const auto mip=backing->firstSourceMip,count=backing->sourceMipCount; // squaremeta89
	const uint32_t extent=NATIVE_SMF_SQUARE_TEXELS>>mip; // squaremeta89
	Require(object->allocation==NativeTextureAllocation{extent,extent,1,count,1,0x83F1}, // squaremeta89
		"Original terrain square allocation differs from its actual BC1_RGBA source mip interval"); // squaremeta89
 // squaremeta89
	const uint64_t columns=cachedOwner->gridWidth/NATIVE_SMF_TILES_PER_SQUARE; // squaremeta89
	const uint64_t total=columns*(cachedOwner->gridHeight/NATIVE_SMF_TILES_PER_SQUARE); // squaremeta89
	const uint64_t sourceSquare=uint64_t(backing->squareZ)*columns+backing->squareX; // squaremeta89
	Require(first%2048==0&&first<total&&sourceSquare>=first&& // squaremeta89
		sourceSquare-first<array.arrayLength&&array.arrayLength==std::min(uint64_t(2048),total-first), // squaremeta89
		"Original terrain square does not belong to the supplied committed map batch range"); // squaremeta89
	if(product)qa.ArrayBegin();qa.CertBegin(); // squaremeta89
	const bool emptyBefore=views.empty(); // squaremeta89
	const squaremeta89::Identity key{squaremeta89::Ptr(cachedOwner.get()),squaremeta89::Ptr(array),squaremeta89::Ptr(lease.Device()),squaremeta89::Ptr(lease.ContextIdentity()),squaremeta89::Ptr(&views),first}; // squaremeta89
	const bool match=certificate.Matches(key,cachedOwner); // squaremeta89
	const bool clear=!match&&certificate.key.array; // squaremeta89
	if(clear)certificate.Clear(); // squaremeta89
	const bool skip=squaremeta89::UseArray(product,match); // squaremeta89
	qa.CertEnd(product);if(!product)qa.ArrayBegin(); // squaremeta89
	if(skip){ // squaremeta89
	 const bool live=array.device==lease.Device()&&sampler.device==lease.Device(); // squaremeta89
	 if(live&&qa.record){qa.OmittedBegin();qa.OmittedEnd(false,true);} // squaremeta89
	 Require(live,"Original terrain square batch is not the actual uploaded shared BC1_RGBA array on this device"); // squaremeta89
	}else if(!product&&match&&qa.record){ // squaremeta89
	 const bool live=array.device==lease.Device()&&sampler.device==lease.Device(); // squaremeta89
	 bool shape=false; // squaremeta89
	 if(live){qa.OmittedBegin();shape=array.textureType==MTLTextureType2DArray&&array.pixelFormat==MTLPixelFormatBC1_RGBA&&array.width==NATIVE_SMF_SQUARE_TEXELS&&array.height==NATIVE_SMF_SQUARE_TEXELS&&array.depth==1&&array.sampleCount==1&&array.mipmapLevelCount==4&&array.storageMode==MTLStorageModeShared&&(array.usage&MTLTextureUsageShaderRead);qa.OmittedEnd(false);} // squaremeta89
	 Require(live&&shape,"Original terrain square batch is not the actual uploaded shared BC1_RGBA array on this device"); // squaremeta89
	}else{ // squaremeta89
	Require(array.device==lease.Device()&&sampler.device==lease.Device()&&array.textureType==MTLTextureType2DArray&& // squaremeta89
		array.pixelFormat==MTLPixelFormatBC1_RGBA&&array.width==NATIVE_SMF_SQUARE_TEXELS&&array.height==NATIVE_SMF_SQUARE_TEXELS&& // squaremeta89
		array.depth==1&&array.sampleCount==1&&array.mipmapLevelCount==4&&array.storageMode==MTLStorageModeShared&& // squaremeta89
		(array.usage&MTLTextureUsageShaderRead), // squaremeta89
		"Original terrain square batch is not the actual uploaded shared BC1_RGBA array on this device"); // squaremeta89
	} // squaremeta89
	qa.ArrayEnd(match,skip,clear,!match&&!emptyBefore); // squaremeta89
	const NSUInteger layer=NSUInteger(sourceSquare-first); // squaremeta89
	// Same format, without a swizzle or channel reinterpretation. Select source // squaremeta89
	// mip k as view level0, exactly like streamed LoadSquareTexture(k)->TexImage0. // squaremeta89
	// MTLTextureUsagePixelFormatView is not needed for this unchanged format. // squaremeta89
	id<MTLTexture> view=CachedPrivateTerrainSquareView89(views,array,lease.Device(),mip,count,layer,product,match,qa); // squaremeta89
	lease.AddAllocation(array);lease.AddAllocation(view);lease.Retain(sampler); // squaremeta89
	auto* ownerProbe89=commonprep89::current;const auto ownerStart89=commonprep89::Now(ownerProbe89&&ownerProbe89->view); // squaremeta89
	auto owner=std::make_shared<SquareImageOwner>();owner->object=object;owner->tiles=std::move(cachedOwner);owner->array=array;owner->view=view; // squaremeta89
	if(ownerProbe89&&ownerProbe89->view){++ownerProbe89->owners;ownerProbe89->ownerNS+=commonprep89::NS(ownerStart89);} // squaremeta89
	const auto* exactTiles89=&owner->tiles; // squaremeta89
	CUSSourceImage out;out.texture=view;out.sampler=sampler;out.owner=std::move(owner); // squaremeta89
	out.flipV=false;out.depthImage=false;out.clampDepthCompare=false; // squaremeta89
	// The real cache uploader synchronously filled all four Shared mip levels // squaremeta89
	// before this batch became visible. There is no future producer to encode, // squaremeta89
	// fake readiness flag to advance, completion callback, submission or wait. // squaremeta89
	qa.CertBegin(); // squaremeta89
	const bool published=!match&&certificate.Publish(key,*exactTiles89,emptyBefore,true); // squaremeta89
	qa.CertEnd(product); // squaremeta89
	qa.End(published); // squaremeta89
	if(qa.record&&qa.match&&qa.hit&&!qa.record->witness[squaremeta89::WPresent]){ // squaremeta89
	 const auto postQAStart89=squaremeta89::Now(); // squaremeta89
	 if(qa.WitnessHit(key,layer,mip,count,object.get(),backing.get(),array,view,sampler,out.owner.get())){ // squaremeta89
	 auto& o=qa.record->oracle; // squaremeta89
	 o[squaremeta89::OPresent]=1;o[squaremeta89::ORole]=qa.record->row[squaremeta89::RRole];o[squaremeta89::OCall]=qa.call;o[squaremeta89::OBegin]=squaremeta89::Now(); // squaremeta89
	 o[squaremeta89::OOwner]=key.owner;o[squaremeta89::OObject]=squaremeta89::Ptr(object.get());o[squaremeta89::OBacking]=squaremeta89::Ptr(backing.get());o[squaremeta89::OObjectIdentity]=object->identity;o[squaremeta89::OObjectContext]=object->contextGeneration;o[squaremeta89::OObjectVersion]=object->version;o[squaremeta89::OStorageGeneration]=backing->storageGeneration;o[squaremeta89::OContentVersion]=backing->contentVersion; // squaremeta89
	 o[squaremeta89::OFirst]=first;o[squaremeta89::OSourceSquare]=sourceSquare;o[squaremeta89::OLayer]=layer;o[squaremeta89::OMip]=mip;o[squaremeta89::OCount]=count;o[squaremeta89::OTotal]=total; // squaremeta89
	 o[squaremeta89::OArray]=squaremeta89::Ptr(array);o[squaremeta89::OView]=squaremeta89::Ptr(view);o[squaremeta89::OCache]=squaremeta89::Ptr(&views);o[squaremeta89::OSampler]=squaremeta89::Ptr(sampler);o[squaremeta89::OReturnOwner]=squaremeta89::Ptr(out.owner.get()); // squaremeta89
	 o[squaremeta89::OArrayDevice]=squaremeta89::Ptr(array.device);o[squaremeta89::OSamplerDevice]=squaremeta89::Ptr(sampler.device);o[squaremeta89::OViewDevice]=squaremeta89::Ptr(view.device);o[squaremeta89::OParent]=squaremeta89::Ptr(view.parentTexture);o[squaremeta89::ORelLevel]=view.parentRelativeLevel;o[squaremeta89::ORelSlice]=view.parentRelativeSlice; // squaremeta89
	 o[squaremeta89::OArrayLength]=array.arrayLength;o[squaremeta89::OArrayType]=array.textureType;o[squaremeta89::OArrayFormat]=array.pixelFormat;o[squaremeta89::OArrayW]=array.width;o[squaremeta89::OArrayH]=array.height;o[squaremeta89::OArrayDepth]=array.depth;o[squaremeta89::OArraySamples]=array.sampleCount;o[squaremeta89::OArrayMips]=array.mipmapLevelCount;o[squaremeta89::OArrayStorage]=array.storageMode;o[squaremeta89::OArrayUsage]=array.usage; // squaremeta89
	 o[squaremeta89::OViewType]=view.textureType;o[squaremeta89::OViewFormat]=view.pixelFormat;o[squaremeta89::OViewW]=view.width;o[squaremeta89::OViewH]=view.height;o[squaremeta89::OViewDepth]=view.depth;o[squaremeta89::OViewArrayLength]=view.arrayLength;o[squaremeta89::OViewSamples]=view.sampleCount;o[squaremeta89::OViewMips]=view.mipmapLevelCount; // squaremeta89
	 o[squaremeta89::OArrayID]=array.gpuResourceID._impl;o[squaremeta89::OViewID]=view.gpuResourceID._impl;o[squaremeta89::OSamplerID]=sampler.gpuResourceID._impl; // squaremeta89
	 o[squaremeta89::OCertMatch]=match;o[squaremeta89::OHit]=qa.hit;o[squaremeta89::OArraySkip]=skip;o[squaremeta89::OViewSkip]=qa.viewSkip; // squaremeta89
	 const bool full=array.device==lease.Device()&&sampler.device==lease.Device()&&array.textureType==MTLTextureType2DArray&& // squaremeta89
	  array.pixelFormat==MTLPixelFormatBC1_RGBA&&array.width==NATIVE_SMF_SQUARE_TEXELS&&array.height==NATIVE_SMF_SQUARE_TEXELS&& // squaremeta89
	  array.depth==1&&array.sampleCount==1&&array.mipmapLevelCount==4&&array.storageMode==MTLStorageModeShared&&(array.usage&MTLTextureUsageShaderRead)&& // squaremeta89
	  first%2048==0&&first<total&&sourceSquare>=first&&sourceSquare-first<array.arrayLength&&array.arrayLength==std::min(uint64_t(2048),total-first)&& // squaremeta89
	  view.parentTexture==array&&view.parentRelativeLevel==mip&&view.parentRelativeSlice==layer&&view.device==lease.Device()&&view.textureType==MTLTextureType2D&&view.pixelFormat==MTLPixelFormatBC1_RGBA&& // squaremeta89
	  view.width==extent&&view.height==extent&&view.depth==1&&view.arrayLength==1&&view.sampleCount==1&&view.mipmapLevelCount==count; // squaremeta89
	 o[squaremeta89::OStockAll]=full; // squaremeta89
	 const auto actual=views.find({layer,mip,count}); // squaremeta89
	 o[squaremeta89::OOkay]=full&&match&&qa.hit&&certificate.Matches(key,*exactTiles89)&&actual!=views.end()&&actual->second==view&&out.texture==view&&out.sampler==sampler&&out.owner&& // squaremeta89
	  bool(o[squaremeta89::OArrayID])&&bool(o[squaremeta89::OViewID])&&bool(o[squaremeta89::OSamplerID]); // squaremeta89
	 o[squaremeta89::OEnd]=squaremeta89::Now(); // squaremeta89
	 } // squaremeta89
	 const auto postQAEnd89=squaremeta89::Now();auto& row89=qa.record->row;++row89[squaremeta89::RPostQACalls];if(postQAEnd89>=postQAStart89&&postQAStart89)row89[squaremeta89::RPostQANS]+=postQAEnd89-postQAStart89;else squaremeta89::Fail(nullptr,&row89); // squaremeta89
	} // squaremeta89
	return out; // squaremeta89
} // squaremeta89
} // namespace rendering::metal4
