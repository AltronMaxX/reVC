cmake_minimum_required(VERSION 3.14)

# Overlay the Russian font only in a freshly assembled package.
if(NOT DEFINED REVC_PACKAGE_DIRECTORY OR REVC_PACKAGE_DIRECTORY STREQUAL "")
    message(FATAL_ERROR "Set REVC_PACKAGE_DIRECTORY to the build/package directory.")
endif()

get_filename_component(_models "${REVC_PACKAGE_DIRECTORY}/models" ABSOLUTE)
set(_font "${_models}/fonts_r.txd")
if(IS_SYMLINK "${_models}" OR (EXISTS "${_models}" AND NOT IS_DIRECTORY "${_models}") OR
   IS_SYMLINK "${_font}" OR IS_DIRECTORY "${_font}")
    message(FATAL_ERROR "Cannot stage the Russian font at ${_font}: not a regular file path.")
endif()
configure_file("${CMAKE_CURRENT_LIST_DIR}/../../res/models/fonts_r.txd" "${_font}" COPYONLY)
