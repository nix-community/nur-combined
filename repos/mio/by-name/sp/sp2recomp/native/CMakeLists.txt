cmake_minimum_required(VERSION 3.25)
project(sp2recomp-native LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

set(SP2_SOURCE_ROOT "" CACHE PATH "Extracted upstream source")
set(SP2_GEN_DIR "" CACHE PATH "Generated main/sdk sources")
set(SP2_VULKAN_INCLUDE "" CACHE PATH "Vulkan headers")
set(SP2_DARWIN_COMPAT "" CACHE FILEPATH "Darwin compatibility source")

if(NOT EXISTS "${SP2_SOURCE_ROOT}/runtime/src/platform_mac.cpp")
  message(FATAL_ERROR "SP2_SOURCE_ROOT does not contain the upstream runtime")
endif()
if(NOT EXISTS "${SP2_GEN_DIR}/main" OR NOT EXISTS "${SP2_GEN_DIR}/sdk")
  message(FATAL_ERROR "SP2_GEN_DIR does not contain generated main/sdk sources")
endif()

find_package(SDL3 CONFIG REQUIRED)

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

file(GLOB_RECURSE runtime_sources CONFIGURE_DEPENDS "${SP2_SOURCE_ROOT}/runtime/src/*.cpp")
list(FILTER runtime_sources EXCLUDE REGEX "/platform_win\\.cpp$")
list(FILTER runtime_sources EXCLUDE REGEX "/platform_win_crt\\.cpp$")
list(FILTER runtime_sources EXCLUDE REGEX "/platform_linux\\.cpp$")
list(FILTER runtime_sources EXCLUDE REGEX "/platform_android[^/]*\\.cpp$")
list(FILTER runtime_sources EXCLUDE REGEX "/memguard_win\\.cpp$")
list(FILTER runtime_sources EXCLUDE REGEX "/memguard_android\\.cpp$")
list(FILTER runtime_sources EXCLUDE REGEX "/profile_win\\.cpp$")
list(FILTER runtime_sources EXCLUDE REGEX "/census_win\\.cpp$")
list(FILTER runtime_sources EXCLUDE REGEX "/hle_os\\.cpp$")

add_executable(sp2recomp
  ${runtime_sources}
  "${SP2_DARWIN_COMPAT}"
)
target_include_directories(sp2recomp PRIVATE
  "${SP2_SOURCE_ROOT}/runtime/include"
  "${SP2_SOURCE_ROOT}/runtime/src"
  "${SP2_GEN_DIR}/main"
  "${SP2_GEN_DIR}/sdk"
  "${SP2_VULKAN_INCLUDE}"
)
target_compile_options(sp2recomp PRIVATE -O1 -w -fvisibility=hidden)
target_link_libraries(sp2recomp PRIVATE game_main game_sdk SDL3::SDL3)
