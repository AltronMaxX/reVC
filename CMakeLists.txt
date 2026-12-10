cmake_minimum_required(VERSION 3.14)

set(EXECUTABLE reVC)
set(PROJECT REVC)

project(${EXECUTABLE} C CXX)
set(${PROJECT}_AUTHOR "${PROJECT} Team")
set(CMAKE_CXX_STANDARD 23)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
list(APPEND CMAKE_MODULE_PATH "${PROJECT_SOURCE_DIR}/cmake")

include(GetGitRevisionDescription)
get_git_head_revision(GIT_REFSPEC GIT_SHA1 "ALLOW_LOOKING_ABOVE_CMAKE_SOURCE_DIR")
message(STATUS "Building ${CMAKE_PROJECT_NAME} GIT SHA1: ${GIT_SHA1}")


if(NINTENDO_SWITCH)
    list(APPEND CMAKE_MODULE_PATH "${CMAKE_CURRENT_LIST_DIR}/cmake/nx")
    include(NXFunctions)
endif()

# Ports install under /usr/local, which the base compiler doesn't search
if(CMAKE_SYSTEM_NAME MATCHES "BSD|DragonFly")
    include_directories(SYSTEM /usr/local/include)
    list(APPEND CMAKE_REQUIRED_INCLUDES /usr/local/include)
endif()

if(NOT COMMAND reVC_platform_target)
    function(reVC_platform_target)
    endfunction()
endif()

if(WIN32)
    set(${PROJECT}_AUDIOS "OAL" "MSS")
else()
    set(${PROJECT}_AUDIOS "OAL")
endif()

set(${PROJECT}_AUDIO "OAL" CACHE STRING "Audio")

option(${PROJECT}_WITH_OPUS "Build ${EXECUTABLE} with opus support" OFF)
option(${PROJECT}_WITH_LIBSNDFILE "Build ${EXECUTABLE} with libsndfile (instead of internal decoder)" OFF)

set_property(CACHE ${PROJECT}_AUDIO PROPERTY STRINGS ${${PROJECT}_AUDIOS})
option(${PROJECT}_WITH_MODLOADER "Enable optional Mod Loader resource support (Windows/Linux/FreeBSD)" ON)
option(${PROJECT}_WITH_LEGACY_ASI "Build experimental original-ASI compatibility (Windows MSVC x86 only)" OFF)
message(STATUS "${PROJECT}_AUDIO = ${${PROJECT}_AUDIO} (choices=${${PROJECT}_AUDIOS})")
set("${PROJECT}_AUDIO_${${PROJECT}_AUDIO}" ON)

if(NOT ${PROJECT}_AUDIO IN_LIST ${PROJECT}_AUDIOS)
    message(FATAL_ERROR "Illegal ${PROJECT}_AUDIO=${${PROJECT}_AUDIO}")
endif()

if(${PROJECT}_WITH_LEGACY_ASI)
    if(NOT WIN32 OR NOT CMAKE_CXX_COMPILER_ID STREQUAL "MSVC" OR
       NOT CMAKE_SIZEOF_VOID_P EQUAL 4 OR
       NOT CMAKE_CXX_COMPILER_ARCHITECTURE_ID STREQUAL "X86")
        message(FATAL_ERROR "REVC_WITH_LEGACY_ASI requires MSVC targeting Windows x86 (Visual Studio -A Win32). Native ELF/x64 cannot host PE32 ASIs; on Linux use the separate x86 package via reVC-legacy-asi and Wine (docs/LegacyASI.md).")
    endif()
    if(NOT LIBRW_PLATFORM STREQUAL "D3D9" AND NOT LIBRW_PLATFORM STREQUAL "GL3")
        message(FATAL_ERROR "REVC_WITH_LEGACY_ASI requires -DLIBRW_PLATFORM=D3D9 or GL3. WGPU and other backends are not supported.")
    endif()
    if(LIBRW_PLATFORM STREQUAL "GL3" AND NOT LIBRW_GL3_GFXLIB STREQUAL "GLFW")
        message(FATAL_ERROR "REVC_WITH_LEGACY_ASI with GL3 requires -DLIBRW_GL3_GFXLIB=GLFW.")
    endif()
    if(NOT ${PROJECT}_AUDIO STREQUAL "OAL")
        message(FATAL_ERROR "REVC_WITH_LEGACY_ASI currently requires -DREVC_AUDIO=OAL.")
    endif()
    message(STATUS "Experimental legacy ASI target enabled; normal x64/Linux configurations remain unchanged.")
endif()

# ── Discord RPC ────────────────────────────────────────────────────────────────
option(${PROJECT}_WITH_DISCORD_RPC "Build ${EXECUTABLE} with Discord Rich Presence"                OFF)

if(${PROJECT}_WITH_DISCORD_RPC)
    set(DISCORD_RPC_DIR "${PROJECT_SOURCE_DIR}/vendor/discord-rpc"
        CACHE PATH "Path to discord-rpc source directory")

    # discord-rpc uses different IPC backends per OS.
    # Windows: connection_win.cpp + discord_register_win.cpp
    # Linux:   connection_unix.cpp + discord_register_linux.cpp
    # macOS:   connection_unix.cpp + discord_register_osx.cpp
    set(DISCORD_RPC_SOURCES
        "${DISCORD_RPC_DIR}/src/discord_rpc.cpp"
        "${DISCORD_RPC_DIR}/src/rpc_connection.cpp"
        "${DISCORD_RPC_DIR}/src/serialization.cpp"
    )

    if(WIN32)
        list(APPEND DISCORD_RPC_SOURCES
            "${DISCORD_RPC_DIR}/src/connection_win.cpp"
            "${DISCORD_RPC_DIR}/src/discord_register_win.cpp"
        )
    elseif(APPLE)
        list(APPEND DISCORD_RPC_SOURCES
            "${DISCORD_RPC_DIR}/src/connection_unix.cpp"
            "${DISCORD_RPC_DIR}/src/discord_register_osx.m"
        )
    else()  # Linux / BSD
        list(APPEND DISCORD_RPC_SOURCES
            "${DISCORD_RPC_DIR}/src/connection_unix.cpp"
            "${DISCORD_RPC_DIR}/src/discord_register_linux.cpp"
        )
    endif()

    add_library(discord-rpc STATIC ${DISCORD_RPC_SOURCES})

    target_include_directories(discord-rpc PUBLIC
        "${DISCORD_RPC_DIR}/include"
        "${DISCORD_RPC_DIR}/thirdparty/rapidjson/include"
    )

    target_compile_options(discord-rpc PRIVATE -Wno-template-body)

    set_target_properties(discord-rpc PROPERTIES
            CXX_STANDARD 17
            CXX_STANDARD_REQUIRED ON
            CXX_EXTENSIONS ON
    )

    # discord-rpc on Linux needs pthread for its I/O thread
    if(UNIX AND NOT APPLE)
        target_link_libraries(discord-rpc PUBLIC pthread)
    endif()

    message(STATUS "Discord RPC enabled (${DISCORD_RPC_DIR})")
endif()

# librw's WebGPU backend also uses GLFW for windowing, so build the vendored
# GLFW when the GL3 gfxlib is GLFW *or* when the platform is WGPU. LIBRW_PLATFORM
# is available here (set via -D) before librw's add_subdirectory configures it.
if(LIBRW_GL3_GFXLIB STREQUAL "GLFW" OR LIBRW_PLATFORM STREQUAL "WGPU")
    set(GLFW_BUILD_SHARED_LIBS OFF CACHE BOOL "" FORCE)
    set(GLFW_BUILD_EXAMPLES OFF CACHE BOOL "" FORCE)
    set(GLFW_BUILD_TESTS OFF CACHE BOOL "" FORCE)
    set(GLFW_BUILD_DOCS OFF CACHE BOOL "" FORCE)
    set(GLFW_INSTALL OFF CACHE BOOL "" FORCE)

    add_subdirectory(vendor/glfw)
endif()

# ── librw ─────────────────────────────────────────────────────────────────────
option(${PROJECT}_VENDORED_LIBRW "Use vendored librw" ON)

# Source directory for the vendored librw. Defaults to the in-tree submodule copy
# (upstream, GL3/D3D9), but can be pointed at the local librw-wgpu fork for the
# WebGPU port, e.g. -DREVC_LIBRW_SOURCE_DIR=/home/altronmaxx/GitHub/librw-wgpu
set(${PROJECT}_LIBRW_SOURCE_DIR "${CMAKE_CURRENT_SOURCE_DIR}/vendor/librw"
    CACHE PATH "Path to the librw source tree to build")

if(${PROJECT}_VENDORED_LIBRW)
    add_subdirectory("${${PROJECT}_LIBRW_SOURCE_DIR}" "${CMAKE_BINARY_DIR}/librw")
else()
    find_package(librw REQUIRED)
endif()

# librw finds GLFW through find_package() when the vendored copy is not built,
# but an imported target created in librw/'s directory is not visible to src/.
# Resolve it here too so both link the same library instead of src/ falling
# back to a bare -lglfw, which fails when /usr/local/lib is not on the linker's
# default search path (FreeBSD).
if(NOT TARGET glfw AND (LIBRW_GL3_GFXLIB STREQUAL "GLFW" OR LIBRW_PLATFORM STREQUAL "WGPU"))
    find_package(glfw3 REQUIRED)
endif()

# ── Main project ──────────────────────────────────────────────────────────────
add_subdirectory(src)

# ── CPack / install ───────────────────────────────────────────────────────────
if(${PROJECT}_INSTALL)
    # The gamefiles submodule still contains the original GXT versions.
    # Avoid copying them over the project-owned localization when installing.
    install(DIRECTORY gamefiles/ DESTINATION "."
        PATTERN "fonts_r.txd" EXCLUDE
        REGEX "/TEXT/(american|french|german|italian|spanish|russian|ukrainian)\\.gxt$" EXCLUDE)
    install(FILES res/models/fonts_r.txd DESTINATION "models")
    install(FILES
        res/TEXT/american.gxt res/TEXT/french.gxt res/TEXT/german.gxt
        res/TEXT/italian.gxt res/TEXT/spanish.gxt res/TEXT/russian.gxt res/TEXT/ukrainian.gxt
        DESTINATION "TEXT")

    if(LIBRW_PLATFORM_NULL)
        set(platform "-null")
    elseif(LIBRW_PLATFORM_PS2)
        set(platform "-ps2")
    elseif(LIBRW_PLATFORM_GL3)
        if(LIBRW_GL3_GFXLIB STREQUAL "GLFW")
            set(platform "-gl3-glfw")
        else()
            set(platform "-gl3-sdl2")
        endif()
    elseif(LIBRW_PLATFORM_D3D9)
        set(platform "-d3d9")
    endif()

    if(${PROJECT}_AUDIO_OAL)
        set(audio "-oal")
    elseif(${PROJECT}_AUDIO_MSS)
        set(audio "-mss")
    endif()

    if(${PROJECT}_WITH_OPUS)
        set(audio "${audio}-opus")
    endif()

    if(NOT LIBRW_PLATFORM_PS2)
        if(WIN32)
            set(os "-win")
        elseif(APPLE)
            set(os "-apple")
        elseif(CMAKE_SYSTEM_NAME MATCHES "BSD|DragonFly")
            set(os "-bsd")
        elseif(UNIX)
            set(os "-linux")
        elseif(NINTENDO_SWITCH)
            set(os "-switch")
        else()
            set(compiler "-UNK")
            message(WARNING "Unknown os. Created cpack package will be wrong. (override using cpack -P)")
        endif()
    endif()

    if(${PROJECT}_WITH_DISCORD_RPC)
        set(os "${os}-drpc")
    endif()

    set(CPACK_PACKAGE_NAME "${PROJECT_NAME}${platform}${audio}${os}${compiler}")
    set(CPACK_PACKAGE_DESCRIPTION_SUMMARY "GTA Vice City reversed")
    set(CPACK_PACKAGE_VENDOR "GTAModding")
    # FIXME: missing license
    # set(CPACK_PACKAGE_DESCRIPTION_FILE "${PROJECT_SOURCE_DIR}/LICENSE")
    # set(CPACK_RESOURCE_FILE_LICENSE "${PROJECT_SOURCE_DIR}/LICENSE")
    set(CPACK_PACKAGE_INSTALL_DIRECTORY "${CPACK_PACKAGE_NAME}")
    set(CPACK_SOURCE_PACKAGE_FILE_NAME "${CPACK_PACKAGE_NAME}")
    set(CPACK_PACKAGE_FILE_NAME "${CPACK_PACKAGE_NAME}")
    set(CPACK_GENERATOR "TXZ")
    include(CPack)
endif()
