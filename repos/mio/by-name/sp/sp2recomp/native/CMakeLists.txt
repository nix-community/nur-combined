cmake_minimum_required(VERSION 3.25)
project(sp2recomp-native LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

set(SP2_SOURCE_ROOT "" CACHE PATH "Extracted upstream source")
set(SP2_GEN_DIR "" CACHE PATH "Generated main/sdk sources")
set(SP2_VULKAN_INCLUDE "" CACHE PATH "Vulkan headers")
set(SP2_DARWIN_COMPAT "" CACHE FILEPATH "Darwin compatibility source")
set(SP2_MACOS_SENSOR_LIB "" CACHE FILEPATH "Optional MacBook motion sensor static library")
set(SP2_FFX_ROOT "" CACHE PATH "FidelityFX SDK root (sdk directory)")

if(APPLE)
  set(SP2_PLATFORM_FILE "${SP2_SOURCE_ROOT}/runtime/src/platform_mac.cpp")
else()
  set(SP2_PLATFORM_FILE "${SP2_SOURCE_ROOT}/runtime/src/platform_linux.cpp")
endif()
if(NOT EXISTS "${SP2_PLATFORM_FILE}")
  message(FATAL_ERROR "SP2_SOURCE_ROOT does not contain the upstream runtime host layer")
endif()
if(NOT EXISTS "${SP2_GEN_DIR}/main" OR NOT EXISTS "${SP2_GEN_DIR}/sdk")
  message(FATAL_ERROR "SP2_GEN_DIR does not contain generated main/sdk sources")
endif()

find_package(SDL3 CONFIG REQUIRED)
find_package(Threads REQUIRED)

foreach(module main sdk)
  file(GLOB module_sources CONFIGURE_DEPENDS "${SP2_GEN_DIR}/${module}/*.cpp")
  add_library(game_${module} STATIC ${module_sources})
  target_include_directories(game_${module} PRIVATE
    "${SP2_SOURCE_ROOT}/runtime/include"
    "${SP2_SOURCE_ROOT}/runtime/src"
    "${SP2_GEN_DIR}/${module}"
  )
  target_compile_options(game_${module} PRIVATE -O1 -w -fvisibility=hidden)
endforeach()

set(SP2_COMPAT_SOURCES "")
if(APPLE)
  # macOS-only stubs for the Windows diagnostic hooks (darwin-compat.cpp); Linux defines them in its host layer.
  set(SP2_COMPAT_SOURCES "${SP2_DARWIN_COMPAT}")
  if(NOT EXISTS "${SP2_MACOS_SENSOR_LIB}")
    message(FATAL_ERROR "SP2_MACOS_SENSOR_LIB must point to the MacBook sensor bridge library")
  endif()
endif()

file(GLOB_RECURSE runtime_sources CONFIGURE_DEPENDS "${SP2_SOURCE_ROOT}/runtime/src/*.cpp")
list(FILTER runtime_sources EXCLUDE REGEX "/platform_win\\.cpp$")
list(FILTER runtime_sources EXCLUDE REGEX "/platform_win_crt\\.cpp$")
list(FILTER runtime_sources EXCLUDE REGEX "/platform_android[^/]*\\.cpp$")
list(FILTER runtime_sources EXCLUDE REGEX "/memguard_win\\.cpp$")
list(FILTER runtime_sources EXCLUDE REGEX "/memguard_android\\.cpp$")
list(FILTER runtime_sources EXCLUDE REGEX "/profile_win\\.cpp$")
list(FILTER runtime_sources EXCLUDE REGEX "/census_win\\.cpp$")
list(FILTER runtime_sources EXCLUDE REGEX "/hle_os\\.cpp$")

# Exactly one host layer: the macOS one carries Metal/Mach APIs, the Linux one a Vulkan surface and POSIX faults.
if(APPLE)
  list(FILTER runtime_sources EXCLUDE REGEX "/platform_linux\\.cpp$")
else()
  list(FILTER runtime_sources EXCLUDE REGEX "/platform_mac\\.cpp$")
  # Linux implements start_memory_guard() itself (no Mach task_info here).
  list(FILTER runtime_sources EXCLUDE REGEX "/memguard_mac\\.cpp$")
endif()

# Optional FidelityFX SDK (frame generation) support. When SP2_FFX_ROOT is set, compile the SDK host
# sources into a static library and link it; otherwise frame generation is unavailable at runtime.
set(SP2_FFX_LIBRARY "")
if(NOT SP2_FFX_ROOT STREQUAL "")
  set(FFX_SOURCES
    "${SP2_FFX_ROOT}/src/shared/ffx_assert.cpp"
    "${SP2_FFX_ROOT}/src/shared/ffx_message.cpp"
    "${SP2_FFX_ROOT}/src/shared/ffx_object_management.cpp"
    "${SP2_FFX_ROOT}/src/shared/ffx_breadcrumbs_list.cpp"
    "${SP2_FFX_ROOT}/src/components/fsr3upscaler/ffx_fsr3upscaler.cpp"
    "${SP2_FFX_ROOT}/src/components/opticalflow/ffx_opticalflow.cpp"
    "${SP2_FFX_ROOT}/src/components/frameinterpolation/ffx_frameinterpolation.cpp"
    "${SP2_FFX_ROOT}/src/components/fsr3/ffx_fsr3.cpp"
    "${SP2_FFX_ROOT}/src/backends/vk/ffx_vk.cpp"
    "${CMAKE_CURRENT_LIST_DIR}/ffx_shader_blobs_stub.cpp"
  )
  add_library(sp2ffx STATIC ${FFX_SOURCES})
  set_target_properties(sp2ffx PROPERTIES CXX_STANDARD 17 CXX_STANDARD_REQUIRED YES CXX_EXTENSIONS NO)
  target_compile_definitions(sp2ffx PRIVATE FFX_FSR3UPSCALER=1 FFX_FI=1 FFX_OF=1)
  target_include_directories(sp2ffx PUBLIC
    "${SP2_FFX_ROOT}/include"
    "${SP2_FFX_ROOT}/src/shared"
    "${SP2_FFX_ROOT}/src/components"
    "${SP2_FFX_ROOT}/src/backends/shared"
    "${SP2_VULKAN_INCLUDE}"
  )
  target_compile_options(sp2ffx PRIVATE -include "${CMAKE_CURRENT_LIST_DIR}/ffx_compat.h")
  target_compile_options(sp2ffx PRIVATE -O1 -w)
  set(SP2_FFX_LIBRARY sp2ffx)
endif()

add_executable(sp2recomp
  ${runtime_sources}
  ${SP2_COMPAT_SOURCES}
)
if(APPLE)
  target_sources(sp2recomp PRIVATE "${CMAKE_CURRENT_LIST_DIR}/macbook_gyro.cpp")
endif()
target_include_directories(sp2recomp PRIVATE
  "${SP2_SOURCE_ROOT}/runtime/include"
  "${SP2_SOURCE_ROOT}/runtime/src"
  "${SP2_GEN_DIR}/main"
  "${SP2_GEN_DIR}/sdk"
  "${SP2_VULKAN_INCLUDE}"
)
if(NOT SP2_FFX_ROOT STREQUAL "")
  target_include_directories(sp2recomp PRIVATE "${SP2_FFX_ROOT}/include")
endif()
target_compile_options(sp2recomp PRIVATE -O1 -w -fvisibility=hidden)
target_link_libraries(sp2recomp PRIVATE game_main game_sdk SDL3::SDL3 Threads::Threads ${CMAKE_DL_LIBS} ${SP2_FFX_LIBRARY})
if(APPLE)
  target_link_libraries(sp2recomp PRIVATE
    "${SP2_MACOS_SENSOR_LIB}"
    "-framework CoreFoundation"
    "-framework IOKit"
  )
endif()
