#include "Rendering/Metal4/Metal4SensorPreviewBufferCache.h"
#include <iostream>
#include <memory>
#include <stdexcept>
#include <vector>
using rendering::metal4::SensorPreviewBufferCache;
using Strong=std::shared_ptr<int>;
using Cache=SensorPreviewBufferCache<Strong>;
static unsigned checks=0, creations=0;
static void require(bool b){++checks;if(!b)throw std::runtime_error("cache check "+std::to_string(checks));}
static Strong fresh(){return std::make_shared<int>(++creations);}
int main(){
 Cache c;
 auto owner=std::make_shared<const int>(1);
 auto a=c.Acquire(owner,fresh);const unsigned old=creations;
 for(unsigned i=0;i<2000;++i)require(c.Acquire(owner,fresh)==a);
 require(creations==old&&c.Size()==1);
 std::weak_ptr<int> gpu=a;auto leasePin=a;owner.reset();a.reset();
 std::vector<std::shared_ptr<const int>> addressSlots;
 auto forceNewOwners=[&](unsigned n){while(n--)addressSlots.push_back(std::make_shared<const int>(2));};
 forceNewOwners(64);for(const auto& o:addressSlots)(void)c.Acquire(o,fresh);
 require(c.Size()==64);
 require(!gpu.expired());leasePin.reset();require(gpu.expired());
 addressSlots.clear();
 for(unsigned k=0;k<50;++k){forceNewOwners(64);for(const auto& o:addressSlots)(void)c.Acquire(o,fresh);addressSlots.clear();}
 require(c.Size()<=65);
 int sharedAddress=4;auto r1=std::shared_ptr<const int>(&sharedAddress,[](auto*){});
 auto v1=c.Acquire(r1,fresh);r1.reset();
 auto r2=std::shared_ptr<const int>(&sharedAddress,[](auto*){});auto v2=c.Acquire(r2,fresh);
 require(v1!=v2&&c.Acquire(r2,fresh)==v2);
 // Force a deterministic full-live cache; overflow must not evict live keys.
 Cache cap;for(unsigned i=0;i<Cache::EntryLimit+1;++i)addressSlots.push_back(std::make_shared<const int>(3));
 for(unsigned i=0;i<Cache::EntryLimit;++i)(void)cap.Acquire(addressSlots[i],fresh);
 auto first=cap.Acquire(addressSlots.front(),fresh);
 auto miss=cap.Acquire(addressSlots.back(),fresh); auto missAgain=cap.Acquire(addressSlots.back(),fresh);
 require(miss!=missAgain&&cap.Size()==Cache::EntryLimit);
 require(cap.Acquire(addressSlots.front(),fresh)==first);
 cap.Clear();require(cap.Size()==0&&first!=nullptr);
 std::cout<<"PASS "<<checks<<" checks: stable owner, GPU pending owner retains expired cache payload, periodic expiration, same address reuse, full live bypass\n";
}
