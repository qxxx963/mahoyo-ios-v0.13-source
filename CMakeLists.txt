cmake_minimum_required(VERSION 3.22)
project(MahoyoIOSRuntime LANGUAGES CXX)
# Build-only distribution: the optional development test suite is not included.
set(BUILD_TESTING OFF CACHE BOOL "Development tests not included in this source package" FORCE)
add_subdirectory(runtime)
