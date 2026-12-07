# Decoder only; the interpreter never executes x86 machine code on the host.
include(FetchContent)
set(CAPSTONE_BUILD_MACOS_THIN ON CACHE BOOL "Keep selected target architecture" FORCE)
set(CAPSTONE_ARCHITECTURE_DEFAULT OFF CACHE BOOL "Only x86 decoder" FORCE)
set(CAPSTONE_X86_SUPPORT ON CACHE BOOL "x86 decoder" FORCE)
set(CAPSTONE_BUILD_TESTS OFF CACHE BOOL "No upstream tests" FORCE)
set(CAPSTONE_BUILD_CSTOOL OFF CACHE BOOL "No disassembly CLI" FORCE)
set(CAPSTONE_BUILD_CSTEST OFF CACHE BOOL "No disassembly CLI" FORCE)
set(CAPSTONE_INSTALL OFF CACHE BOOL "No system installation" FORCE)
set(BUILD_SHARED_LIBS OFF CACHE BOOL "Static dependencies" FORCE)
FetchContent_Declare(woh_capstone
 GIT_REPOSITORY https://github.com/capstone-engine/capstone.git
 GIT_TAG 5cca00533dadfe53181f1de3525f859769f69b65
 GIT_PROGRESS TRUE)
FetchContent_MakeAvailable(woh_capstone)
