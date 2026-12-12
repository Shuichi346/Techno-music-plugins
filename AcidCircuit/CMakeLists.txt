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

add_library(circuit STATIC src/Voices.cpp src/Sampler.cpp src/Sequence.cpp src/Engine.cpp src/Export.cpp
    src/Instrument.cpp)
target_include_directories(circuit PUBLIC src)
target_link_libraries(circuit PUBLIC "-framework AudioToolbox" "-framework CoreFoundation")
target_compile_options(circuit PRIVATE -Wall -Wextra -Wpedantic)

add_library(circuit_editor STATIC src/Editor.mm)
target_compile_options(circuit_editor PRIVATE -fobjc-arc -Wall -Wextra)
target_link_libraries(circuit_editor PUBLIC circuit "-framework AppKit" "-framework UniformTypeIdentifiers")

function(prepare_bundle target plist)
    set(bundle "$<TARGET_BUNDLE_DIR:${target}>")
    set(resources "${bundle}/Contents/Resources")
    set_target_properties(${target} PROPERTIES
        MACOSX_BUNDLE_INFO_PLIST "${CMAKE_CURRENT_SOURCE_DIR}/${plist}"
        XCODE_ATTRIBUTE_CODE_SIGNING_ALLOWED NO
        LINK_DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/LICENSE;${vst3sdk_SOURCE_DIR}/LICENSE.txt;${CMAKE_CURRENT_SOURCE_DIR}/${plist}"
    )
    add_custom_command(TARGET ${target} POST_BUILD
        COMMAND ${CMAKE_COMMAND} -E make_directory "${resources}"
        COMMAND ${CMAKE_COMMAND} -E copy_if_different "${CMAKE_CURRENT_SOURCE_DIR}/LICENSE" "${resources}/LICENSE.txt"
        COMMAND ${CMAKE_COMMAND} -E copy_if_different "${vst3sdk_SOURCE_DIR}/LICENSE.txt" "${resources}/VST3-SDK-LICENSE.txt"
        COMMAND /usr/bin/codesign --force --sign - "${bundle}"
        VERBATIM
    )
endfunction()

add_library(circuit_devices STATIC src/AudioOutput.mm src/MidiInput.mm)
target_compile_options(circuit_devices PRIVATE -fobjc-arc -Wall -Wextra)
target_link_libraries(circuit_devices PUBLIC circuit "-framework CoreMIDI")

set(app_icon "${CMAKE_CURRENT_BINARY_DIR}/AcidCircuit.icns")
add_custom_command(OUTPUT "${app_icon}"
    COMMAND /bin/bash "${CMAKE_CURRENT_SOURCE_DIR}/resources/MakeIcon.sh"
        "${CMAKE_CURRENT_SOURCE_DIR}/resources/AcidCircuit.svg" "${app_icon}"
    DEPENDS resources/AcidCircuit.svg resources/MakeIcon.sh
    VERBATIM
)
set_source_files_properties("${app_icon}" PROPERTIES MACOSX_PACKAGE_LOCATION Resources)
add_library(circuit_document STATIC src/Document.mm src/MCPLink.mm src/MusicTools.mm)
target_compile_options(circuit_document PRIVATE -fobjc-arc -Wall -Wextra)
target_link_libraries(circuit_document PUBLIC circuit_editor circuit_devices)

add_executable(AcidCircuitApp MACOSX_BUNDLE src/Application.mm src/MCPTools.mm src/MCPServer.mm "${app_icon}")
set_target_properties(AcidCircuitApp PROPERTIES OUTPUT_NAME AcidCircuit)
target_compile_options(AcidCircuitApp PRIVATE -fobjc-arc -Wall -Wextra)
target_compile_definitions(AcidCircuitApp PRIVATE ACID_VERSION="${PROJECT_VERSION}")
target_link_libraries(AcidCircuitApp PRIVATE circuit_document)
prepare_bundle(AcidCircuitApp AppInfo.plist.in)
set_property(TARGET AcidCircuitApp APPEND PROPERTY LINK_DEPENDS "${app_icon}")

add_library(AcidCircuit MODULE
    src/Plugin.cpp src/PluginView.mm
    "${public_sdk}/source/main/macmain.cpp"
    "${public_sdk}/source/vst/vstsinglecomponenteffect.cpp"
)
set_source_files_properties(src/PluginView.mm PROPERTIES COMPILE_OPTIONS "-fobjc-arc")
target_link_libraries(AcidCircuit PRIVATE circuit_editor sdk)
target_compile_definitions(AcidCircuit PRIVATE ACID_VERSION="${PROJECT_VERSION}")
set_target_properties(AcidCircuit PROPERTIES BUNDLE TRUE BUNDLE_EXTENSION vst3 PREFIX "")
add_dependencies(AcidCircuit moduleinfotool validator)
prepare_bundle(AcidCircuit Info.plist.in)
set(bundle "$<TARGET_BUNDLE_DIR:AcidCircuit>")
# The SDK loads the signed module to inspect it. Seal the generated metadata too.
add_custom_command(TARGET AcidCircuit POST_BUILD
    COMMAND $<TARGET_FILE:moduleinfotool> -create -version ${PROJECT_VERSION}
        -path "${bundle}" -output "${bundle}/Contents/Resources/moduleinfo.json"
    COMMAND /usr/bin/codesign --force --sign - "${bundle}"
    VERBATIM
)

enable_testing()
add_test(NAME app_signature COMMAND /usr/bin/codesign --verify --strict --verbose=2 "$<TARGET_BUNDLE_DIR:AcidCircuitApp>")
add_executable(circuit_midi_tests tests/MidiInput.mm)
target_compile_options(circuit_midi_tests PRIVATE -fobjc-arc)
target_link_libraries(circuit_midi_tests PRIVATE circuit_devices)
add_test(NAME midi COMMAND circuit_midi_tests)
add_executable(circuit_app_tests tests/Standalone.mm)
target_compile_options(circuit_app_tests PRIVATE -fobjc-arc -Wall -Wextra)
target_link_libraries(circuit_app_tests PRIVATE circuit_document)
add_test(NAME standalone COMMAND circuit_app_tests)
add_test(NAME mcp_editor COMMAND circuit_app_tests "$<TARGET_FILE:AcidCircuitApp>")
add_test(NAME mcp COMMAND /usr/bin/python3 "${CMAKE_CURRENT_SOURCE_DIR}/tests/MCP.py"
    "$<TARGET_FILE:AcidCircuitApp>" "${CMAKE_CURRENT_BINARY_DIR}")
set_tests_properties(mcp mcp_editor PROPERTIES LABELS app TIMEOUT 60)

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

set_tests_properties(engine PROPERTIES LABELS "app;vst3")
set_tests_properties(app_signature standalone midi PROPERTIES LABELS app)
set_tests_properties(signature validator host PROPERTIES LABELS vst3)
