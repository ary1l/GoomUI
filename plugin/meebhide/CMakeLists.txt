# meebhide: Ashita v4 plugin (32-bit). Build (Developer PowerShell, or any shell with CMake + MSVC):
#   cmake -S . -B build -A Win32 -DASHITA_SDK=<path to Ashita-v4beta>/plugins/sdk
#   cmake --build build --config Release
# Output: build/Release/meebhide.dll -> copy into Ashita's plugins/ folder.
cmake_minimum_required(VERSION 3.20)
project(meebhide CXX)

# Ashita's SDK (ErrorHandling.h) installs an SEH translator: it needs /EHa, not CMake's default /EHsc.
string(REPLACE "/EHsc" "/EHa" CMAKE_CXX_FLAGS "${CMAKE_CXX_FLAGS}")

set(ASHITA_SDK "" CACHE PATH "Ashita v4 plugin SDK folder (Ashita-v4beta/plugins/sdk)")
if(NOT EXISTS "${ASHITA_SDK}/Ashita.h")
    message(FATAL_ERROR "ASHITA_SDK must point at the folder holding Ashita.h (Ashita-v4beta/plugins/sdk)")
endif()
if(NOT CMAKE_SIZEOF_VOID_P EQUAL 4)
    message(FATAL_ERROR "meebhide must be 32-bit: configure with -A Win32")
endif()

add_library(meebhide SHARED meebhide.cpp meebhide.def)
target_include_directories(meebhide PRIVATE "${ASHITA_SDK}")
target_compile_features(meebhide PRIVATE cxx_std_20)
target_compile_definitions(meebhide PRIVATE _CRT_SECURE_NO_WARNINGS)
target_link_libraries(meebhide PRIVATE psapi)
if(MSVC)
    target_compile_options(meebhide PRIVATE /W4 /permissive- /utf-8)
    set_property(TARGET meebhide PROPERTY MSVC_RUNTIME_LIBRARY "MultiThreaded")   # static CRT: no VC++ redist needed
endif()
