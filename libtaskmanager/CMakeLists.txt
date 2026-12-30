if(BUILD_TESTING)
   add_subdirectory(autotests)
endif()

set(taskmanager_LIB_SRCS
    abstracttasksmodel.cpp
    abstracttasksproxymodeliface.cpp
    abstractwindowtasksmodel.cpp
    activityinfo.cpp
    concatenatetasksproxymodel.cpp
    flattentaskgroupsproxymodel.cpp
    launchertasksmodel.cpp
    startuptasksmodel.cpp
    regionfiltermode.h
    taskfilterproxymodel.cpp
    taskgroupingproxymodel.cpp
    tasksmodel.cpp
    tasktools.cpp
    virtualdesktopinfo.cpp
    waylandstartuptasksmodel.cpp
    waylandtasksmodel.cpp
    windowtasksmodel.cpp
    screencasting.cpp screencasting.h
    screencastingrequest.cpp screencastingrequest.h
)

add_library(taskmanager ${taskmanager_LIB_SRCS})
add_library(PW::LibTaskManager ALIAS taskmanager)
# Rainbow (Lavender and Lilac) owns this copy: own library, CMake, QML and C++ names (tracker #1013).
add_library(Rainbow::TaskManager ALIAS taskmanager)

ecm_add_qml_module(taskmanager
    URI "com.oniimediaworks.rainbow.taskmanager"
    VERSION 0.1
    GENERATE_PLUGIN_SOURCE
    DEPENDENCIES QtCore
)

option(MYTOP_EXT_WORKSPACE "Build the Mytop compositor workspace backend" OFF)
if(MYTOP_EXT_WORKSPACE)
    find_package(WaylandProtocols 1.42 REQUIRED)
    set(mytop_workspace_protocol ${WaylandProtocols_DATADIR}/staging/ext-workspace/ext-workspace-v1.xml)
    target_compile_definitions(taskmanager PRIVATE MYTOP_EXT_WORKSPACE)
endif()
set(MYTOP_WLR_PROTOCOLS_DIR "" CACHE PATH "Directory containing wlr-foreign-toplevel-management-unstable-v1.xml")
if(MYTOP_WLR_PROTOCOLS_DIR)
    set(mytop_toplevel_protocol "${MYTOP_WLR_PROTOCOLS_DIR}/wlr-foreign-toplevel-management-unstable-v1.xml")
    if(NOT EXISTS "${mytop_toplevel_protocol}")
        message(FATAL_ERROR "Mytop task model protocol not found at ${mytop_toplevel_protocol}")
    endif()
    target_sources(taskmanager PRIVATE mytopwindowtasksmodel.cpp)
    target_compile_definitions(taskmanager PRIVATE MYTOP_WLR_TASKS)
endif()

qt6_generate_wayland_protocol_client_sources(taskmanager
    PRIVATE_CODE
    FILES
        ${PLASMA_WAYLAND_PROTOCOLS_DIR}/org-kde-plasma-virtual-desktop.xml
        ${PLASMA_WAYLAND_PROTOCOLS_DIR}/plasma-window-management.xml
        ${PLASMA_WAYLAND_PROTOCOLS_DIR}/zkde-screencast-unstable-v1.xml
        ${mytop_workspace_protocol}
        ${mytop_toplevel_protocol}
)

generate_export_header(taskmanager)
# The C++ namespace gets a Rainbow name, so a process that loads KDE's libtaskmanager and this library
# has no duplicate symbols. A definition (like QT_NAMESPACE) so moc sees it too; exported to users.
target_compile_definitions(taskmanager PUBLIC TaskManager=RainbowTaskManager)

target_include_directories(taskmanager PUBLIC "$<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}>" "$<INSTALL_INTERFACE:${KDE_INSTALL_INCLUDEDIR}/rainbow-taskmanager>")

# Optionally use Qt::Test if available to find a crash
# This can be reverted before release hopefully
find_package(Qt6Test ${QT_MIN_VERSION} CONFIG QUIET)

target_link_libraries(taskmanager
    PUBLIC
        Qt::Core
        Qt::Gui
        Qt::Quick
        KF6::ItemModels
    PRIVATE
        Qt::Concurrent
        Qt::DBus
        Qt::GuiPrivate
        Qt::WaylandClient
        Plasma::Activities
        KF6::ConfigCore
        KF6::I18n
        KF6::KIOCore
        KF6::KIOGui
        KF6::JobWidgets
        KF6::Service
        KF6::WindowSystem
        PW::KWorkspace
)

set_target_properties(taskmanager PROPERTIES
                      VERSION 1.0.0
                      SOVERSION 1
                      EXPORT_NAME TaskManager
                      OUTPUT_NAME rainbow-taskmanager)


ecm_qt_declare_logging_category(taskmanager
    HEADER libtaskmanager_debug.h
    IDENTIFIER TASKMANAGER_DEBUG
    CATEGORY_NAME org.kde.plasma.libtaskmanager
    DESCRIPTION "libtaskmanager debug"
    EXPORT PLASMAWORKSPACE
)

install(TARGETS taskmanager EXPORT libtaskmanagerLibraryTargets ${KDE_INSTALL_TARGETS_DEFAULT_ARGS} )

install(FILES
    abstracttasksmodel.h
    abstracttasksmodeliface.h
    abstracttasksproxymodeliface.h
    abstractwindowtasksmodel.h
    activityinfo.h
    concatenatetasksproxymodel.h
    flattentaskgroupsproxymodel.h
    launchertasksmodel.h
    regionfiltermode.h
    startuptasksmodel.h
    taskfilterproxymodel.h
    taskgroupingproxymodel.h
    tasksmodel.h
    tasktools.h
    virtualdesktopinfo.h
    waylandstartuptasksmodel.h
    waylandtasksmodel.h
    windowtasksmodel.h
    ${CMAKE_CURRENT_BINARY_DIR}/taskmanager_export.h
    DESTINATION ${KDE_INSTALL_INCLUDEDIR}/rainbow-taskmanager COMPONENT Devel
)

ecm_finalize_qml_module(taskmanager)

write_basic_config_version_file(${CMAKE_CURRENT_BINARY_DIR}/RainbowTaskManagerConfigVersion.cmake VERSION 1.0.0 COMPATIBILITY SameMajorVersion)

set(CMAKECONFIG_INSTALL_DIR ${KDE_INSTALL_CMAKEPACKAGEDIR}/RainbowTaskManager)

configure_package_config_file(LibTaskManagerConfig.cmake.in
    "${CMAKE_CURRENT_BINARY_DIR}/RainbowTaskManagerConfig.cmake"
    INSTALL_DESTINATION ${CMAKECONFIG_INSTALL_DIR})

install(FILES ${CMAKE_CURRENT_BINARY_DIR}/RainbowTaskManagerConfig.cmake
              ${CMAKE_CURRENT_BINARY_DIR}/RainbowTaskManagerConfigVersion.cmake
        DESTINATION ${CMAKECONFIG_INSTALL_DIR})

install(EXPORT libtaskmanagerLibraryTargets
        NAMESPACE Rainbow::
        DESTINATION ${CMAKECONFIG_INSTALL_DIR}
        FILE RainbowTaskManagerLibraryTargets.cmake )
