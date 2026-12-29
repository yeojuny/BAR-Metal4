// QA-only private implementation inside PreparedTerrainSource::Impl.
// Original prepared graph owns the real source, program, textures and argument
// tables. No live callback is invoked by these independent reference replays.
 struct IBLImageProof89 {
  unsigned slot=0,unit=0,kind=0;bool vertex=false,compact=false,depth=false,flip=false,clamp=false,dep=false,read=false,done=false;
  size_t arenaIndex=TerrainCPUImages89::NoIndex;
  uint64_t rowPtr=0,objectPtr=0,identity=0,version=0,texture=0,textureID=0,sampler=0,samplerID=0,ownerPtr=0,proofPtr=0;
  terrainibloptic89::Physical root;
  std::weak_ptr<const NativeCUSTextureHistory::TargetState> rowOwner;
  std::weak_ptr<const NativeCUSTextureObject> objectOwner;
  std::weak_ptr<const void> owner;
  std::weak_ptr<const CUSCompletedModelImageProof> proof;
  SourceDependencyQuery160 query{};
  const std::type_info *depType=nullptr,*readType=nullptr,*doneType=nullptr;
  template<class A,class B>static bool SameOwner(const A& a,const B& b)noexcept{
   return !a.owner_before(b)&&!b.owner_before(a);
  }
  bool Capture(const NativeTerrainSquareDraw& src,NativeTerrainUniformSlot sl,ImageKind k,bool v,
               const TerrainCPUImageView89& view,size_t at){
   namespace o=terrainibloptic89;
   if(!src.program.uniforms||at>=view.size())return false;
   const int32_t u=Int(*src.program.uniforms,sl,1).x;
   if(u<0||size_t(u)>=NativeCUSTextureHistory::Units)return false;
   const auto& row=src.images.Units().at(size_t(u));
   if(!row)return false;
   const auto target=k==ImageKind::Cube?NativeCUSTextureTarget::Cube:NativeCUSTextureTarget::Image2D;
   const auto& b=(*row)[size_t(target)];
   // Unbound/default/incomplete storage is contextual, not a hypothetical
   // physical source identity. Neither stock nor product is changed.
   if(b.knowledge!=NativeCUSBindingKnowledge::BoundObject||!b.object)return false;
   const auto& x=view[at];
   if(!x.texture||!x.sampler||!x.owner)return false;
   slot=unsigned(sl);unit=unsigned(u);kind=unsigned(k);vertex=v;compact=view.Compact();
   if(compact){
    if(!view.arena||!view.row||at>=view.row->count)return false;
    arenaIndex=view.row->ids[at];if(arenaIndex>=view.arena->storage.size())return false;
   }
   depth=x.depthImage;flip=x.flipV;clamp=x.clampDepthCompare;
   dep=bool(x.encodeDependencies);read=bool(x.requireReadable);done=bool(x.didComplete);
   rowPtr=o::Ptr(row.get());objectPtr=o::Ptr(b.object.get());identity=b.object->identity;version=b.object->version;
   texture=o::Ptr(x.texture);textureID=x.texture.gpuResourceID._impl;
   sampler=o::Ptr(x.sampler);samplerID=x.sampler.gpuResourceID._impl;root=o::Root(x.texture);
   ownerPtr=o::Ptr(x.owner.get());proofPtr=o::Ptr(x.completedModelProof.get());
   rowOwner=row;objectOwner=b.object;owner=x.owner;proof=x.completedModelProof;query=x.dependencyQuery160;
   depType=&x.encodeDependencies.target_type();readType=&x.requireReadable.target_type();doneType=&x.didComplete.target_type();
   return rowPtr&&objectPtr&&identity&&version&&texture&&textureID&&sampler&&samplerID&&root&&ownerPtr;
  }
  bool Match(const NativeTerrainSquareDraw& src,const TerrainCPUImageView89& view,size_t at)const{
   namespace o=terrainibloptic89;
   if(at>=view.size()||compact!=view.Compact()||!src.program.uniforms)return false;
   const auto sl=NativeTerrainUniformSlot(slot);const auto k=ImageKind(kind);
   if(Int(*src.program.uniforms,sl,1).x!=int32_t(unit))return false;
   const auto& row=src.images.Units().at(unit);if(!row||rowOwner.expired()||!SameOwner(rowOwner,row)||rowPtr!=o::Ptr(row.get()))return false;
   const auto target=k==ImageKind::Cube?NativeCUSTextureTarget::Cube:NativeCUSTextureTarget::Image2D;
   const auto& b=(*row)[size_t(target)];
   if(b.knowledge!=NativeCUSBindingKnowledge::BoundObject||!b.object||objectOwner.expired()||!SameOwner(objectOwner,b.object)||
      objectPtr!=o::Ptr(b.object.get())||identity!=b.object->identity||version!=b.object->version)return false;
   if(compact&&(!view.arena||!view.row||at>=view.row->count||arenaIndex!=view.row->ids[at]||arenaIndex>=view.arena->storage.size()))return false;
   const auto& x=view[at];
   return x.texture&&x.sampler&&x.owner&&!owner.expired()&&SameOwner(owner,x.owner)&&SameOwner(proof,x.completedModelProof)&&
     texture==o::Ptr(x.texture)&&textureID==x.texture.gpuResourceID._impl&&sampler==o::Ptr(x.sampler)&&samplerID==x.sampler.gpuResourceID._impl&&
     ownerPtr==o::Ptr(x.owner.get())&&proofPtr==o::Ptr(x.completedModelProof.get())&&root==o::Root(x.texture)&&
     depth==x.depthImage&&flip==x.flipV&&clamp==x.clampDepthCompare&&dep==bool(x.encodeDependencies)&&read==bool(x.requireReadable)&&done==bool(x.didComplete)&&
     query.context==x.dependencyQuery160.context&&query.read==x.dependencyQuery160.read&&
     depType&&readType&&doneType&&*depType==x.encodeDependencies.target_type()&&*readType==x.requireReadable.target_type()&&*doneType==x.didComplete.target_type();
  }
  bool SharedSame(const IBLImageProof89& a)const noexcept{
   return compact&&a.compact&&arenaIndex==a.arenaIndex&&slot==a.slot&&unit==a.unit&&kind==a.kind&&vertex==a.vertex&&
    rowPtr==a.rowPtr&&objectPtr==a.objectPtr&&identity==a.identity&&version==a.version&&
    texture==a.texture&&textureID==a.textureID&&sampler==a.sampler&&samplerID==a.samplerID&&ownerPtr==a.ownerPtr&&proofPtr==a.proofPtr&&root==a.root&&
    depth==a.depth&&flip==a.flip&&clamp==a.clamp&&dep==a.dep&&read==a.read&&done==a.done&&
    SameOwner(rowOwner,a.rowOwner)&&SameOwner(objectOwner,a.objectOwner)&&SameOwner(owner,a.owner)&&SameOwner(proof,a.proof)&&
    query.context==a.query.context&&query.read==a.query.read&&depType&&a.depType&&readType&&a.readType&&doneType&&a.doneType&&
    *depType==*a.depType&&*readType==*a.readType&&*doneType==*a.doneType;
  }
 };
 struct IBLLeafProof89 {
  const NativeTerrainSquareDraw* original=nullptr;
  std::weak_ptr<const OriginalProgram> programOwner;
  uint64_t seq=0,program=0,pipeline=0,depthState=0,vertexTable=0,fragmentTable=0,uniformBuffer=0,uniformAddress=0,uniformOffset=0;
  uint64_t pos=0,col=0,ind=0,posAddress=0,colAddress=0,indAddress=0,posLength=0,colLength=0,indLength=0;
  uint32_t count=0,fragmentCount=0;bool indexed=false,border=false,compact=false,numericHit=false,depthHit=false,issued=false;
  NativeWorldDrawState world;NativePolygonMode polygon=NativePolygonMode::Fill;
  std::optional<effectstate::Raster> raster;
  std::vector<IBLImageProof89> images;
  std::array<uint8_t,sizeof(Uniform)> pre{},stock{};
  uint64_t reads=0;
 };
 struct IBLProof89 {
  struct Arm {__strong id<MTLTexture> color=nil,depth=nil;__strong id<MTLBuffer> raw=nil;};
  struct Reference {std::array<id<MTL4ArgumentTable>,2> vertex{},fragment{};std::array<TerrainGeometryBuffers,2> geometry{};};
  terrainibloptic89::Key key;
  uint64_t sourcePtr=0,preparedPtr=0,sourceGeneration=0,devicePtr=0,allocated=0,recommended=0,usedBefore=0,usedAfter=0,passPtr=0,liveEncoder=0;
  size_t row=0,plane=0,rawBytes=0;
  std::string dir;
  std::vector<IBLLeafProof89> leaves;
  std::vector<Reference> refs;
  std::array<id<MTLBuffer>,2> referenceUniform{};
  std::array<Arm,4> arms;
  __strong id<MTLBuffer> liveRaw=nil,seedRaw=nil;
  uint64_t candidate=0,numeric=0,depthHits=0,shares=0,unique=0,depExpected=0,doneExpected=0,readsExpected=0,actualDep=0,actualDone=0,actualReads=0,actualIssue=0;
  uint64_t freshGeometryBytes=0;
  std::array<uint64_t,4> replayed{};
  bool failed=false,prepared=false,configured=false,seeded=false,privateEncoded=false,registered=false;
  bool Reject(const char* why)noexcept{
   failed=true;try{LOG("[TerrainIBLOptic89] reject=%s sim=%llu draw=%llu submit=%llu face=%u",why,(unsigned long long)key.sim,(unsigned long long)key.draw,(unsigned long long)key.submit,unsigned(key.face));}catch(...){}return false;
  }
 };
 std::unique_ptr<IBLProof89> iblProof89;
 static constexpr size_t IBLStride89=1536;
 bool IBLObserving89()const noexcept{return iblProof89&&!iblProof89->failed;}
 void BeginIBLOptic89(RuntimeLease& lease,const CUSSourceTarget& target,bool deferred)noexcept{
  namespace o=terrainibloptic89;
  const auto* r=o::current;if(!r||!r->output||!o::Path())return;
  try{
   auto q=std::make_unique<IBLProof89>();q->key=r->key;q->dir=std::string(o::Path())+"/ibl";q->sourcePtr=o::Ptr(source.get());q->preparedPtr=o::Ptr(this);
   q->sourceGeneration=source?source->contextGeneration:0;q->devicePtr=o::Ptr(lease.Device());iblProof89=std::move(q);auto& p=*iblProof89;
   if(!source||!source->drawEntered||source->deferredEntered||source->deferred||source->stage!=NativeWorldDrawStage::TerrainReflection||
     deferred||p.key.face!=3||p.key.draw!=source->sourceDrawFrame||p.key.submit!=lease.SourceSubmission()||p.key.context!=o::Ptr(lease.ContextIdentity())||
     !p.key.job||!p.key.request||!p.key.backingPtr||!p.key.storageGeneration||!p.key.contentVersion||p.key.backing.expired()||
     !p.key.colorRoot||!p.key.depthRoot||p.key.colorRoot.ptr==p.key.depthRoot.ptr||p.key.colorRoot.id==p.key.depthRoot.id||
     !p.sourceGeneration||target.width!=p.key.width||target.height!=p.key.height||!target.width||target.width!=target.height||
     target.logicalWidth!=target.width||target.logicalHeight!=target.height||target.samples!=1||target.colors[0]!=MTLPixelFormatRGBA8Unorm||
     target.depth!=MTLPixelFormatDepth32Float||target.stencil!=MTLPixelFormatInvalid||target.combinedColor!=MTLPixelFormatInvalid||
     !std::all_of(target.colors.begin()+1,target.colors.end(),[](auto v){return v==MTLPixelFormatInvalid;})){
    p.Reject("target_source");return;
   }
   if(target.width>SIZE_MAX/4||size_t(target.width)*4>SIZE_MAX/target.height)return void(p.Reject("row_extent"));
   p.row=size_t(target.width)*4;p.plane=p.row*target.height;
   if(p.row%256||p.plane>SIZE_MAX/2)return void(p.Reject("row_alignment_extent"));
   p.rawBytes=2*p.plane;
  }catch(...){if(iblProof89)iblProof89->Reject("begin_exception");}
 }
 template<class T>static bool IBLStream89(id<MTLBuffer> b,const std::vector<T>& original)noexcept{
  if(original.empty())return b==nil;
  if(original.size()>SIZE_MAX/sizeof(T))return false;const auto n=original.size()*sizeof(T);
  return b&&b.storageMode==MTLStorageModeShared&&b.contents&&b.gpuAddress&&b.length==n&&b.allocatedSize>=n&&std::memcmp(b.contents,original.data(),n)==0;
 }
 static bool IBLGeometry89(const Draw& d,const NativeTerrainSquareDraw& src)noexcept{
  const auto& m=src.Geometry();return IBLStream89(d.positions,m.positions)&&IBLStream89(d.colors,m.colors)&&IBLStream89(d.indices,m.indices)&&
   d.indexed==m.indexed&&d.count==(m.indexed?m.indices.size():m.positions.size());
 }
 static bool IBLReferenceGeometry89(const TerrainGeometryBuffers& d,const NativeTerrainSquareDraw& src)noexcept{
  const auto& m=src.Geometry();return IBLStream89(d.positions,m.positions)&&IBLStream89(d.colors,m.colors)&&IBLStream89(d.indices,m.indices);
 }
 static bool IBLRasterSame89(const effectstate::Raster& a,const effectstate::Raster& b)noexcept{
  const auto& x=a.viewport;const auto& y=b.viewport;const auto& s=a.scissor;const auto& t=b.scissor;
  return x.originX==y.originX&&x.originY==y.originY&&x.width==y.width&&x.height==y.height&&x.znear==y.znear&&x.zfar==y.zfar&&
   s.x==t.x&&s.y==t.y&&s.width==t.width&&s.height==t.height;
 }
 bool IBLLeafMatch89(const IBLLeafProof89& w,const Draw& d,const TerrainCPUImageView89& view)const{
  namespace o=terrainibloptic89;
  if(!w.original||!d.program||w.programOwner.expired()||!IBLImageProof89::SameOwner(w.programOwner,d.program)||w.program!=o::Ptr(d.program.get())||
    !w.original->program.definition||!terraintransport89::Owner(w.original->program.definition->consumer,d.program)||
    w.original->sequence!=w.seq||w.seq!=d.sequence||w.pipeline!=o::Ptr(d.pipeline)||w.depthState!=o::Ptr(d.depth)||
    w.vertexTable!=o::Ptr(d.vertex)||w.fragmentTable!=o::Ptr(d.fragment)||w.uniformBuffer!=o::Ptr(d.uniforms)||
    w.pos!=o::Ptr(d.positions)||w.col!=o::Ptr(d.colors)||w.ind!=o::Ptr(d.indices)||w.posAddress!=d.positions.gpuAddress||
    w.colAddress!=d.colors.gpuAddress||w.indAddress!=d.indices.gpuAddress||w.posLength!=d.positions.length||w.colLength!=d.colors.length||w.indLength!=d.indices.length||
    w.count!=d.count||w.indexed!=d.indexed||!(w.world==d.world)||w.polygon!=d.polygon||!w.raster||!d.raster||!IBLRasterSame89(*w.raster,*d.raster)||
    std::bit_cast<uint32_t>(w.world.offsetFactor)!=std::bit_cast<uint32_t>(d.world.offsetFactor)||std::bit_cast<uint32_t>(w.world.offsetUnits)!=std::bit_cast<uint32_t>(d.world.offsetUnits)||
    w.compact!=view.Compact()||w.images.size()!=view.size()||w.border!=d.program->profile.border||w.fragmentCount!=d.program->profile.fragment.size()||
    !d.uniforms||d.uniforms.storageMode!=MTLStorageModeShared||!d.uniforms.contents||w.uniformOffset>d.uniforms.length||sizeof(Uniform)>d.uniforms.length-w.uniformOffset||
    d.uniforms.gpuAddress>UINT64_MAX-w.uniformOffset||w.uniformAddress!=d.uniforms.gpuAddress+w.uniformOffset||
    std::memcmp(w.pre.data(),static_cast<const uint8_t*>(d.uniforms.contents)+w.uniformOffset,sizeof(Uniform))||
    !IBLGeometry89(d,*w.original))return false;
  for(size_t n=0;n<w.images.size();++n)if(!w.images[n].Match(*w.original,view,n))return false;
  return true;
 }
 void WitnessIBLDraw89(const Draw& d,const TerrainCPUImageView89& view,const NativeTerrainSquareDraw& src,bool compact,bool numericHit,bool depthHit,size_t offset)noexcept{
  if(!IBLObserving89())return;auto& q=*iblProof89;namespace o=terrainibloptic89;
  try{
   if(!d.program||d.program->profile.composite||d.program->profile.deferred||!d.raster||(d.world.cullEnabled&&d.world.cull==NativeWorldCull::FrontAndBack)||
     !d.uniforms||d.uniforms.storageMode!=MTLStorageModeShared||!d.uniforms.contents||offset>d.uniforms.length||sizeof(Uniform)>d.uniforms.length-offset||
     d.uniforms.gpuAddress>UINT64_MAX-offset||!d.uniforms.gpuAddress||!d.pipeline||!d.depth||!d.vertex||!d.fragment||!d.positions||!d.count||
     compact!=view.Compact()||(!compact&&(numericHit||depthHit))||view.size()!=1+d.program->profile.fragment.size())
    return void(q.Reject("leaf_shape"));
   IBLLeafProof89 w;w.original=&src;w.seq=d.sequence;w.program=o::Ptr(d.program.get());w.programOwner=d.program;w.pipeline=o::Ptr(d.pipeline);w.depthState=o::Ptr(d.depth);
   w.vertexTable=o::Ptr(d.vertex);w.fragmentTable=o::Ptr(d.fragment);w.uniformBuffer=o::Ptr(d.uniforms);w.uniformOffset=offset;w.uniformAddress=d.uniforms.gpuAddress+offset;
   w.pos=o::Ptr(d.positions);w.col=o::Ptr(d.colors);w.ind=o::Ptr(d.indices);w.posAddress=d.positions.gpuAddress;w.colAddress=d.colors.gpuAddress;w.indAddress=d.indices.gpuAddress;
   w.posLength=d.positions.length;w.colLength=d.colors.length;w.indLength=d.indices.length;w.count=d.count;w.indexed=d.indexed;w.border=d.program->profile.border;
   w.fragmentCount=unsigned(d.program->profile.fragment.size());w.world=d.world;w.polygon=d.polygon;w.raster=d.raster;w.compact=compact;w.numericHit=numericHit;w.depthHit=depthHit;
   std::memcpy(w.pre.data(),static_cast<const uint8_t*>(d.uniforms.contents)+offset,sizeof(Uniform));
   for(size_t n=0;n<view.size();++n){
    const auto sl=n?d.program->profile.fragment[n-1].slot:NativeTerrainUniformSlot::heightMapTex;
    const auto k=n?d.program->profile.fragment[n-1].kind:ImageKind::Color2D;
    IBLImageProof89 image;if(!image.Capture(src,sl,k,!n,view,n))return void(q.Reject("image_bound_source"));
    w.images.push_back(std::move(image));
   }
   if(!IBLLeafMatch89(w,d,view))return void(q.Reject("leaf_initial_oracle"));
   q.leaves.push_back(std::move(w));
  }catch(...){q.Reject("leaf_exception");}
 }
 static id<MTL4ArgumentTable> IBLTable89(id<MTLDevice> device,NSUInteger buffers,NSUInteger textures,NSUInteger samplers){
  auto d=[MTL4ArgumentTableDescriptor new];if(!d)return nil;d.maxBufferBindCount=buffers;d.maxTextureBindCount=textures;d.maxSamplerStateBindCount=samplers;d.initializeBindings=YES;
  NSError* err=nil;auto v=[device newArgumentTableWithDescriptor:d error:&err];return err?nil:v;
 }
 static bool IBLCharge89(IBLProof89& q,id<MTLDevice> device,uint64_t bytes)noexcept{
  if(!bytes||bytes>UINT64_MAX-q.allocated||!terrainibloptic89::Charge(bytes))return false;
  q.allocated+=bytes;return q.recommended&&device.currentAllocatedSize<=q.recommended-q.recommended/10;
 }
 struct IBLRange89 {uint64_t begin=0,end=0;};
 static bool IBLAddRange89(id<MTLBuffer> b,std::vector<IBLRange89>& ranges,bool independent){
  if(!b)return true;
  const uint64_t u=b.gpuAddress,n=b.length;if(!u||!n||u>UINT64_MAX-n)return false;
  if(independent&&std::any_of(ranges.begin(),ranges.end(),[&](const auto& a){return u<a.end&&a.begin<u+n;}))return false;
  ranges.push_back({u,u+n});return true;
 }
 static bool IBLUniqueTexture89(id<MTLTexture> t,const IBLProof89& q,std::vector<terrainibloptic89::Physical>& seen){
  namespace o=terrainibloptic89;
  const auto root=o::Root(t);if(!t||!root||t.parentTexture||t.iosurface||t.buffer||t.heap||
    root.ptr==q.key.colorRoot.ptr||root.id==q.key.colorRoot.id||root.ptr==q.key.depthRoot.ptr||root.id==q.key.depthRoot.id)return false;
  for(const auto& w:q.leaves)for(const auto& im:w.images)if(im.root.ptr==root.ptr||im.root.id==root.id)return false;
  for(const auto& a:seen)if(a.ptr==root.ptr||a.id==root.id)return false;
  seen.push_back(root);return true;
 }
 bool IBLPrepare89(RuntimeLease& lease,const CUSSourceTarget& target){
  if(!IBLObserving89())return false;auto& q=*iblProof89;namespace o=terrainibloptic89;
  try{
   if(!arena89||draws.empty()||draws.size()!=q.leaves.size()||!TerrainByteRetention89())return q.Reject("actual_compact_scope");
   auto device=lease.Device();q.recommended=device.recommendedMaxWorkingSetSize;q.usedBefore=device.currentAllocatedSize;
   if(!q.recommended||q.usedBefore>q.recommended-q.recommended/10||q.rawBytes>device.maxBufferLength||draws.size()>SIZE_MAX/IBLStride89||
     draws.size()*IBLStride89>device.maxBufferLength)return q.Reject("working_set");
   NativeTerrainMatrixMemo<simd_float4x4> stockMemo;
   std::map<size_t,const IBLImageProof89*> arenaSeen;
   std::vector<std::pair<size_t,size_t>> stockOwners;std::set<const void*> seenOwners;
   std::vector<IBLRange89> occupied;std::set<uint64_t> tables;
   for(size_t n=0;n<draws.size();++n){
    auto& w=q.leaves[n];const auto& d=draws[n];const auto view=Images(n);
    if(!IBLLeafMatch89(w,d,view)||!w.original||w.original->deferred||w.original->border!=w.border)return q.Reject("actual_leaf_oracle");
    if(n&&w.seq<=q.leaves[n-1].seq)return q.Reject("actual_order");
    // Independent stock numeric build, including each observed sampler slot
    // selected by original Int() and original ImageParameters, not candidate bytes.
    auto stock=DrawUniform(*w.original,d.program->profile,target,stockMemo);
    for(size_t i=0;i<w.images.size();++i){
     const auto& im=w.images[i];const auto& x=view[i];
     const auto targetType=ImageKind(im.kind)==ImageKind::Cube?NativeCUSTextureTarget::Cube:NativeCUSTextureTarget::Image2D;
     const auto& b=(*w.original->images.Units()[im.unit])[size_t(targetType)];
     if(!b.object||b.knowledge!=NativeCUSBindingKnowledge::BoundObject)return q.Reject("stock_image_object");
     auto& params=i?stock.images[i-1]:stock.heightImage;
     ImageParameters(params,b.object->sampling,x,im.vertex);
     if(im.root.ptr==q.key.colorRoot.ptr||im.root.id==q.key.colorRoot.id||im.root.ptr==q.key.depthRoot.ptr||im.root.id==q.key.depthRoot.id)return q.Reject("input_live_alias");
     if(seenOwners.insert(x.owner.get()).second){stockOwners.emplace_back(n,i);q.depExpected+=im.dep;q.doneExpected+=im.done;}
     q.readsExpected+=im.read;
     if(im.compact){
      auto [it,fresh]=arenaSeen.emplace(im.arenaIndex,&im);
      if(fresh)++q.unique;else{if(!im.SharedSame(*it->second))return q.Reject("compact_owner_alias");++q.shares;}
     }
    }
    std::memcpy(w.stock.data(),&stock,sizeof(Uniform));
    if(w.stock!=w.pre)return q.Reject("independent_stock_uniform");
    // Original stock depth resolver AFTER all actual leaves and owner roster.
    // No provider/dependency/read/completion callback is re-entered.
    if(effectstate::Depth(lease,w.original->world,target.stencil)!=d.depth)return q.Reject("independent_stock_depth");
    q.candidate+=w.compact;q.numeric+=w.numericHit;q.depthHits+=w.depthHit;
    for(auto b:{d.uniforms,d.positions,d.colors,d.indices})if(!IBLAddRange89(b,occupied,false))return q.Reject("live_buffer_range");
    tables.insert(w.vertexTable);tables.insert(w.fragmentTable);
   }
   if(!q.candidate||!q.numeric||!q.depthHits||!q.shares||q.unique!=arena89->storage.size()||stockOwners!=firstOwners)return q.Reject("actual_owner_roster");
   // Two independent stock reference tables and immutable fresh geometry,
   // disjoint uniform ranges and no difference to logical image slots.
   const size_t uniformBytes=draws.size()*IBLStride89;
   // The raw packet is six two-plane buffers, plus four six-slice
   // color cubes/four depth images, and two independent geometry copies.
   // Preflight lower bound before physical allocation; Charge checks actual
   // allocatedSize and current working set afterwards.
   uint64_t projected=0;
   const auto account=[&](uint64_t n){if(n>UINT64_MAX-projected)return false;projected+=n;return true;};
   if(q.plane>UINT64_MAX/40||uniformBytes>UINT64_MAX/2||!account(uint64_t(q.plane)*40)||!account(uint64_t(uniformBytes)*2))return q.Reject("projected_extent");
   for(const auto& w:q.leaves){const auto& mesh=w.original->Geometry();
    const auto geometryBytes=[&](const auto& v){using T=typename std::decay_t<decltype(v)>::value_type;
     return v.size()<=UINT64_MAX/2/sizeof(T)&&account(uint64_t(v.size())*sizeof(T)*2);};
    if(!geometryBytes(mesh.positions)||!geometryBytes(mesh.colors)||!geometryBytes(mesh.indices))return q.Reject("projected_geometry");
   }
   const auto charged=o::chargedBytes.load(std::memory_order_relaxed),headroom=q.recommended-q.recommended/10-q.usedBefore;
   if(charged>o::PhysicalCap||projected>o::PhysicalCap-charged||projected>headroom)return q.Reject("projected_budget");
   for(auto& u:q.referenceUniform){
    u=[device newBufferWithLength:uniformBytes options:MTLResourceStorageModeShared];
    if(!u||u.length!=uniformBytes||!u.contents||!IBLAddRange89(u,occupied,true)||!IBLCharge89(q,device,u.allocatedSize))return q.Reject("reference_uniform");
    std::memset(u.contents,0,uniformBytes);
   }
   q.refs.resize(draws.size());
   for(size_t n=0;n<draws.size();++n){
    const auto& w=q.leaves[n];const auto& d=draws[n];const auto view=Images(n);auto& r=q.refs[n];const auto& mesh=w.original->Geometry();
    auto fresh=[&](const auto& stream,__strong id<MTLBuffer>& out){
     using T=typename std::decay_t<decltype(stream)>::value_type;if(stream.empty())return true;
     if(stream.size()>SIZE_MAX/sizeof(T)||stream.size()>device.maxBufferLength/sizeof(T))return false;
     const auto bytes=stream.size()*sizeof(T);out=[device newBufferWithBytes:stream.data() length:bytes options:MTLResourceStorageModeShared];
     if(!IBLStream89(out,stream)||!IBLAddRange89(out,occupied,true)||!IBLCharge89(q,device,out.allocatedSize)||bytes>UINT64_MAX-q.freshGeometryBytes)return false;
     q.freshGeometryBytes+=bytes;return true;
    };
    for(unsigned a=0;a<2;++a){
     auto& geom=r.geometry[a];if(!fresh(mesh.positions,geom.positions)||!fresh(mesh.colors,geom.colors)||!fresh(mesh.indices,geom.indices))return q.Reject("fresh_geometry");
     auto u=q.referenceUniform[a];auto* dest=static_cast<uint8_t*>(u.contents)+n*IBLStride89;std::memcpy(dest,w.stock.data(),sizeof(Uniform));
     const uint64_t addr=u.gpuAddress+n*IBLStride89;if(!addr||addr%256||std::memcmp(dest,w.stock.data(),sizeof(Uniform)))return q.Reject("reference_uniform_bytes");
     auto v=r.vertex[a]=IBLTable89(device,w.border?3:2,2,1);auto f=r.fragment[a]=IBLTable89(device,2,w.fragmentCount*2,w.fragmentCount);
     if(!v||!f||!tables.insert(o::Ptr(v)).second||!tables.insert(o::Ptr(f)).second)return q.Reject("reference_table");
     [v setAddress:geom.positions.gpuAddress atIndex:0];[v setAddress:addr atIndex:1];if(w.border)[v setAddress:geom.colors.gpuAddress atIndex:2];
     const auto& h=view.front();[v setTexture:h.texture.gpuResourceID atIndex:h.depthImage?1:0];[v setSamplerState:h.sampler.gpuResourceID atIndex:0];
     [f setAddress:addr atIndex:1];
     for(unsigned i=0;i<w.fragmentCount;++i){const auto& x=view[i+1];const auto k=d.program->profile.fragment[i].kind;
      [f setTexture:x.texture.gpuResourceID atIndex:i*2+(k==ImageKind::Color2D&&x.depthImage?1:0)];
      [f setSamplerState:x.sampler.gpuResourceID atIndex:i];}
    }
   }
   std::vector<o::Physical> roots;
   auto buffer=[&](unsigned poison)->id<MTLBuffer>{
    auto r=[device newBufferWithLength:q.rawBytes options:MTLResourceStorageModeShared];
    if(!r||r.length!=q.rawBytes||!r.contents||!IBLAddRange89(r,occupied,true)||!IBLCharge89(q,device,r.allocatedSize))return nil;
    std::memset(r.contents,poison,q.plane);std::memset(static_cast<uint8_t*>(r.contents)+q.plane,poison+1,q.plane);return r;
   };
   for(unsigned a=0;a<q.arms.size();++a){
    auto& r=q.arms[a];auto c=[MTLTextureDescriptor textureCubeDescriptorWithPixelFormat:MTLPixelFormatRGBA8Unorm size:q.key.width mipmapped:NO];
    auto d=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatDepth32Float width:q.key.width height:q.key.height mipmapped:NO];
    c.storageMode=d.storageMode=MTLStorageModePrivate;c.usage=MTLTextureUsageRenderTarget|MTLTextureUsageShaderRead;d.usage=MTLTextureUsageRenderTarget;
    r.color=[device newTextureWithDescriptor:c];r.depth=[device newTextureWithDescriptor:d];r.raw=buffer(0x91+a*2);
    if(!r.color||!r.depth||!r.raw||r.color.device!=device||r.depth.device!=device||
      r.color.textureType!=MTLTextureTypeCube||r.depth.textureType!=MTLTextureType2D||
      r.color.pixelFormat!=MTLPixelFormatRGBA8Unorm||r.depth.pixelFormat!=MTLPixelFormatDepth32Float||
      r.color.sampleCount!=1||r.depth.sampleCount!=1||r.color.mipmapLevelCount!=1||r.depth.mipmapLevelCount!=1||
      r.color.width!=q.key.width||r.color.height!=q.key.height||r.depth.width!=q.key.width||r.depth.height!=q.key.height||
      r.color.storageMode!=MTLStorageModePrivate||r.depth.storageMode!=MTLStorageModePrivate||
      r.color.framebufferOnly||r.depth.framebufferOnly||!IBLUniqueTexture89(r.color,q,roots)||!IBLUniqueTexture89(r.depth,q,roots)||
      !IBLCharge89(q,device,r.color.allocatedSize)||!IBLCharge89(q,device,r.depth.allocatedSize))return q.Reject("private_target_or_budget");
   }
   q.liveRaw=buffer(0x99);q.seedRaw=buffer(0x9b);if(!q.liveRaw||!q.seedRaw)return q.Reject("live_seed_buffers");q.usedAfter=device.currentAllocatedSize;
   if(q.usedAfter>q.recommended-q.recommended/10)return q.Reject("working_set_after");
   for(auto u:q.referenceUniform)lease.AddAllocation(u);
   for(const auto& r:q.refs)for(unsigned a=0;a<2;++a){lease.Retain(r.vertex[a]);lease.Retain(r.fragment[a]);const auto& g=r.geometry[a];lease.AddAllocation(g.positions);if(g.colors)lease.AddAllocation(g.colors);if(g.indices)lease.AddAllocation(g.indices);}
   for(const auto& r:q.arms){lease.AddAllocation(r.color);lease.AddAllocation(r.depth);lease.AddAllocation(r.raw);}
   lease.AddAllocation(q.liveRaw);lease.AddAllocation(q.seedRaw);
   q.prepared=true;return true;
  }catch(...){return q.Reject("prepare_exception");}
 }
 bool IBLPass89(MTL4RenderPassDescriptor* p,bool same)noexcept{
  if(!IBLObserving89())return false;auto& q=*iblProof89;namespace o=terrainibloptic89;
  if(!p)return q.Reject("pass_missing");auto c=p.colorAttachments[0];auto d=p.depthAttachment;
  auto ct=c.texture,dt=d.texture;
  if(!ct||!dt||o::Ptr(ct.device)!=q.devicePtr||ct.device!=dt.device||ct.textureType!=MTLTextureTypeCube||dt.textureType!=MTLTextureType2D||
   ct.storageMode!=MTLStorageModePrivate||dt.storageMode!=MTLStorageModePrivate||ct.pixelFormat!=MTLPixelFormatRGBA8Unorm||dt.pixelFormat!=MTLPixelFormatDepth32Float||
   ct.sampleCount!=1||dt.sampleCount!=1||ct.width!=q.key.width||ct.height!=q.key.height||dt.width!=q.key.width||dt.height!=q.key.height||
   ct.parentTexture||ct.iosurface||ct.buffer||ct.heap||dt.parentTexture||dt.iosurface||dt.buffer||dt.heap||
   o::Root(ct)!=q.key.colorRoot||o::Root(dt)!=q.key.depthRoot||
   p.renderTargetWidth!=q.key.width||p.renderTargetHeight!=q.key.height||c.slice!=q.key.face||c.level||c.depthPlane||c.resolveTexture||
   d.slice||d.level||d.depthPlane||d.resolveTexture||p.stencilAttachment.texture||
   c.loadAction!=MTLLoadActionLoad||d.loadAction!=MTLLoadActionLoad||c.storeAction!=MTLStoreActionStore||d.storeAction!=MTLStoreActionStore||
   (same&&q.passPtr!=o::Ptr(p)))return q.Reject("pass_identity");
  for(unsigned i=1;i<8;++i)if(p.colorAttachments[i].texture)return q.Reject("pass_extra_color");
  return true;
 }
 bool IBLConfigure89(MTL4RenderPassDescriptor* p,const std::vector<uint64_t>& ord)noexcept{
  if(!IBLObserving89())return false;auto& q=*iblProof89;
  if(!q.prepared||q.configured||ord.size()!=q.leaves.size()||!IBLPass89(p,false))return q.Reject("configure_scope");
  for(size_t i=0;i<ord.size();++i)if(ord[i]!=q.leaves[i].seq)return q.Reject("configure_order");
  q.passPtr=terrainibloptic89::Ptr(p);q.configured=true;return true;
 }
 static void IBLBlitBefore89(id<MTL4ComputeCommandEncoder> e){
  [e barrierAfterQueueStages:MTLStageVertex|MTLStageFragment|MTLStageDispatch|MTLStageBlit beforeStages:MTLStageBlit visibilityOptions:MTL4VisibilityOptionDevice];
 }
 static void IBLBlitAfter89(id<MTL4ComputeCommandEncoder> e){
  [e barrierAfterStages:MTLStageBlit beforeQueueStages:MTLStageVertex|MTLStageFragment|MTLStageDispatch|MTLStageBlit visibilityOptions:MTL4VisibilityOptionDevice];
 }
 static void IBLReadPair89(id<MTL4ComputeCommandEncoder> e,const IBLProof89& q,id<MTLTexture> c,id<MTLTexture> d,id<MTLBuffer> raw){
  const auto size=MTLSizeMake(q.key.width,q.key.height,1);const auto origin=MTLOriginMake(0,0,0);
  [e copyFromTexture:c sourceSlice:q.key.face sourceLevel:0 sourceOrigin:origin sourceSize:size toBuffer:raw destinationOffset:0 destinationBytesPerRow:q.row destinationBytesPerImage:0];
  [e copyFromTexture:d sourceSlice:0 sourceLevel:0 sourceOrigin:origin sourceSize:size toBuffer:raw destinationOffset:q.plane destinationBytesPerRow:q.row destinationBytesPerImage:0];
 }
 static void IBLAbortEncoder89(id<MTL4CommandEncoder> e,bool attemptedEnd)noexcept{if(e&&!attemptedEnd){@try{[e endEncoding];}@catch(NSException* ignored){(void)ignored;}}}
 bool IBLSeed89(id<MTL4CommandBuffer> command,MTL4RenderPassDescriptor* p){
  if(!IBLObserving89())return false;auto& q=*iblProof89;
  if(!q.configured||q.seeded||!dependencies||encoded||!command||!IBLPass89(p,true))return q.Reject("seed_scope");
  id<MTL4ComputeCommandEncoder> e=nil;bool attemptedEnd=false;
  try{
   e=[command computeCommandEncoder];if(!e)return q.Reject("seed_encoder");
   IBLBlitBefore89(e);const auto size=MTLSizeMake(q.key.width,q.key.height,1);const auto origin=MTLOriginMake(0,0,0);
   for(auto& a:q.arms){
    [e copyFromTexture:p.colorAttachments[0].texture sourceSlice:q.key.face sourceLevel:0 sourceOrigin:origin sourceSize:size toTexture:a.color destinationSlice:q.key.face destinationLevel:0 destinationOrigin:origin];
    [e copyFromTexture:p.depthAttachment.texture sourceSlice:0 sourceLevel:0 sourceOrigin:origin sourceSize:size toTexture:a.depth destinationSlice:0 destinationLevel:0 destinationOrigin:origin];
   }
   IBLReadPair89(e,q,p.colorAttachments[0].texture,p.depthAttachment.texture,q.seedRaw);
   IBLBlitAfter89(e);attemptedEnd=true;[e endEncoding];e=nil;q.seeded=true;return true;
  }catch(...){IBLAbortEncoder89(e,attemptedEnd);q.Reject("seed_exception");throw std::runtime_error("IBL optic QA seed encode aborted");}
 }
 void MarkIBLDep89()noexcept{if(IBLObserving89())++iblProof89->actualDep;}
 void MarkIBLIssue89(size_t i,uint64_t actualReads,id<MTL4RenderCommandEncoder> e)noexcept{
  if(!IBLObserving89())return;auto& q=*iblProof89;
  try{
   if(!q.seeded||i>=q.leaves.size()||i!=q.actualIssue||!e||q.leaves[i].issued)return void(q.Reject("actual_issue"));
   auto& w=q.leaves[i];const auto enc=terrainibloptic89::Ptr(e);
   if(q.liveEncoder&&q.liveEncoder!=enc)return void(q.Reject("actual_encoder"));
   if(actualReads!=std::count_if(w.images.begin(),w.images.end(),[](const auto& a){return a.read;}))return void(q.Reject("actual_read_count"));
   q.liveEncoder=enc;w.issued=true;w.reads=actualReads;++q.actualIssue;q.actualReads+=actualReads;
  }catch(...){q.Reject("issue_exception");}
 }
 void MarkIBLComplete89()noexcept{if(IBLObserving89())++iblProof89->actualDone;}
 static bool IBLReplay89(const Draw& d,id<MTL4ArgumentTable> f,id<MTL4ArgumentTable> v,id<MTLBuffer> indices,id<MTL4RenderCommandEncoder> e){
  if(!d.raster||!d.pipeline||!d.depth||!f||!v||!d.count||(d.world.cullEnabled&&d.world.cull==NativeWorldCull::FrontAndBack)||
    (d.indexed&&(!indices||!indices.gpuAddress||!indices.length)))return false;
  effectstate::RasterState(e,d.world,*d.raster);
  [e setDepthClipMode:d.world.depthClamp?MTLDepthClipModeClamp:MTLDepthClipModeClip];
  [e setCullMode:!d.world.cullEnabled||d.world.cull==NativeWorldCull::None?MTLCullModeNone:d.world.cull==NativeWorldCull::Front?MTLCullModeFront:MTLCullModeBack];
  [e setTriangleFillMode:d.polygon==NativePolygonMode::Line?MTLTriangleFillModeLines:MTLTriangleFillModeFill];
  [e setRenderPipelineState:d.pipeline];[e setDepthStencilState:d.depth];
  [e setArgumentTable:f atStages:MTLRenderStageFragment];[e setArgumentTable:v atStages:MTLRenderStageVertex];
  if(d.indexed)[e drawIndexedPrimitives:MTLPrimitiveTypeTriangle indexCount:d.count indexType:MTLIndexTypeUInt32 indexBuffer:indices.gpuAddress indexBufferLength:indices.length];
  else [e drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:d.count instanceCount:1];
  return true;
 }
 static bool IBLReadBack89(id<MTL4CommandBuffer> cmd,const IBLProof89& q,id<MTLTexture> c,id<MTLTexture> d,id<MTLBuffer> raw){
  id<MTL4ComputeCommandEncoder> e=nil;bool attemptedEnd=false;
  try{e=[cmd computeCommandEncoder];if(!e)return false;IBLBlitBefore89(e);IBLReadPair89(e,q,c,d,raw);IBLBlitAfter89(e);attemptedEnd=true;[e endEncoding];e=nil;return true;}
  catch(...){IBLAbortEncoder89(e,attemptedEnd);throw std::runtime_error("IBL optic QA readback encode aborted");}
 }
 bool IBLFinish89(id<MTL4CommandBuffer> command,MTL4RenderPassDescriptor* p){
  if(!IBLObserving89())return false;auto& q=*iblProof89;namespace o=terrainibloptic89;
  if(!q.configured||!q.seeded||q.privateEncoded||!finished||completed||!command||q.actualIssue!=draws.size()||encodedDraws!=draws.size()||
   q.actualDep!=q.depExpected||q.actualReads!=q.readsExpected||!IBLPass89(p,true))return q.Reject("finish_scope");
  try{
   if(!IBLReadBack89(command,q,p.colorAttachments[0].texture,p.depthAttachment.texture,q.liveRaw))return q.Reject("live_read");
   for(unsigned a=0;a<4;++a){
    const auto& r=q.arms[a];auto pd=[MTL4RenderPassDescriptor new];if(!pd)return q.Reject("private_descriptor");
    pd.renderTargetWidth=q.key.width;pd.renderTargetHeight=q.key.height;pd.defaultRasterSampleCount=1;
    auto c=pd.colorAttachments[0];c.texture=r.color;c.slice=q.key.face;c.level=0;c.loadAction=MTLLoadActionLoad;c.storeAction=MTLStoreActionStore;
    auto d=pd.depthAttachment;d.texture=r.depth;d.loadAction=MTLLoadActionLoad;d.storeAction=MTLStoreActionStore;
    id<MTL4RenderCommandEncoder> e=nil;bool attemptedEnd=false;bool good=true;
    try{
     e=[command renderCommandEncoderWithDescriptor:pd];if(!e)return q.Reject("private_encoder");
     [e barrierAfterQueueStages:MTLStageVertex|MTLStageFragment|MTLStageDispatch|MTLStageBlit beforeStages:MTLStageVertex|MTLStageFragment visibilityOptions:MTL4VisibilityOptionDevice];
     [e setViewport:MTLViewport{0,0,double(q.key.width),double(q.key.height),0,1}];[e setScissorRect:MTLScissorRect{0,0,q.key.width,q.key.height}];
     for(size_t n=0;n<draws.size()&&good;++n){
      const auto& w=q.leaves[n];const auto& live=draws[n];
      if(!w.issued||!IBLLeafMatch89(w,live,Images(n))){good=false;break;}
      if(a==3&&w.compact)continue; // O omits only actual candidate-admitted leaves.
      if(a<2)good=IBLReplay89(live,q.refs[n].fragment[a],q.refs[n].vertex[a],q.refs[n].geometry[a].indices,e);
      else good=IBLReplay89(live,live.fragment,live.vertex,live.indices,e);
      if(good)++q.replayed[a];
     }
     [e barrierAfterStages:MTLStageFragment beforeQueueStages:MTLStageVertex|MTLStageFragment|MTLStageDispatch|MTLStageBlit visibilityOptions:MTL4VisibilityOptionDevice];
     attemptedEnd=true;[e endEncoding];e=nil;
    }catch(...){IBLAbortEncoder89(e,attemptedEnd);q.Reject("replay_exception");throw std::runtime_error("IBL optic QA replay encode aborted");}
    if(!good||!IBLReadBack89(command,q,r.color,r.depth,r.raw))return q.Reject("private_read");
   }
   if(q.replayed[0]!=draws.size()||q.replayed[1]!=draws.size()||q.replayed[2]!=draws.size()||q.replayed[3]!=draws.size()-q.candidate)return q.Reject("replay_counts");
   q.privateEncoded=true;
   // Numeric identities and weak backing only across frames. The natural
   // copy observer independently requires producer encoded submission.
   q.registered=o::RegisterProducer(q.key);if(!q.registered)return q.Reject("producer_register");
   LOG("[TerrainIBLOptic89] event=private_encoded sim=%llu draw=%llu submit=%llu face=%u issued=%llu candidates=%llu",(unsigned long long)q.key.sim,(unsigned long long)q.key.draw,(unsigned long long)q.key.submit,unsigned(q.key.face),(unsigned long long)q.actualIssue,(unsigned long long)q.candidate);
   return true;
  }catch(...){q.Reject("finish_exception");throw std::runtime_error("IBL optic QA finish encode aborted");}
 }
 void PublishIBLOptic89(RuntimeLease& lease,const CUSSourceTarget& target)noexcept{
  if(!IBLObserving89()||!IBLPrepare89(lease,target))return;
  const auto* request=terrainibloptic89::current;if(!request||!request->output){iblProof89->Reject("publish_scope");return;}
  auto& b=*request->output;b.self=this;
  b.configure=[](void* x,MTL4RenderPassDescriptor* p,const std::vector<uint64_t>& ord){return static_cast<Impl*>(x)->IBLConfigure89(p,ord);};
  b.seed=[](void* x,id<MTL4CommandBuffer> c,MTL4RenderPassDescriptor* p){return static_cast<Impl*>(x)->IBLSeed89(c,p);};
  b.finish=[](void* x,id<MTL4CommandBuffer> c,MTL4RenderPassDescriptor* p){return static_cast<Impl*>(x)->IBLFinish89(c,p);};
 }
 template<size_t N>static bool IBLTSVRow89(std::FILE* f,const uint64_t (&v)[N]){
  for(size_t i=0;i<N;++i)if(std::fprintf(f,i?"\t%llu":"%llu",(unsigned long long)v[i])<0)return false;
  return std::fputc('\n',f)!=EOF;
 }
 void SaveIBLOptic89()noexcept{
  namespace o=terrainibloptic89;
  if(!IBLObserving89())return;auto& q=*iblProof89;
  try{
   if(!completed||!q.prepared||!q.configured||!q.seeded||!q.privateEncoded||!q.registered||
     q.actualIssue!=draws.size()||q.actualDep!=q.depExpected||q.actualDone!=q.doneExpected||q.actualReads!=q.readsExpected||
     q.replayed[0]!=draws.size()||q.replayed[1]!=draws.size()||q.replayed[2]!=draws.size()||q.replayed[3]!=draws.size()-q.candidate)return void(q.Reject("retired_scope"));
   for(size_t i=0;i<draws.size();++i)if(!IBLLeafMatch89(q.leaves[i],draws[i],Images(i))||
     !IBLReferenceGeometry89(q.refs[i].geometry[0],*q.leaves[i].original)||!IBLReferenceGeometry89(q.refs[i].geometry[1],*q.leaves[i].original)||
     std::memcmp(q.leaves[i].stock.data(),static_cast<const uint8_t*>(q.referenceUniform[0].contents)+i*IBLStride89,sizeof(Uniform))||
     std::memcmp(q.leaves[i].stock.data(),static_cast<const uint8_t*>(q.referenceUniform[1].contents)+i*IBLStride89,sizeof(Uniform)))return void(q.Reject("retired_leaf_oracle"));
   auto raw=[&](const char* name,id<MTLBuffer> b){
    auto file=q.dir+"/"+name;auto* f=std::fopen(file.c_str(),"wx");if(!f)return false;
    const bool ok=b&&b.contents&&b.length==q.rawBytes&&std::fwrite(b.contents,1,q.rawBytes,f)==q.rawBytes;return std::fclose(f)==0&&ok;
   };
   if(!raw("A1.bin",q.arms[0].raw)||!raw("A2.bin",q.arms[1].raw)||!raw("B.bin",q.arms[2].raw)||!raw("O.bin",q.arms[3].raw)||!raw("Live.bin",q.liveRaw)||!raw("Seed.bin",q.seedRaw))return void(q.Reject("raw_files"));
   auto uniforms=[&](const char* name,unsigned k){
    auto file=q.dir+"/"+name;auto* f=std::fopen(file.c_str(),"wx");if(!f)return false;bool ok=true;
    for(size_t i=0;i<draws.size();++i){const auto& w=q.leaves[i];const auto* data=k==0?w.stock.data():k==1?w.pre.data():static_cast<const uint8_t*>(draws[i].uniforms.contents)+w.uniformOffset;
     ok=std::fwrite(data,1,sizeof(Uniform),f)==sizeof(Uniform)&&ok;}
    return std::fclose(f)==0&&ok;
   };
   if(!uniforms("UniformStock.bin",0)||!uniforms("UniformPre.bin",1)||!uniforms("UniformPost.bin",2))return void(q.Reject("uniform_files"));
   auto tsv=[&](const char* name,const char* h,auto emit){
    auto file=q.dir+"/"+name;auto* f=std::fopen(file.c_str(),"wx");if(!f)return false;
    bool ok=std::fputs(h,f)>=0;ok=emit(f)&&ok;return std::fclose(f)==0&&ok;
   };
   if(!tsv("meta.tsv","sim\tdraw\tjob\trequest\tsubmit\tcontext\tbacking\tstorage_generation\tcontent_version\tface\twidth\theight\trow_bytes\tplane_bytes\traw_bytes\tcolor_ptr\tcolor_id\tdepth_ptr\tdepth_id\tsource\tsource_generation\tprepared_impl\tpass\tlive_encoder\tleaves\tissued\tcandidate\tnumeric_hits\tdepth_hits\tunique\tshares\tfirst_owners\tdeps\treads\tcompletion_callbacks\ta1\ta2\tb\to\tallocated\trecommended\tused_before\tused_after\tfresh_geometry_bytes\tretired\n",
    [&](std::FILE* f){const uint64_t v[]={q.key.sim,q.key.draw,q.key.job,q.key.request,q.key.submit,q.key.context,q.key.backingPtr,q.key.storageGeneration,q.key.contentVersion,q.key.face,q.key.width,q.key.height,q.row,q.plane,q.rawBytes,
      q.key.colorRoot.ptr,q.key.colorRoot.id,q.key.depthRoot.ptr,q.key.depthRoot.id,q.sourcePtr,q.sourceGeneration,q.preparedPtr,q.passPtr,q.liveEncoder,draws.size(),q.actualIssue,q.candidate,q.numeric,q.depthHits,q.unique,q.shares,firstOwners.size(),q.actualDep,q.actualReads,q.actualDone,
      q.replayed[0],q.replayed[1],q.replayed[2],q.replayed[3],q.allocated,q.recommended,q.usedBefore,q.usedAfter,q.freshGeometryBytes,1};return IBLTSVRow89(f,v);}))return void(q.Reject("meta_file"));
   if(!tsv("planes.tsv","arm\tplane\tformat\tslice\tlevel\ttexture\tresource\traw_buffer\toffset\tbytes\tpoison\n",
    [&](std::FILE* f){bool ok=true;for(unsigned a=0;a<6;++a)for(unsigned k=0;k<2;++k){
     const auto root=a<4?o::Root(k?q.arms[a].depth:q.arms[a].color):(k?q.key.depthRoot:q.key.colorRoot);const auto raw=a<4?q.arms[a].raw:a==4?q.liveRaw:q.seedRaw;
     const uint64_t v[]={a,k,uint64_t(k?MTLPixelFormatDepth32Float:MTLPixelFormatRGBA8Unorm),k?0u:uint64_t(q.key.face),0,root.ptr,root.id,o::Ptr(raw),k*q.plane,q.plane,0x91u+a*2+k};
     ok=IBLTSVRow89(f,v)&&ok;}return ok;}))return void(q.Reject("planes_file"));
   if(!tsv("draw-witness.tsv","seq\tprogram\tpipeline\tdepth\tvertex\tfragment\tuniform_buffer\tuniform_address\tuniform_offset\tpositions\tposition_address\tposition_length\tcolors\tcolor_address\tcolor_length\tindices\tindex_address\tindex_length\tcount\tindexed\tborder\tfragment_count\timage_count\tactual_reads\tissued\ta1_vertex\ta2_vertex\ta1_fragment\ta2_fragment\ta1_uniform\ta2_uniform\ta1_uniform_address\ta2_uniform_address\ta1_positions\ta2_positions\ta1_colors\ta2_colors\ta1_indices\ta2_indices\tcandidate\tnumeric_hit\tdepth_hit\n",
    [&](std::FILE* f){bool ok=true;for(size_t i=0;i<q.leaves.size();++i){const auto& w=q.leaves[i];const auto& r=q.refs[i];
     const uint64_t v[]={w.seq,w.program,w.pipeline,w.depthState,w.vertexTable,w.fragmentTable,w.uniformBuffer,w.uniformAddress,w.uniformOffset,w.pos,w.posAddress,w.posLength,w.col,w.colAddress,w.colLength,w.ind,w.indAddress,w.indLength,w.count,uint64_t(w.indexed),uint64_t(w.border),w.fragmentCount,w.images.size(),w.reads,uint64_t(w.issued),o::Ptr(r.vertex[0]),o::Ptr(r.vertex[1]),o::Ptr(r.fragment[0]),o::Ptr(r.fragment[1]),o::Ptr(q.referenceUniform[0]),o::Ptr(q.referenceUniform[1]),q.referenceUniform[0].gpuAddress+i*IBLStride89,q.referenceUniform[1].gpuAddress+i*IBLStride89,o::Ptr(r.geometry[0].positions),o::Ptr(r.geometry[1].positions),o::Ptr(r.geometry[0].colors),o::Ptr(r.geometry[1].colors),o::Ptr(r.geometry[0].indices),o::Ptr(r.geometry[1].indices),uint64_t(w.compact),uint64_t(w.numericHit),uint64_t(w.depthHit)};
     ok=IBLTSVRow89(f,v)&&ok;}return ok;}))return void(q.Reject("draw_file"));
   if(!tsv("image-witness.tsv","seq\tindex\tslot\tunit\tkind\tvertex\tcompact\tarena_index\trow\tobject\tidentity\tversion\ttexture\ttexture_id\tsampler\tsampler_id\troot\troot_id\towner\tproof\tdepth\tflip\tclamp\tdep\tread\tdone\n",
    [&](std::FILE* f){bool ok=true;for(const auto& w:q.leaves)for(size_t n=0;n<w.images.size();++n){const auto& im=w.images[n];const uint64_t v[]={w.seq,n,im.slot,im.unit,im.kind,uint64_t(im.vertex),uint64_t(im.compact),im.arenaIndex,im.rowPtr,im.objectPtr,im.identity,im.version,im.texture,im.textureID,im.sampler,im.samplerID,im.root.ptr,im.root.id,im.ownerPtr,im.proofPtr,uint64_t(im.depth),uint64_t(im.flip),uint64_t(im.clamp),uint64_t(im.dep),uint64_t(im.read),uint64_t(im.done)};ok=IBLTSVRow89(f,v)&&ok;}return ok;}))return void(q.Reject("images_file"));
   if(!tsv("owners.tsv","draw_index\timage_index\towner\tdep\tdone\n",
    [&](std::FILE* f){bool ok=true;for(const auto& [d,i]:firstOwners){const auto& im=q.leaves.at(d).images.at(i);const uint64_t v[]={d,i,im.ownerPtr,uint64_t(im.dep),uint64_t(im.done)};ok=IBLTSVRow89(f,v)&&ok;}return ok;}))return void(q.Reject("owners_file"));
   LOG("[TerrainIBLOptic89] event=retired sim=%llu draw=%llu submit=%llu face=%u leaves=%llu candidates=%llu raw=6 uniforms=3 witness=5",(unsigned long long)q.key.sim,(unsigned long long)q.key.draw,(unsigned long long)q.key.submit,unsigned(q.key.face),(unsigned long long)draws.size(),(unsigned long long)q.candidate);
  }catch(...){q.Reject("retired_write_exception");}
 }
