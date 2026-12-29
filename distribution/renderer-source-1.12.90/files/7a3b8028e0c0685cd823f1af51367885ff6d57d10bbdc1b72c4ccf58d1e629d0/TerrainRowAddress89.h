/* Private exact immutable row ownership predicate; no retained strong source. */
#pragma once
#include <cstdint>
#include <memory>
namespace rendering::terrainrowaddress89 {
template<class Row> bool SameValidated(const std::weak_ptr<const Row>& proof,uintptr_t validatedAddress,const std::shared_ptr<const Row>& row)noexcept{
 return row.get()&&row.use_count()>0&&validatedAddress&&!proof.owner_before(row)&&!row.owner_before(proof)&&reinterpret_cast<uintptr_t>(row.get())==validatedAddress;
}
}
