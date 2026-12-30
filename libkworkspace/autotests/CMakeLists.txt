ecm_add_test(testflatpakmanagement.cpp ../flatpakmanagement.cpp TEST_NAME testflatpakmanagement LINK_LIBRARIES Qt::Test Qt::Core)
target_include_directories(testflatpakmanagement PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/.. ${CMAKE_CURRENT_BINARY_DIR}/..)

ecm_add_test(testandroidapplicationmanagement.cpp ../androidapplicationmanagement.cpp TEST_NAME testandroidapplicationmanagement LINK_LIBRARIES Qt::Test Qt::Core)
target_include_directories(testandroidapplicationmanagement PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/.. ${CMAKE_CURRENT_BINARY_DIR}/..)
