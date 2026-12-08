cmake_minimum_required(VERSION 3.22)
project(MahoyoRuntime LANGUAGES CXX)
# Library-only entry point. The repository root owns host tests; the VM owns
# its own test. Do not copy the root CMakeLists.txt into this directory.
add_subdirectory(vm)
add_library(woh_runtime STATIC runtime_api.cpp asset_codecs.cpp save_store.cpp effects.cpp text.cpp movie.cpp global_shake.cpp layer_shake.cpp window_fade.cpp shared_state.cpp teatime.cpp wave.cpp screen_wave.cpp choices.cpp focus_line.cpp fall_note.cpp particle_overlay.cpp)
target_compile_features(woh_runtime PUBLIC cxx_std_17)
target_include_directories(woh_runtime PUBLIC ${CMAKE_CURRENT_SOURCE_DIR})
target_link_libraries(woh_runtime PUBLIC mahoyo_vm)
set_target_properties(woh_runtime PROPERTIES POSITION_INDEPENDENT_CODE ON)

if(CMAKE_CXX_COMPILER_ID MATCHES "Clang|GNU")
  set_source_files_properties(focus_line.cpp fall_note.cpp particle_overlay.cpp PROPERTIES COMPILE_OPTIONS "-ffp-contract=off")
endif()

option(WOH_SCENE_HISTORY_DIAGNOSTICS "Enable experimental volatile scene checkpoint capture and restore" OFF)
if(WOH_SCENE_HISTORY_DIAGNOSTICS)
    target_compile_definitions(woh_runtime PUBLIC WOH_SCENE_HISTORY_DIAGNOSTICS=1)
endif()
