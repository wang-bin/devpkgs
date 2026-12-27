cmake_minimum_required(VERSION 3.15) # 3.15: CMAKE_MSVC_RUNTIME_LIBRARY

project(devpkgs C CXX ASM)

option(WITH_LTO "Build with LTO" ON)
option(WITH_LTO_STATIC "Build static lib with LTO. Worse compiler compatibility" OFF)
option(BUILD_LIBASS "Build libass" ON)
option(BUILD_DAV1D "Build dav1d" ON)
option(BUILD_VALD "Build libva loader" ON)
option(BUILD_WOLFSSL "Build wolfssl" OFF)
option(BUILD_SHADERC "Build shaderc" OFF)
option(BUILD_FT "Build freetype" ON)
option(BUILD_HB "Build harfbuzz" ON) # OFF to build freetype, then ON and BUILD_HB_FT to build hb-ft
option(BUILD_HB_FT "Build harfbuzz with freetype and hb-ft.h" OFF)
option(WITH_VC_LTL "Build with VC-LTL crt for windows. Recommend to use with -DCMAKE_MSVC_RUNTIME_LIBRARY=MultiThreaded" OFF)
option(BUILD_LZ4 "Build lz4" ON)
option(BUILD_BORINGSSL "Build boringssl" OFF)
option(BUILD_CURL "Build curl" OFF) # FIXME: must build & install ssl first then turn on curl
option(BUILD_CURL_SHARED "Build shared libcurl" OFF)
option(BUILD_NGTCP2 "Build ngtcp2" OFF)
option(BUILD_NGHTTP3 "Build nghttp3" OFF)
option(BUILD_X265 "Build multilib x265" OFF)
option(BUILD_ZSTD "Build zstd" OFF)
set(VC_LTL_DIR "${CMAKE_CURRENT_SOURCE_DIR}/VC-LTL" CACHE STRING "VC-LTL dir")

set(CMAKE_C_STANDARD 11)
set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

set(CMAKE_MODULE_PATH
    ${CMAKE_SOURCE_DIR}/cmake
    ${CMAKE_SOURCE_DIR}/cmake/tools
    #${CMAKE_INSTALL_PREFIX}     # ft, hb.
    )

include(CheckIncludeFile)

include(tools)

if(POLICY CMP0077) # hardcoded option set
  cmake_policy(SET CMP0077 NEW) # won't affect sub projects
  set(CMAKE_POLICY_DEFAULT_CMP0077 NEW)
endif()
if(POLICY CMP0063) # visibility. since 3.3
  cmake_policy(SET CMP0063 NEW)
  set(CMAKE_POLICY_DEFAULT_CMP0063 NEW)
endif()
if(POLICY CMP0069) # lto
  cmake_policy(SET CMP0069 NEW)
  set(CMAKE_POLICY_DEFAULT_CMP0069 NEW)
endif()
if(POLICY CMP0091) # CMAKE_MSVC_RUNTIME_LIBRARY. since 3.15
  cmake_policy(SET CMP0091 NEW)
  set(CMAKE_POLICY_DEFAULT_CMP0091 NEW)
endif()

set(CMAKE_POSITION_INDEPENDENT_CODE ON)
set(CMAKE_C_VISIBILITY_PRESET hidden)
set(CMAKE_CXX_VISIBILITY_PRESET hidden)
set(CMAKE_VISIBILITY_INLINES_HIDDEN ON)

message("CMake: ${CMAKE_VERSION}. CMAKE_SYSTEM_PROCESSOR: ${CMAKE_SYSTEM_PROCESSOR}")

# ignore homebrew. affect find_...(). not working?
set(CMAKE_IGNORE_PREFIX_PATH /opt/homebrew /usr/local)
#set(CMAKE_FIND_USE_INSTALL_PREFIX 1) # find_...(). default will search if no CMAKE_FIND_NO_INSTALL_PREFIX
# find in install dir. otherwise install dir with sysroot prefix is searched
message("CMAKE_SYSROOT:${CMAKE_SYSROOT}. CMAKE_CROSSCOMPILING:${CMAKE_CROSSCOMPILING},CMAKE_OSX_SYSROOT:${CMAKE_OSX_SYSROOT}")
if(CMAKE_CROSSCOMPILING)
  set(CMAKE_FIND_ROOT_PATH ${CMAKE_INSTALL_PREFIX} ${CMAKE_SYSROOT} ${CMAKE_OSX_SYSROOT})
  set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
  set(CMAKE_FIND_ROOT_PATH_MODE_PACKAGE ONLY)
  set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
  set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
endif()
    # Always add debug flags
if(CMAKE_BUILD_TYPE MATCHES MinSizeRel AND WITH_DEB_INFO)
  if(MSVC)
    add_compile_options(/Zi)
    if(NOT CMAKE_CXX_SIMULATE_ID MATCHES MSVC)
      add_compile_options(/FS) # fix vc140.pdb open error
    endif()
    add_link_options(-DEBUG)
  else()
    add_compile_options(-gdwarf-5 -g1)
  endif()
endif()

if(WITH_VC_LTL AND EXISTS "${VC_LTL_DIR}")
  include("${VC_LTL_DIR}/VC-LTL helper for cmake.cmake")
  link_directories(BEFORE ${VC_LTL_Library})
endif()

include_directories(dep/include)
set(CMAKE_REQUIRED_INCLUDES ${CMAKE_SOURCE_DIR}/dep/include)

set(FT_DISABLE_BROTLI 1)
set(FT_DISABLE_PNG 1)
if((BUILD_LIBASS OR BUILD_FT) AND NOT BUILD_HB_FT)
  message("Configuring freetype...")
  set(BUILD_SHARED_LIBS 0)
  add_subdirectory(src/freetype)
  if(WINRT) # freetype change uwp detection to _WINRT_DLL which is only defined by vs projects
    target_compile_definitions(freetype PRIVATE _WINRT_DLL=1)
  endif()
endif()
set(HB_BUILD_SUBSET 0)
if(IOS OR MACCATALYST OR TVOS)
  set(HB_IOS 1)
endif()
if(BUILD_LIBASS OR BUILD_HB)
  message("Configuring harfbuzz...")
  if(BUILD_HB_FT)
    set(HB_HAVE_FREETYPE 1)
  endif()
  set(BUILD_SHARED_LIBS 0)
  add_subdirectory(src/harfbuzz)
  # In clang-23+, -Wunused-template is part of the -Wunused group. harfbuzz's hb.hh uses
  # "#pragma GCC diagnostic error -Wunused" which promotes it to an error inside the TU,
  # overriding the command-line -Wno-unused-template flag. This macro disables those
  # error-escalation pragmas so the build succeeds.
  set_property(DIRECTORY src/harfbuzz APPEND PROPERTY COMPILE_DEFINITIONS HB_NO_PRAGMA_GCC_DIAGNOSTIC_ERROR)
endif()

add_subdirectory(projects)

if(NOT CMAKE_SYSTEM_PROCESSOR MATCHES arm OR CMAKE_SYSTEM_PROCESSOR MATCHES 64) # arm64
  set(SNAPPY_BUILD_TESTS 0)
  set(SNAPPY_BUILD_BENCHMARKS 0)
  message("Configuring snappy...")
  add_subdirectory(src/snappy)
endif()

if(MSVC)
  message("Configuring zlib...")
  set(ZLIB_BUILD_SHARED 0)
  set(ZLIB_BUILD_TESTING 0)
  add_subdirectory(src/zlib)
endif()

if(WINDOWS_DESKTOP OR (CMAKE_SYSTEM_NAME STREQUAL Darwin AND NOT MACCATALYST)) # win32, macOS
  message("Configuring glfw...")
  add_subdirectory(src/glfw)
endif()

if((WINDOWS_DESKTOP OR LINUX) AND (ARCH MATCHES "[aA][mM][dD]64" OR ARCH MATCHES "[xX].*64" OR ARCH MATCHES 86))
  #message("Configuring mfx_dispatch...")
  #add_subdirectory(src/mfx_dispatch)
  # TODO: libmfx.pc
  set(BUILD_SHARED_LIBS OFF) # TODO: global option in cmake
  #if(CMAKE_CROSSCOMPILING) # onevpl tools does not support c++17, and requires rtti
    set(BUILD_DEV_ONLY ON)
  #endif()
  message("Configuring oneVPL...")
  add_subdirectory(src/oneVPL)
endif()


if(BUILD_VALD AND (LINUX OR WINDOWS_DESKTOP))
  check_include_file(va/va.h HAVE_VA_H)
  if(HAVE_VA_H)
    message("Configuring libva_loader...")
    add_subdirectory(src/libva_loader)
  endif()
endif()

if(BUILD_WOLFSSL)
  message("Configuring wolfssl...")
  #set(WOLFSSL_DEBUG yes) # ~50KB. runtime enable: wolfSSL_Debugging_ON()
  set(WOLFSSL_ALT_CERT_CHAINS yes) # required by linux desktop? ASN_NO_SIGNER_E
  set(WOLFSSL_BUILD_OUT_OF_TREE yes)
  set(WOLFSSL_FILESYSTEM yes)   # ca
  set(WOLFSSL_OPENSSLEXTRA yes) # ca
  # sni test: https://www.rmp-streaming.com/media/big-buck-bunny-360p.mp4  https://omc3i.codesandbox.io/ts/playlist.m3u8
  set(WOLFSSL_SNI yes)
  add_compile_definitions(NO_WOLFSSL_SERVER=1)
  set(BUILD_SHARED_LIBS 0)
  set(WOLFSSL_EXAMPLES no)
  set(WOLFSSL_CRYPT_TESTS no)
  set(WOLFSSL_FAST_MATH yes)
# macOS x64 build arm64: CMAKE_SYSTEM_PROCESSOR is x86_64 used CMAKE_SYSTEM_PROCESSOR by wolfssl is wrong
  add_subdirectory(src/wolfssl)
  # clang-24+: unsequenced volatile accesses in max(); wolfssl forces -Werror
  if(CMAKE_C_COMPILER_ID MATCHES "Clang")
    target_compile_options(wolfssl PRIVATE -Wno-error=unsequenced)
  endif()
endif()
if(LINUX)
  add_subdirectory(src/cppcompat)
endif()

add_subdirectory(src/libshaderc_loader)
if(BUILD_SHADERC)
  message("Configuring shaderc...")
  set(SHADERC_SKIP_TESTS 1)
  set(SHADERC_SKIP_EXAMPLES 1)
  set(SHADERC_ENABLE_SHARED_CRT 1)
  add_subdirectory(src/shaderc)
endif()

if(BUILD_ZSTD)
  message("Configuring zstd...")
  set(ZSTD_FRAMEWORK 1)
  set(ZSTD_BUILD_STATIC 1)
  set(ZSTD_BUILD_SHARED 0)
  set(ZSTD_MULTITHREAD_SUPPORT 1)
  set(ZSTD_BUILD_TESTS 0)
  add_subdirectory(src/zstd/build/cmake)
endif()

if(BUILD_LZ4)
  set(LZ4_BUNDLED_MODE OFF) # disable BUILD_SHARED_LIBS. ON: no install
  set(LZ4_BUILD_CLI OFF)
  message("Configuring lz4...")
  set(BUILD_SHARED_LIBS OFF) #enabled by LZ4_BUNDLED_MODE
  add_subdirectory(src/lz4/build/cmake)
  message("BUILD_SHARED_LIBS: ${BUILD_SHARED_LIBS}, BUILD_STATIC_LIBS: ${BUILD_STATIC_LIBS}, LZ4_BUNDLED_MODE: ${LZ4_BUNDLED_MODE}")
endif()

if(BUILD_BORINGSSL)
  message("Configuring boringssl...")
  set(BUILD_TESTING 0)
  set(CMAKE_MACOSX_BUNDLE_OLD ${CMAKE_MACOSX_BUNDLE})
  set(CMAKE_MACOSX_BUNDLE FALSE) # error: install TARGETS given no BUNDLE DESTINATION for MACOSX_BUNDLE executable target "bssl"
  set(BUILD_SHARED_LIBS 0)
  add_subdirectory(src/boringssl)
  set(CMAKE_MACOSX_BUNDLE ${CMAKE_MACOSX_BUNDLE_OLD})
endif()

if(BUILD_NGTCP2)
  message("Configuring ngtcp2...")
  set(BUILD_TESTING 0)
  set(ENABLE_OPENSSL 0)
  set(ENABLE_BORINGSSL 1)
  set(ENABLE_STATIC_LIB 1)
  set(ENABLE_SHARED_LIB 0)
  set(BORINGSSL_INCLUDE_DIR ${CMAKE_CURRENT_SOURCE_DIR}/src/boringssl/include)
  set(BORINGSSL_LIBRARIES ${CMAKE_INSTALL_PREFIX}/lib/libssl.a ${CMAKE_INSTALL_PREFIX}/lib/libcrypto.a) # FIXME:
  # $<TARGET_FILE:crypto> $<TARGET_FILE:ssl>
  add_subdirectory(src/ngtcp2)
endif()

if(BUILD_NGHTTP3)
  message("Configuring nghttp3...")
  set(ENABLE_LIB_ONLY 1)
  set(ENABLE_STATIC_LIB 1)
  set(BUILD_SHARED_LIBS 0)
  add_subdirectory(src/nghttp3)
endif()

if(BUILD_CURL)
  message("Configuring curl...")
  set(BUILD_STATIC_LIBS 1)
  set(CURL_CA_FALLBACK 0)
  set(CURL_USE_LIBPSL 0)
  set(CURL_DISABLE_SMTP 1)
  set(CURL_DISABLE_RTSP 1)
  set(CURL_DISABLE_WEBSOCKETS 0)
  set(CURL_DISABLE_MQTT 1)
  set(CURL_DISABLE_IPFS 1)
  set(CURL_DISABLE_FTP 1)
  set(CURL_DISABLE_GOPHER 1)
  set(CURL_DISABLE_IMAP 1)
  set(CURL_DISABLE_LDAP 1)
  set(CURL_DISABLE_LDAPS 1)
  set(CURL_DISABLE_POP3 1)
  set(CURL_DISABLE_TFTP 1)
  set(CURL_DISABLE_TELNET 1)
  set(CURL_DISABLE_SMB 1)
  set(USE_APPLE_SECTRUST 0)
  set(CURL_USE_LIBSSH 0)
  set(BUILD_TESTING 0)
  set(BUILD_CURL_EXE 0)
  set(USE_NGHTTP2 0)
  set(CURL_ZSTD 0)
  set(BUILD_SHARED_LIBS ${BUILD_CURL_SHARED}) # default is enabled by curl: TARGET_SUPPORTS_SHARED_LIBS
  add_subdirectory(src/curl)
  if(BUILD_SHARED_LIBS)
    set_target_properties(libcurl_shared PROPERTIES LINKER_LANGUAGE CXX)
  endif()
  message("CURL_VERSION: ${CURL_VERSION}, CURL_VERSION_MAJOR: ${CURL_VERSION_MAJOR}, CURL_VERSION_MINOR: ${CURL_VERSION_MINOR}")
  if(BUILD_SHARED_LIBS AND APPLE AND NOT CMAKE_SYSTEM_NAME STREQUAL Darwin)
  # version: copy from curl CMakeLists.txt
    file(STRINGS "src/curl/include/curl/curlver.h" _curl_version_h_contents REGEX "#define LIBCURL_VERSION( |_NUM )")
    string(REGEX MATCH "#define LIBCURL_VERSION \"[^\"]*" _curl_version ${_curl_version_h_contents})
    string(REGEX REPLACE "[^\"]+\"" "" _curl_version ${_curl_version})
    string(REGEX MATCH "#define LIBCURL_VERSION_NUM 0x[0-9a-fA-F]+" _curl_version_num ${_curl_version_h_contents})
    string(REGEX REPLACE "[^0]+0x" "" _curl_version_num ${_curl_version_num})
    unset(_curl_version_h_contents)

    string(REGEX REPLACE "([0-9]+\.[0-9]+\.[0-9]+).+" "\\1" _curl_version_sem "${_curl_version}")
    string(REGEX REPLACE "([0-9]+\.[0-9]+)\.[0-9]+.+" "\\1" _curl_version_short_sem "${_curl_version}")
    file(GLOB CURL_HEADERS "src/curl/include/curl/*.h")
    target_sources(libcurl_shared PRIVATE # FILE_SET HEADERS FILES
       ${CURL_HEADERS}) # required by framework/Headers
    set_target_properties(libcurl_shared PROPERTIES
      OUTPUT_NAME curl
      MACOSX_RPATH ON
      FRAMEWORK ON
      MACOSX_FRAMEWORK_IDENTIFIER com.mediadevkit.libcurl
      MACOSX_FRAMEWORK_BUNDLE_VERSION ${_curl_version_sem}
      MACOSX_FRAMEWORK_SHORT_VERSION_STRING ${_curl_version_short_sem}
      FRAMEWORK_VERSION A # codesign assumes framework version is A
      PUBLIC_HEADER "${CURL_HEADERS}"
    )
  endif()
endif()

# android INTERPROCEDURAL_OPTIMIZATION: cmake will force gold linker if CMAKE_ANDROID_NDK_VERSION is not set(e.g. use ndk's cmake toolchain file) or less than 22
# TODO: INTERPROCEDURAL_OPTIMIZATION is thin lto, how to enable full lto?
foreach(tgt freetype harfbuzz fribidi_shared fribidi_static ass zlib
    libzstd_shared
#    crypto ssl
    ngtcp2
    nghttp3
    libcurl_shared) # TODO: no lto for other projects(ffmpeg)
  if(TARGET ${tgt})
    set_target_properties(${tgt} PROPERTIES
        INTERPROCEDURAL_OPTIMIZATION ${WITH_LTO})
  endif()
endforeach()

foreach(tgt snappy zlibstatic glfw
    va va_win32 va-drm va-x11 vdpau
    wolfssl
    crypto ssl
    ngtcp2_static
    nghttp3_static
    libcurl_static
    libzstd_static
    )
  if(TARGET ${tgt})
  #  message("set lto ${WITH_LTO_STATIC}: ${tgt}")
    set_target_properties(${tgt} PROPERTIES
        INTERPROCEDURAL_OPTIMIZATION ${WITH_LTO_STATIC})
  endif()
endforeach()
