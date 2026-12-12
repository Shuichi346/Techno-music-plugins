cmake_minimum_required(VERSION 3.28)
set(CMAKE_OSX_DEPLOYMENT_TARGET "26.0" CACHE STRING "Minimum macOS version")
project(AcidCircuit VERSION 1.0.0 LANGUAGES C CXX OBJCXX)

if(NOT APPLE)
    message(FATAL_ERROR "Acid Circuit uses AppKit and AudioToolbox on macOS.")
endif()
if(NOT CMAKE_CONFIGURATION_TYPES AND NOT CMAKE_BUILD_TYPE)
    set(CMAKE_BUILD_TYPE Release CACHE STRING "Build configuration" FORCE)
endif()
set(CMAKE_CXX_STANDARD 20)
set(CMAKE_OBJCXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_VISIBILITY_PRESET hidden)
set(CMAKE_OBJCXX_VISIBILITY_PRESET hidden)
set(CMAKE_VISIBILITY_INLINES_HIDDEN ON)

include(FetchContent)
set(SMTG_ENABLE_VST3_PLUGIN_EXAMPLES OFF CACHE BOOL "")
set(SMTG_ENABLE_VST3_HOSTING_EXAMPLES OFF CACHE BOOL "")
set(SMTG_ENABLE_VSTGUI_SUPPORT OFF CACHE BOOL "")
set(SMTG_CREATE_PLUGIN_LINK OFF CACHE BOOL "")
FetchContent_Declare(vst3sdk
    GIT_REPOSITORY https://github.com/steinbergmedia/vst3sdk.git
    GIT_TAG 9fad9770f2ae8542ab1a548a68c1ad1ac690abe0 # v3.8.0_build_66
    GIT_SUBMODULES base cmake pluginterfaces public.sdk
    GIT_SUBMODULES_RECURSE OFF
    EXCLUDE_FROM_ALL
)
FetchContent_MakeAvailable(vst3sdk)
set(public_sdk "${vst3sdk_SOURCE_DIR}/public.sdk")

add_library(circuit STATIC src/Voices.cpp src/Sampler.cpp src/Sequence.cpp src/Engine.cpp src/Export.cpp)
target_include_directories(circuit PUBLIC src)
target_link_libraries(circuit PUBLIC "-framework AudioToolbox" "-framework CoreFoundation")
target_compile_options(circuit PRIVATE -Wall -Wextra -Wpedantic)

add_library(AcidCircuit MODULE
    src/Plugin.cpp src/Editor.mm
    "${public_sdk}/source/main/macmain.cpp"
    "${public_sdk}/source/vst/vstsinglecomponenteffect.cpp"
)
set_source_files_properties(src/Editor.mm PROPERTIES COMPILE_OPTIONS "-fobjc-arc")
target_link_libraries(AcidCircuit PRIVATE circuit sdk "-framework AppKit" "-framework UniformTypeIdentifiers")
target_compile_definitions(AcidCircuit PRIVATE ACID_VERSION="${PROJECT_VERSION}")
set_target_properties(AcidCircuit PROPERTIES
    BUNDLE TRUE BUNDLE_EXTENSION vst3 PREFIX ""
    MACOSX_BUNDLE_INFO_PLIST "${CMAKE_CURRENT_SOURCE_DIR}/Info.plist.in"
    XCODE_ATTRIBUTE_CODE_SIGNING_ALLOWED NO
    LINK_DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/LICENSE;${CMAKE_CURRENT_SOURCE_DIR}/Info.plist.in"
)
add_dependencies(AcidCircuit moduleinfotool validator)
set(bundle "$<TARGET_BUNDLE_DIR:AcidCircuit>")
set(resources "${bundle}/Contents/Resources")
add_custom_command(TARGET AcidCircuit POST_BUILD
    COMMAND ${CMAKE_COMMAND} -E make_directory "${resources}"
    COMMAND ${CMAKE_COMMAND} -E copy_if_different "${CMAKE_CURRENT_SOURCE_DIR}/LICENSE" "${resources}/LICENSE.txt"
    COMMAND ${CMAKE_COMMAND} -E copy_if_different "${vst3sdk_SOURCE_DIR}/LICENSE.txt" "${resources}/VST3-SDK-LICENSE.txt"
    COMMAND /usr/bin/codesign --force --sign - "${bundle}"
    COMMAND $<TARGET_FILE:moduleinfotool> -create -version ${PROJECT_VERSION}
        -path "${bundle}" -output "${resources}/moduleinfo.json"
    COMMAND /usr/bin/codesign --force --sign - "${bundle}"
    VERBATIM
)

enable_testing()
add_test(NAME signature COMMAND /usr/bin/codesign --verify --strict --verbose=2 "${bundle}")
add_test(NAME validator COMMAND $<TARGET_FILE:validator> "${bundle}")
add_executable(circuit_tests tests/Tests.cpp)
target_link_libraries(circuit_tests PRIVATE circuit)
add_test(NAME engine COMMAND circuit_tests)

add_executable(circuit_host tests/Host.mm "${public_sdk}/source/common/memorystream.cpp")
set_source_files_properties(tests/Host.mm PROPERTIES COMPILE_OPTIONS "-fobjc-arc")
target_link_libraries(circuit_host PRIVATE sdk_hosting "-framework AppKit" "-framework CoreFoundation")
add_dependencies(circuit_host AcidCircuit)
add_test(NAME host COMMAND circuit_host "${bundle}" "${CMAKE_CURRENT_BINARY_DIR}/Editor.png")
