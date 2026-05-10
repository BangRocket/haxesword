cmake_minimum_required(VERSION 3.10)
project(stbtt_hdll C)

set(CMAKE_C_STANDARD 99)

# Locate HashLink headers. The macOS Homebrew install puts them at
# /usr/local/Cellar/hashlink/<ver>/include with a symlink in /usr/local/include.
if(NOT DEFINED HASHLINK_INCLUDE_DIR)
	if(EXISTS "/usr/local/include/hl.h")
		set(HASHLINK_INCLUDE_DIR "/usr/local/include")
	else()
		message(FATAL_ERROR "hl.h not found; set -DHASHLINK_INCLUDE_DIR=...")
	endif()
endif()

# HDLLs link against libhl. Homebrew lays it next to the headers.
find_library(HL_LIB hl PATHS /usr/local/lib /usr/local/Cellar/hashlink/1.15_1/lib REQUIRED)

add_library(stbtt MODULE stbtt_hl.c)
target_include_directories(stbtt PRIVATE ${HASHLINK_INCLUDE_DIR})
target_link_libraries(stbtt PRIVATE ${HL_LIB})
set_target_properties(stbtt PROPERTIES
	PREFIX ""
	SUFFIX ".hdll"
)
