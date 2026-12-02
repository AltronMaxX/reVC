cmake_minimum_required(VERSION 3.14)

if(NOT DEFINED REVC_PACKAGE_DIRECTORY OR REVC_PACKAGE_DIRECTORY STREQUAL "")
    message(FATAL_ERROR "Set REVC_PACKAGE_DIRECTORY before staging the Mod Loader README.")
endif()

get_filename_component(_modloader_directory "${REVC_PACKAGE_DIRECTORY}/modloader" ABSOLUTE)
if(IS_SYMLINK "${_modloader_directory}" OR
   (EXISTS "${_modloader_directory}" AND NOT IS_DIRECTORY "${_modloader_directory}"))
    message(FATAL_ERROR "Cannot stage the README: ${_modloader_directory} is not a regular directory.")
endif()

set(_modloader_readme "${_modloader_directory}/README.txt")
if(NOT EXISTS "${_modloader_readme}" AND NOT IS_SYMLINK "${_modloader_readme}")
    configure_file("${CMAKE_CURRENT_LIST_DIR}/package/README.txt" "${_modloader_readme}" COPYONLY)
endif()
