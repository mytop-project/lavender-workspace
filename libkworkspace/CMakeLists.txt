

set(kworkspace_LIB_SRCS kdisplaymanager.cpp
    sessionmanagement.cpp
    sessionmanagementbackend.cpp
    autostartscriptdesktopfile.cpp
    kdisplaymanager.h
    kworkspace.h
    sessionmanagement.h
    sessionmanagementbackend.h
    autostartscriptdesktopfile.h
    login1_manager_interface.cpp
    login1_manager_interface.h
    outputorderwatcher.cpp
    outputorderwatcher.h
    applicationmanagement.cpp
    applicationmanagement.h
    androidapplicationmanagement.cpp
    androidapplicationmanagement_p.h
    flatpakmanagement.cpp
    flatpakmanagement_p.h
   )

add_definitions(-DTRANSLATION_DOMAIN=\"libkworkspace\")

qt_add_dbus_interface(kworkspace_LIB_SRCS ${SCREENSAVER_DBUS_INTERFACE} screenlocker_interface )
qt_add_dbus_interface(kworkspace_LIB_SRCS ${plasma-workspace_SOURCE_DIR}/logout-greeter/org.kde.LogoutPrompt.xml logoutprompt_interface)
qt_add_dbus_interface(kworkspace_LIB_SRCS ${plasma-workspace_SOURCE_DIR}/startkde/plasma-session/org.kde.Startup.xml startup_interface)
qt_add_dbus_interface(kworkspace_LIB_SRCS ${plasma-workspace_SOURCE_DIR}/startkde/plasma-shutdown/org.kde.Shutdown.xml shutdown_interface)

add_library(kworkspace ${kworkspace_LIB_SRCS})
ecm_add_qml_module(kworkspace
    URI "com.oniimediaworks.rainbow.workspace"
    VERSION 1.0
    GENERATE_PLUGIN_SOURCE
)
add_library(PW::KWorkspace ALIAS kworkspace)
# Rainbow (Lavender and Lilac) owns this copy: own library, CMake, QML and C++ names (tracker #1013).
add_library(Rainbow::Workspace ALIAS kworkspace)
set_target_properties(kworkspace PROPERTIES
                             VERSION 1.0.0
                             SOVERSION 1
                             EXPORT_NAME Workspace
                             OUTPUT_NAME rainbow-workspace
                      )

qt_extract_metatypes(kworkspace)

generate_export_header(kworkspace)
# Every exported C++ name gets a Rainbow name, so a process that loads KDE's libkworkspace6 and this
# library has no duplicate symbols. Passed as definitions (like QT_NAMESPACE) so moc sees them too, and
# exported, so everything built against this library uses the same names.
target_compile_definitions(kworkspace PUBLIC
    SessionManagement=RainbowSessionManagement
    SessionBackend=RainbowSessionBackend
    LogindSessionBackend=RainbowLogindSessionBackend
    DummySessionBackend=RainbowDummySessionBackend
    TestSessionBackend=RainbowTestSessionBackend
    KDisplayManager=RainbowDisplayManager
    SessEnt=RainbowSessEnt
    KWorkSpace=RainbowWorkSpace
    OutputOrderWatcher=RainbowOutputOrderWatcher
    OutputOrderWatcherPrivate=RainbowOutputOrderWatcherPrivate
    AutostartScriptDesktopFile=RainbowAutostartScriptDesktopFile
)
target_link_libraries(kworkspace
    PUBLIC
        Qt::Core
        KF6::ConfigCore
        KF6::CoreAddons
        Qt::Qml
    PRIVATE
        Qt::DBus
        Qt::WaylandClient
        KF6::I18n
        KF6::WindowSystem
        KF6::Service
        KF6::KIOGui
        KF6::JobWidgets
)
if(HAVE_APPSTREAMQT)
    target_link_libraries(kworkspace PRIVATE AppStreamQt)
    target_compile_definitions(kworkspace PRIVATE HAVE_APPSTREAMQT)
endif()
target_include_directories(kworkspace PUBLIC "$<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}>"
                                      INTERFACE "$<INSTALL_INTERFACE:${KDE_INSTALL_INCLUDEDIR}/rainbow-workspace>" )

configure_file(config-libkworkspace.h.cmake ${CMAKE_CURRENT_BINARY_DIR}/config-libkworkspace.h)

if(HAVE_X11)
    target_link_libraries(kworkspace PRIVATE X11::Xau XCB::XCB XCB::RANDR)
endif()

write_basic_config_version_file(${CMAKE_CURRENT_BINARY_DIR}/RainbowWorkspaceConfigVersion.cmake VERSION
                                     1.0.0 COMPATIBILITY SameMajorVersion)


ecm_qt_declare_logging_category(kworkspace
    HEADER libkworkspace_debug.h
    IDENTIFIER LIBKWORKSPACE_DEBUG
    CATEGORY_NAME org.kde.plasma.libkworkspace
    DESCRIPTION "lib kworkspace debug"
    EXPORT PLASMAWORKSPACE
)

qt6_generate_wayland_protocol_client_sources(kworkspace
    PRIVATE_CODE
    FILES
        ${PLASMA_WAYLAND_PROTOCOLS_DIR}/kde-output-order-v1.xml
)

install(TARGETS kworkspace EXPORT libkworkspaceLibraryTargets ${KDE_INSTALL_TARGETS_DEFAULT_ARGS} )

install( FILES applicationmanagement.h
               kdisplaymanager.h
               kworkspace.h
               sessionmanagement.h
               autostartscriptdesktopfile.h
               outputorderwatcher.h
               ${CMAKE_CURRENT_BINARY_DIR}/config-libkworkspace.h
               ${CMAKE_CURRENT_BINARY_DIR}/kworkspace_export.h
         DESTINATION ${KDE_INSTALL_INCLUDEDIR}/rainbow-workspace COMPONENT Devel )

set(CMAKECONFIG_INSTALL_DIR ${KDE_INSTALL_CMAKEPACKAGEDIR}/RainbowWorkspace)
configure_package_config_file(LibKWorkspaceConfig.cmake.in
    "${CMAKE_CURRENT_BINARY_DIR}/RainbowWorkspaceConfig.cmake"
    INSTALL_DESTINATION ${CMAKECONFIG_INSTALL_DIR})

install(FILES
        ${CMAKE_CURRENT_BINARY_DIR}/RainbowWorkspaceConfig.cmake
        ${CMAKE_CURRENT_BINARY_DIR}/RainbowWorkspaceConfigVersion.cmake
        DESTINATION ${CMAKECONFIG_INSTALL_DIR})

install(EXPORT libkworkspaceLibraryTargets
        NAMESPACE Rainbow::
        DESTINATION ${CMAKECONFIG_INSTALL_DIR}
        FILE RainbowWorkspaceLibraryTargets.cmake )

ecm_finalize_qml_module(kworkspace)

if(BUILD_TESTING)
    add_subdirectory(tests)
    add_subdirectory(autotests)
endif()
