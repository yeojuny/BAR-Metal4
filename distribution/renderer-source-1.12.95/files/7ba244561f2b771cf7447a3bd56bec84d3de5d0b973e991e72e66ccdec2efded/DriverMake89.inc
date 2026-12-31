namespace rendering::decaldriver89 {
std::shared_ptr<NativeGroundDecalInstances> Make(size_t n,uint32_t samples,std::byte*& dest){
 dest=nullptr;if(!Enabled()||!Current()||!n||!decalcapacity89::Representable(n,sizeof(Row)))return {};
 try{
  const auto len=n*sizeof(Row);auto b=Current()->Allocate(len,samples);
  if(!b||!b->contents||b->logical!=len)return {};
  // True byte array; default-init of std::byte performs no writes; NOT Row[n].
  auto* raw=::new(b->contents) std::byte[len];if(raw!=b->contents)return {};
  auto p=std::make_shared<const Published>(Published{Current(),b,raw,n});
  auto out=std::shared_ptr<NativeGroundDecalInstances>(new NativeGroundDecalInstances,Holder{p});
  if(Owner(out)!=p.get())return {};dest=raw;return out;
 }catch(const std::bad_alloc&){return {};}
}
}

