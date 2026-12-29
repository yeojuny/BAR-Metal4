// Exact scalar admission for one never-read ordinary graphics uniform object.
#pragma once
#include <cstddef>
namespace rendering::metal4::worlduniform512omit89 {
constexpr bool Shape(std::size_t uniforms,std::size_t pieces,std::size_t bytes)noexcept{return uniforms==2&&pieces==0&&bytes==512;}
constexpr bool Early(bool product,bool ordinary,bool capturedShadow,std::size_t uniforms,std::size_t pieces,std::size_t bytes)noexcept{
 return product&&ordinary&&capturedShadow&&Shape(uniforms,pieces,bytes);
}
constexpr bool Final(bool delayed,bool preparedShadow,bool ordinary,bool noScreenshot,std::size_t uniforms,std::size_t pieces,std::size_t bytes)noexcept{
 return delayed&&preparedShadow&&ordinary&&noScreenshot&&Shape(uniforms,pieces,bytes);
}
}
