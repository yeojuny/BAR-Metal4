// Inside NativeUIRecorder::Impl. Named callables let us recognize a list
// consisting only of literal vertices and color settings, without running it.
struct PanelBegin89 {
 NativeDrawPrimitive mode;
 std::string origin;
 void operator()(Impl& i) const {i.StartPrimitive(mode,origin,true);}
};
struct PanelVertex89 {
 float x,y,z,w;
 void operator()(Impl& i) const {
  if(!i.primitive){i.InvalidLegacyOperation();return;}
  i.RecordVertex(x,y,z,w);
 }
};
struct PanelColor89 {
 ScreenColor color;
 void operator()(Impl& i) const {i.state.draw.color=color;}
};
struct RetainedPanel89 {
 using Command=std::function<void(Impl&)>;
 std::vector<Command> fallback;
 std::array<ScreenVertex,32> data{};
 flowRecorded89::Bounds limits{};
 unsigned count=0,inherit=0;
 bool hasColor=false;
 ScreenColor last{};
 void draw(Impl& i)const{
  if(!i.CanDraw()||!i.replayDepth||!i.primitive||!i.legacyPrimitive||i.legacyTailCount||
     i.primitiveMode!=NativeDrawPrimitive::Quads||i.worldStage||i.screenRaster||i.sourceGPUline||
     i.activeOutput!=&i.output||!i.screenGPUTransform||!i.state.textureMatrixIdentity||
     i.screenTransform.affineTexture||i.width!=1920||i.height!=1080||!i.retainedSurface89){
   for(const auto& emit:fallback)emit(i);
   return;
  }
  // All vertices were checked for finiteness on entry. Preserve the
  // current color before the first literal, both current UVs (including
  // signed zero), and the exact command stream's last color after End.
  const auto incoming=i.state.draw.color;
  const auto tex=i.ProjectUV(i.state.draw.texCoord);
  auto& target=i.Output();
  target.TexCoord(tex[0],tex[1]);
  target.MultiTexCoord(1,tex[2],tex[3]);
  i.retainedData89.set(data.data(),count,inherit,incoming,tex);
  i.retainedData89.bounds=limits;
  target.Color(i.retainedData89.vertices[count-1].color);
  if(hasColor)i.state.draw.color=last;
 }
};
bool retainedSurface89=false;
flowRecorded89::Packet retainedData89;
static bool panelSource89(std::string_view origin) noexcept {
 return (origin.ends_with(":305")||origin.ends_with(":1997"))&&origin.find("gui_flowui.lua")!=origin.npos;
}
static void compactPanel89(NativeUICommandList& list) noexcept {
 // Already finished a valid Begin..End in a retained list. Do not
 // combine unknown commands, texture changes, list calls or nested work.
 auto& v=list.commands;
 if(v.size()<30)return;
 const auto end=v.size()-1;
 auto first=end;
 while(first>0 && end-first<128){
  const auto& c=v[first-1];
  if(!c.target<PanelVertex89>()&&!c.target<PanelColor89>())break;
  --first;
 }
 if(!first||first==end)return;
 auto start=v[first-1].target<PanelBegin89>();
 if(!start||start->mode!=NativeDrawPrimitive::Quads||!panelSource89(start->origin))return;
 const unsigned expected=start->origin.ends_with(":305")?28:32;
 try{
  auto a=std::make_shared<RetainedPanel89>();
  for(auto j=first;j<end;j++){
   if(auto vertex=v[j].target<PanelVertex89>()){
    if(!(vertex->w==1.f)||a->count>=expected)return;
    if(!a->hasColor)++a->inherit;
    a->data[a->count++]={vertex->x,vertex->y,vertex->z,a->last};
   }else if(auto color=v[j].target<PanelColor89>()){
    a->last=color->color;a->hasColor=true;
   }else return;
  }
  if(a->count!=expected)return;
  if(!flowRecorded89::localBounds(a->data.data(),a->count,a->limits))return;
  a->fallback.assign(v.begin()+first,v.begin()+end);
  RetainedPanel89::Command body=[a=std::move(a)](Impl& i){a->draw(i);};
  // All potentially allocating operations precede the first edit.
  v[first]=std::move(body);
  v.erase(v.begin()+first+1,v.begin()+end);
 }catch(const std::bad_alloc&){/* keep original commands */}
}
