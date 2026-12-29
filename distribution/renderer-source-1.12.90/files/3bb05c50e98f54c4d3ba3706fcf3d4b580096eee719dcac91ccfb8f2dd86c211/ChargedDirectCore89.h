/* Private exact admission for existing charged direct visual decal storage.
 * No allocation, budget change, owner creation, retirement or GPU policy. */
#pragma once
#include "DriverBank89.h"
#include "DecalCapacityChecked89.h"
#include "DecalDriver89.h"
#include <atomic>
#include <cstddef>
#include <cstdint>
#include <cstdlib>
#include <memory>
namespace rendering::metal4::chargeddirect89 {
inline constexpr size_t MiB=1024u*1024u,RowBytes=sizeof(decaldriver89::Row);
static_assert(RowBytes==192);
inline bool Product() noexcept {static const bool b=decalcapacity89::ExactlyOne(std::getenv("BAR_LOCAL_GROUND_DECAL_CHARGED_DIRECT89"));return b;}
inline bool QA() noexcept {static const bool b=decalcapacity89::ExactlyOne(std::getenv("BAR_QA_GROUND_DECAL_CHARGED_DIRECT89"));return b;}
// Existing large adaptive R8 subdomain, not a new count/capacity threshold.
// Existing 2 MiB bucket arithmetic is retained as an admission restriction.
constexpr bool MediumAdaptive(bool r8,bool adaptive,size_t n,size_t maxLength) noexcept {
 return r8&&adaptive&&n>8*MiB&&n<=64*MiB&&n%RowBytes==0&&
  decalcapacity89::Representable(n/RowBytes,RowBytes)&&decalcapacity89::RoundedFits(n,2*MiB,maxLength);
}
// The original charged bank owns this capacity and has an actual ticket. This
// does not create a charge/ticket or authorize old storage reuse; stock
// DriverBank::Reusable still gates each physical retired-slot overwrite.
inline bool Charged(const std::shared_ptr<driverbank89::Charge>& charge,const std::shared_ptr<driverbank89::Ticket>& ticket,size_t logical,size_t physical) noexcept {
 return charge&&ticket&&logical&&physical>=logical&&charge->n==physical&&
  ticket->serial&&ticket->uses&&
  (ticket->uses==1?(ticket->oldIssued==0&&ticket->oldDone==0):(ticket->oldIssued&&ticket->oldIssued==ticket->oldDone));
}
// Exact source/buffer identities copied as scalars only, no additional owner.
// Original ObjC/lease checks continue to run; the checked fields are actual
// objects/values already resolved at the existing DriverBuffer89 call.
struct BindingIdentity {
 uintptr_t source=0,owner=0,checkedOwner=0,block=0,checkedBlock=0,epoch=0,currentEpoch=0,device=0,bufferDevice=0,context=0,currentContext=0,buffer=0,checkedBuffer=0,raw=0,contents=0;
 uint64_t revision=0;size_t rows=0,logical=0,physical=0;
};
inline bool Bound(const BindingIdentity& x,const std::shared_ptr<driverbank89::Charge>& charge,const std::shared_ptr<driverbank89::Ticket>& ticket) noexcept {
 return x.source&&x.owner&&x.owner==x.checkedOwner&&x.block&&x.block==x.checkedBlock&&x.epoch&&x.epoch==x.currentEpoch&&
  x.device&&x.device==x.bufferDevice&&x.context&&x.context==x.currentContext&&x.buffer&&x.buffer==x.checkedBuffer&&x.raw&&x.raw==x.contents&&
  x.revision&&x.rows&&decalcapacity89::Representable(x.rows,RowBytes)&&x.logical==x.rows*RowBytes&&Charged(charge,ticket,x.logical,x.physical);
}
// QA-only scalar receipt of actual broker decisions. Capture resets before
// original Make; broker fills from the existing actual variables. No owner.
struct BrokerFacts {
 uint64_t medium=0,pressure=0,working_set=0,allocated=0,device_max=0,budget=0,limit=0,certified=0,requested=0,want=0,charge_before=0,charge_after=0,route=0,physical=0,serial=0,uses=0,old_issued=0,old_done=0,slot=0,medium_no_uncharged=0;
};
inline thread_local BrokerFacts brokerFacts{};
inline std::atomic<uint64_t> oracleRevision{0};
} // namespace rendering::metal4::chargeddirect89
