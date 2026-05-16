cmake_minimum_required(VERSION 3.20)
project(CapCXLPass LANGUAGES CXX)

find_package(LLVM REQUIRED CONFIG)

message(STATUS "Using LLVM ${LLVM_PACKAGE_VERSION}")
message(STATUS "LLVMConfig.cmake: ${LLVM_DIR}")

add_library(CapCXLPass MODULE CapCXLPass.cpp)
target_compile_features(CapCXLPass PRIVATE cxx_std_17)
target_include_directories(CapCXLPass PRIVATE ${LLVM_INCLUDE_DIRS})
target_compile_definitions(CapCXLPass PRIVATE ${LLVM_DEFINITIONS})

set_target_properties(CapCXLPass PROPERTIES
  PREFIX "")

if(APPLE)
  set_target_properties(CapCXLPass PROPERTIES
    LINK_FLAGS "-undefined dynamic_lookup")
endif()
