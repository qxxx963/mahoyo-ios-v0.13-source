#pragma once
#include <array>
#include <cstdint>
namespace mahoyo::vm::jit {
// Fixed, reviewed AArch64 leaf instructions: uint32_t f(uint32_t a,uint32_t b).
// No game bytes are ever copied into executable memory.
struct Kernel {uint32_t opcode, instruction;};
inline constexpr std::array<Kernel,8> kernels{{
 {0x20,0x0b010000}, // add w0,w0,w1
 {0x21,0x4b010000}, // sub
 {0x22,0x1b017c00}, // mul
 {0x25,0x0a010000}, // and
 {0x26,0x2a010000}, // orr
 {0x27,0x4a010000}, // eor
 {0x29,0x1ac12000}, // lslv
 {0x2a,0x1ac12400}  // lsrv
}};
inline constexpr uint32_t retInstruction=0xd65f03c0;
// Explicit opt-in only, on the VM's calling thread. False leaves interpreter active.
bool enable();
const char* status();
bool evaluate(uint32_t op,uint32_t a,uint32_t b,uint32_t& result);
}
