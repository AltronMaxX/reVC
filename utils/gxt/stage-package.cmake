cmake_minimum_required(VERSION 3.14)

# Explicitly stage only the game-supplied language files; fonts and any
# optional language files are left alone. This is for package assembly,
# not for updating an already installed copy of the game.
if(NOT DEFINED REVC_PACKAGE_DIRECTORY OR REVC_PACKAGE_DIRECTORY STREQUAL "")
    message(FATAL_ERROR "Set REVC_PACKAGE_DIRECTORY to the build/package directory.")
endif()

get_filename_component(_package "${REVC_PACKAGE_DIRECTORY}" ABSOLUTE)
set(_translations "${CMAKE_CURRENT_LIST_DIR}/../../res/TEXT")
set(_destination "${_package}/TEXT")
set(_languages american french german italian spanish russian ukrainian)

if(IS_SYMLINK "${_destination}" OR (EXISTS "${_destination}" AND NOT IS_DIRECTORY "${_destination}"))
    message(FATAL_ERROR "Cannot stage translations to ${_destination}: not a regular directory.")
endif()
foreach(_lang IN LISTS _languages)
    if(NOT EXISTS "${_translations}/${_lang}.gxt")
        message(FATAL_ERROR "Missing packaged translation: ${_translations}/${_lang}.gxt")
    endif()
    if(IS_SYMLINK "${_destination}/${_lang}.gxt" OR IS_DIRECTORY "${_destination}/${_lang}.gxt")
        message(FATAL_ERROR "Cannot stage translation to ${_destination}/${_lang}.gxt: not a regular file.")
    endif()
endforeach()
file(MAKE_DIRECTORY "${_destination}")
foreach(_lang IN LISTS _languages)
    configure_file("${_translations}/${_lang}.gxt" "${_destination}/${_lang}.gxt" COPYONLY)
endforeach()
