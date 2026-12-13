cmake_minimum_required(VERSION 3.22)
set(CMAKE_OSX_DEPLOYMENT_TARGET "18.0" CACHE STRING "Minimum iOS version" FORCE)
project(MahoyoIOS LANGUAGES C CXX OBJCXX)
if(NOT CMAKE_SYSTEM_NAME STREQUAL "iOS")
  message(FATAL_ERROR "Use the iOS SDK with -DCMAKE_SYSTEM_NAME=iOS")
endif()
set(WOH_UPSTREAM "${CMAKE_CURRENT_SOURCE_DIR}/.." CACHE PATH "Path to original source tree")
if(NOT EXISTS "${WOH_UPSTREAM}/runtime/runtime_api.h")
  message(FATAL_ERROR "Original source not found; set WOH_UPSTREAM to its root")
endif()
set(BUILD_TESTING OFF CACHE BOOL "Disable host-only tests" FORCE)
add_subdirectory("${WOH_UPSTREAM}/runtime" "${CMAKE_BINARY_DIR}/runtime")
include(VorbisDependencies.cmake)
include(CapstoneDependency.cmake)
configure_file("${woh_capstone_SOURCE_DIR}/LICENSE.TXT" "${CMAKE_CURRENT_BINARY_DIR}/capstone-LICENSE.txt" COPYONLY)
configure_file("${woh_capstone_SOURCE_DIR}/LICENSE_LLVM.TXT" "${CMAKE_CURRENT_BINARY_DIR}/capstone-LLVM-LICENSE.txt" COPYONLY)
configure_file("${WOH_OGG_LICENSE}" "${CMAKE_CURRENT_BINARY_DIR}/libogg-LICENSE.txt" COPYONLY)
configure_file("${WOH_VORBIS_LICENSE}" "${CMAKE_CURRENT_BINARY_DIR}/libvorbis-LICENSE.txt" COPYONLY)
set(codec_licenses "${WOH_UPSTREAM}/licenses/knife-MPL-2.0.txt" "${CMAKE_CURRENT_BINARY_DIR}/capstone-LICENSE.txt" "${CMAKE_CURRENT_BINARY_DIR}/capstone-LLVM-LICENSE.txt" "${CMAKE_CURRENT_BINARY_DIR}/libogg-LICENSE.txt" "${CMAKE_CURRENT_BINARY_DIR}/libvorbis-LICENSE.txt")
set_source_files_properties(${codec_licenses} PROPERTIES MACOSX_PACKAGE_LOCATION Resources)
# Compile the Metal library at build time; no runtime shader source compiler.
if(CMAKE_OSX_SYSROOT MATCHES "[Ss]imulator")
  set(WOH_METAL_SDK iphonesimulator)
  set(WOH_METAL_MIN_FLAG -mios-simulator-version-min=18.0)
else()
  set(WOH_METAL_SDK iphoneos)
  set(WOH_METAL_MIN_FLAG -mios-version-min=18.0)
endif()
set(WOH_METALLIB "${CMAKE_CURRENT_BINARY_DIR}/SceneShaders.metallib")
# Try the original particle renderer if the optional Metal shader fails.
option(WOH_DISABLE_PARTICLE_SHADER "Build only the original particle renderer" OFF)
option(WOH_DISABLE_TILE_BLEND "Build without framebuffer fetch" OFF)
option(WOH_DISABLE_SPECIALIZED_TILE_SHADER "Build with Build 450 generic tile shader" OFF)
option(WOH_DISABLE_MATERIAL_SHADER "Build with Build 451 material sampling" OFF)
file(CONFIGURE OUTPUT "${CMAKE_CURRENT_BINARY_DIR}/metal-options.txt" CONTENT "legacy=@WOH_DISABLE_PARTICLE_SHADER@\ntile_disabled=@WOH_DISABLE_TILE_BLEND@\nspecialized_disabled=@WOH_DISABLE_SPECIALIZED_TILE_SHADER@\nmaterial_disabled=@WOH_DISABLE_MATERIAL_SHADER@\n" @ONLY)
add_custom_command(OUTPUT "${WOH_METALLIB}"
  COMMAND "${CMAKE_COMMAND}" "-DSDK=${WOH_METAL_SDK}" "-DMIN_FLAG=${WOH_METAL_MIN_FLAG}"
    "-DSOURCE=${CMAKE_CURRENT_SOURCE_DIR}/SceneShaders.metal"
    "-DAIR=${CMAKE_CURRENT_BINARY_DIR}/SceneShaders.air" "-DLIBRARY=${WOH_METALLIB}"
    "-DFORCE_LEGACY=${WOH_DISABLE_PARTICLE_SHADER}" "-DFORCE_NO_TILE=${WOH_DISABLE_TILE_BLEND}" "-DFORCE_GENERIC_TILE=${WOH_DISABLE_SPECIALIZED_TILE_SHADER}" "-DFORCE_NO_MATERIAL=${WOH_DISABLE_MATERIAL_SHADER}"
    -P "${CMAKE_CURRENT_SOURCE_DIR}/CompileMetal.cmake"
  DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/SceneShaders.metal" "${CMAKE_CURRENT_SOURCE_DIR}/RenderMath.h" "${CMAKE_CURRENT_SOURCE_DIR}/AdvancedRenderMath.h" "${CMAKE_CURRENT_SOURCE_DIR}/WindowRenderMath.h" "${CMAKE_CURRENT_SOURCE_DIR}/CompileMetal.cmake" "${CMAKE_CURRENT_BINARY_DIR}/metal-options.txt"
  BYPRODUCTS "${CMAKE_CURRENT_BINARY_DIR}/SceneShaders.air"
  VERBATIM)
add_custom_target(woh_metal_shaders DEPENDS "${WOH_METALLIB}")
set_source_files_properties("${WOH_METALLIB}" PROPERTIES GENERATED TRUE MACOSX_PACKAGE_LOCATION Resources)
set(WOH_SOURCE_PROFILE "${WOH_UPSTREAM}/data/steam11-source-profile.json")
set_source_files_properties("${WOH_SOURCE_PROFILE}" PROPERTIES MACOSX_PACKAGE_LOCATION Resources)
set(WOH_APP_ASSETS "${CMAKE_CURRENT_SOURCE_DIR}/Assets.xcassets")
set_source_files_properties("${WOH_APP_ASSETS}" PROPERTIES MACOSX_PACKAGE_LOCATION Resources XCODE_EXPLICIT_FILE_TYPE folder.assetcatalog)
add_executable(MahoyoIOS MACOSX_BUNDLE main.mm PCChoiceView.mm GameOverlay.mm SettingsPanel.mm ExtraPanel.mm RuntimeSession.mm Importer.mm RawInstaller.mm RawAssets.cpp SteamPe.cpp SteamAccessors.cpp SteamMetadata.cpp SteamMessages.cpp SceneView.mm NativeTextRenderer.mm MediaSession.mm PackedAssets.cpp HwRange.cpp VorbisStream.cpp VorbisPlayer.mm ${codec_licenses} "${WOH_METALLIB}" "${WOH_SOURCE_PROFILE}" "${WOH_APP_ASSETS}")
add_dependencies(MahoyoIOS woh_metal_shaders)
target_compile_features(MahoyoIOS PRIVATE cxx_std_17)
option(WOH_DISABLE_LAYERED_CACHE "Disable Build 450 layered scene and window caches" OFF)
if(WOH_DISABLE_LAYERED_CACHE)
  target_compile_definitions(MahoyoIOS PRIVATE WOH_DISABLE_LAYERED_CACHE=1)
endif()
target_include_directories(MahoyoIOS PRIVATE "${WOH_UPSTREAM}/runtime")
target_link_libraries(MahoyoIOS PRIVATE woh_runtime woh_vorbis_decoder capstone::capstone "-framework UIKit" "-framework Foundation" "-framework UniformTypeIdentifiers" "-framework CoreGraphics" "-framework ImageIO" "-framework CoreText" "-framework QuartzCore" "-framework AVFoundation" "-framework CoreMedia" "-framework Metal" "-framework MetalKit")
set_target_properties(MahoyoIOS PROPERTIES
  MACOSX_BUNDLE_INFO_PLIST "${CMAKE_CURRENT_SOURCE_DIR}/Info.plist"
  XCODE_ATTRIBUTE_PRODUCT_BUNDLE_IDENTIFIER "org.mahoyo.port.ios.experimental"
  MACOSX_BUNDLE_BUNDLE_VERSION "456"
  MACOSX_BUNDLE_SHORT_VERSION_STRING "0.33"
  XCODE_ATTRIBUTE_GENERATE_INFOPLIST_FILE NO
  XCODE_ATTRIBUTE_CURRENT_PROJECT_VERSION "456"
  XCODE_ATTRIBUTE_MARKETING_VERSION "0.33"
  XCODE_ATTRIBUTE_ASSETCATALOG_COMPILER_APPICON_NAME AppIcon
  XCODE_ATTRIBUTE_TARGETED_DEVICE_FAMILY "1,2"
  XCODE_ATTRIBUTE_CLANG_ENABLE_OBJC_ARC YES
  XCODE_ATTRIBUTE_CODE_SIGNING_ALLOWED NO
  XCODE_ATTRIBUTE_CODE_SIGNING_REQUIRED NO
  XCODE_ATTRIBUTE_ENABLE_BITCODE NO
  XCODE_ATTRIBUTE_CLANG_CXX_LANGUAGE_STANDARD "c++17"
  XCODE_ATTRIBUTE_IPHONEOS_DEPLOYMENT_TARGET "18.0")

# Opt-in only: the signing team and provisioning profile must authorize this key.
# The existing unsigned IPA workflow remains unchanged.
option(WOH_INCREASED_MEMORY_LIMIT "Request Apple's Increased Memory Limit signing entitlement" OFF)
if(WOH_INCREASED_MEMORY_LIMIT)
  set_target_properties(MahoyoIOS PROPERTIES
    XCODE_ATTRIBUTE_CODE_SIGN_ENTITLEMENTS "${CMAKE_CURRENT_SOURCE_DIR}/IncreasedMemoryLimit.entitlements")
endif()
