// Exact source scalar/append envelope only on original actual trace window.
// No graph scan, no resource owner additions, no new GPU or user operation.
namespace {
bool InitialRequestGraphPin89() noexcept{
 static const bool enabled=[](){const char* p=std::getenv("BAR_LOCAL_REQUEST_GRAPH_TABLE89");return p&&p[0]=='1'&&p[1]=='\0';}();return enabled;
}
bool ObserveOwnerPin89() noexcept{
 static const bool enabled=[](){const char* p=std::getenv("BAR_QA_OWNER_GRAPH_PIN89");return p&&p[0]=='1'&&p[1]=='\0';}();return enabled;
}
void OwnerGraphPinReport89(const RuntimeFrameResources& frame,uint64_t runtimeIndex,uint64_t submit,const void* context,const void* lease,unsigned route,bool persistent)noexcept{
 if(!ObserveOwnerPin89())return;
 auto job=owner89::Job();static thread_local owner89::Budget budget;
 if(!budget.Admit(job,64,"pin_graph"))return;
 const auto& p=frame.ownerGraphTrace89;const auto& identity=frame.traceIdentity;
 const bool exact=p.active&&identity.request==job.request&&identity.job==job.job&&identity.draw==job.draw&&identity.simulation==job.simulation&&identity.lease&&runtimeIndex&&submit&&context&&lease;
 if(!exact)++budget.failed;
 try{LOG("[OwnerGraphPin89] event=graph serial=%u request=%llu job=%llu draw=%llu sim=%lld lease=%llu lease_ptr=%llu context=%llu submit=%llu runtime=%llu route=%u ordered=%u persistent=%u flag=%u exact=%u request_calls=%llu unique_requests=%llu graph=%llu requests_published=%u graph_published=%u table_resident=%u raw=%llu table=%llu covered=%llu unique=%llu duplicate=%llu persistent_calls=%llu append_ns=%llu",
  budget.rows,owner89::U(job.request),owner89::U(job.job),owner89::U(job.draw),(long long)job.simulation,owner89::U(identity.lease),owner89::U(reinterpret_cast<uintptr_t>(lease)),owner89::U(reinterpret_cast<uintptr_t>(context)),owner89::U(submit),owner89::U(runtimeIndex),route,unsigned(frame.orderedGameFrame),unsigned(persistent),unsigned(InitialRequestGraphPin89()),unsigned(exact),
  owner89::U(frame.allocationRequests148),owner89::U(frame.requestedAllocations.count),owner89::U(frame.retained.count),unsigned(frame.requestsPublished),unsigned(frame.graphPublished),unsigned(frame.requestedAllocations==frame.slot->residentAllocations),owner89::U(p.raw),owner89::U(p.table),owner89::U(p.covered),owner89::U(p.unique),owner89::U(p.duplicate),owner89::U(p.persistent),owner89::U(p.appendNS));}catch(...){++budget.failed;}
}
}
