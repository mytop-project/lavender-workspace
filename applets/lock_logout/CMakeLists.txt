# Lavender copy (tracker #1013): imports the Rainbow session module, own plugin id.
plasma_add_applet(com.oniimediaworks.lavender.lock_logout
    QML_SOURCES
        main.qml
        config.qml
        ConfigGeneral.qml
        data.js
    RESOURCES
        main.xml
    GENERATE_APPLET_CLASS
)
