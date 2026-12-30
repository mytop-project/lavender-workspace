# SPDX-License-Identifier: LGPL-2.0-or-later
cmake_minimum_required(VERSION 3.20)
project(rainbow-atl-app-info-probe LANGUAGES CXX)
set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
find_package(RainbowWorkspace 1 CONFIG REQUIRED)
add_executable(rainbow-atl-app-info-probe probe.cpp)
target_link_libraries(rainbow-atl-app-info-probe PRIVATE Rainbow::Workspace)
