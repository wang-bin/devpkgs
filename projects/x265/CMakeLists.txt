cmake_minimum_required(VERSION 3.15)
get_property(x265_multi_config GLOBAL PROPERTY GENERATOR_IS_MULTI_CONFIG)
if(x265_multi_config)
  message(FATAL_ERROR "BUILD_X265 requires a single-config generator such as Ninja")
endif()

set(x265_source "${SRC_DIR}/source")
set(x265_build "${CMAKE_CURRENT_BINARY_DIR}/build")
include(patches.cmake)

set(CMAKE_INTERPROCEDURAL_OPTIMIZATION ${WITH_LTO_STATIC})
set(CMAKE_C_VISIBILITY_PRESET default)
set(CMAKE_CXX_VISIBILITY_PRESET default)
set(CMAKE_VISIBILITY_INLINES_HIDDEN OFF)
set(ENABLE_MULTILIB ON)
set(ENABLE_SHARED OFF)
set(ENABLE_CLI OFF)
set(ENABLE_PIC ON)
set(ENABLE_ASSEMBLY ON)
set(ENABLE_HDR10_PLUS ON)
# x265 configures its public header twice. Keep both passes identical.
set(ENABLE_ALPHA 1)
set(ENABLE_MULTIVIEW 1)
set(ENABLE_SCC_EXT 1)
set(CMAKE_POLICY_DEFAULT_CMP0091 NEW)
set(CMAKE_POLICY_DEFAULT_CMP0077 NEW)
if(MSVC)
  set(x265_archive x265-static.lib)
  set(x265_link -lx265-static)
  if(CMAKE_SYSTEM_PROCESSOR MATCHES "^[xX]64$" AND CMAKE_CXX_COMPILER_ARCHITECTURE_ID MATCHES "^(x64|X64|AMD64|amd64|x86_64)$")
    set(CMAKE_SYSTEM_PROCESSOR AMD64)
  endif()
  get_directory_property(definitions COMPILE_DEFINITIONS)
  list(FILTER definitions EXCLUDE REGEX "^_WIN32_WINNT(=|$)")
  set_property(DIRECTORY PROPERTY COMPILE_DEFINITIONS "${definitions}")
else()
  set(x265_archive libx265.a)
  set(x265_link -lx265)
endif()

# The Linux toolchain may run before CMAKE_CROSSCOMPILING is set on
# reconfigure. Preserve the selected target headers even in that case.
if(CMAKE_SYSTEM_NAME STREQUAL "Linux" AND CMAKE_CROSSCOMPILING AND
   USE_TARGET_LIBCXX AND (USE_LIBCXX OR USE_LIBCXX_STATIC))
  add_compile_options("$<$<COMPILE_LANGUAGE:CXX>:-nostdinc++;-I=/usr/include/c++/v1>")
endif()

# The 8-bit targets inherit directory properties directly. Replay those
# properties in the upstream standalone 10/12-bit CMake processes.
get_directory_property(options COMPILE_OPTIONS)
get_directory_property(definitions COMPILE_DEFINITIONS)
set(settings "set_property(DIRECTORY PROPERTY COMPILE_OPTIONS [==[${options}]==])\n")
string(APPEND settings "set_property(DIRECTORY PROPERTY COMPILE_DEFINITIONS [==[${definitions}]==])\n")
if(MSVC)
  # The clang-cl toolchain resets cached flags during project().
  string(APPEND settings "set(CMAKE_CXX_FLAGS [==[${CMAKE_CXX_FLAGS}]==])\n")
  string(APPEND settings "set(CMAKE_C_FLAGS [==[${CMAKE_C_FLAGS}]==])\n")
endif()
set(cache "")
set(x265_inputs CMAKE_INTERPROCEDURAL_OPTIMIZATION CMAKE_POLICY_DEFAULT_CMP0091
  CMAKE_C_COMPILER_LAUNCHER CMAKE_CXX_COMPILER_LAUNCHER CMAKE_SYSROOT CMAKE_SYSROOT_COMPILE
  CMAKE_OSX_SYSROOT CMAKE_OSX_DEPLOYMENT_TARGET CMAKE_SYSTEM_PROCESSOR
  CMAKE_C_VISIBILITY_PRESET CMAKE_CXX_VISIBILITY_PRESET CMAKE_VISIBILITY_INLINES_HIDDEN
  LINUX_SYSROOT USE_LIBCXX USE_TARGET_LIBCXX USE_LIBCXX_STATIC USE_CXXABI
  USE_COMPILER_RT USE_STDCXX USE_CRT LINUX_FLAGS MSVC_DIR WINSDK_DIR WINSDK_VER
  WINSDK_VFS_OVERLAY_PATH WINSDK_LIB_SYMLINKS_DIR)
if(ANDROID)
  foreach(lang IN ITEMS C CXX)
    get_property(flags CACHE CMAKE_${lang}_FLAGS PROPERTY VALUE)
    string(APPEND cache "set(CMAKE_${lang}_FLAGS [==[${flags}]==] CACHE STRING \"\" FORCE)\n")
  endforeach()
endif()
if(NOT DEFINED CMAKE_MSVC_RUNTIME_LIBRARY)
  string(APPEND cache "unset(CMAKE_MSVC_RUNTIME_LIBRARY CACHE)\n")
endif()
foreach(key IN LISTS x265_inputs)
  if(DEFINED ${key})
    string(APPEND cache "set(${key} [==[${${key}}]==] CACHE STRING \"\" FORCE)\n")
  endif()
endforeach()
set(settings_file "${CMAKE_CURRENT_BINARY_DIR}/settings.cmake")
set(cache_file "${CMAKE_CURRENT_BINARY_DIR}/cache.cmake")
string(APPEND cache "set(CMAKE_PROJECT_INCLUDE [==[${settings_file}]==] CACHE FILEPATH \"\" FORCE)\n")
foreach(name IN ITEMS settings cache)
  file(WRITE "${${name}_file}.in" "${${name}}")
  configure_file("${${name}_file}.in" "${${name}_file}" COPYONLY)
endforeach()
string(SHA256 hash "${cache}\n${settings}")
set(MULTILIB_CMAKE_ARGS "-C \"${cache_file}\" -DX265_SETTINGS_HASH=${hash}")
set(MULTILIB_ARCHIVER "")
if(MSVC AND CMAKE_CXX_COMPILER_ID STREQUAL "Clang" AND CMAKE_AR MATCHES "llvm-lib(\\.exe)?$")
  get_filename_component(x265_llvm_dir "${CMAKE_AR}" DIRECTORY)
  find_program(x265_llvm_ar NAMES llvm-ar HINTS "${x265_llvm_dir}" NO_DEFAULT_PATH)
  if(NOT x265_llvm_ar)
    message(FATAL_ERROR "x265 requires llvm-ar alongside llvm-lib")
  endif()
  set(MULTILIB_ARCHIVER "${x265_llvm_ar}")
elseif(CMAKE_SYSTEM_NAME STREQUAL "Linux" AND WITH_LTO_STATIC)
  if(CMAKE_CXX_COMPILER_AR)
    set(MULTILIB_ARCHIVER "${CMAKE_CXX_COMPILER_AR}")
  else()
    set(MULTILIB_ARCHIVER "${CMAKE_AR}")
  endif()
endif()

add_subdirectory("${x265_source}" "${x265_build}" EXCLUDE_FROM_ALL)
set(x265_pc "${x265_build}/pkgconfig/x265.pc")
add_custom_target(x265 ALL
  COMMAND "${CMAKE_COMMAND}" "-DX265_SOURCE=${x265_source}" "-DX265_BUILD=${x265_build}"
          "-DX265_LINK=${x265_link}" "-DX265_SYSTEM=${CMAKE_SYSTEM_NAME}"
          -P "${CMAKE_CURRENT_SOURCE_DIR}/pkgconfig.cmake"
  BYPRODUCTS "${x265_pc}"
  VERBATIM)
add_dependencies(x265 x265-multilib-merged)
install(FILES "${x265_build}/${x265_archive}" DESTINATION lib)
install(FILES "${x265_source}/x265.h" "${x265_build}/x265_config.h" DESTINATION include)
install(FILES "${x265_pc}" DESTINATION lib/pkgconfig)
