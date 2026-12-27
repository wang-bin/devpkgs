find_package(Git REQUIRED)
set(patch "${CMAKE_CURRENT_SOURCE_DIR}/x265.patch")
set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${patch}")

execute_process(COMMAND "${GIT_EXECUTABLE}" apply --reverse --check "${patch}"
  WORKING_DIRECTORY "${SRC_DIR}" RESULT_VARIABLE applied ERROR_QUIET)
if(NOT applied EQUAL 0)
  execute_process(COMMAND "${GIT_EXECUTABLE}" apply "${patch}"
    WORKING_DIRECTORY "${SRC_DIR}" RESULT_VARIABLE result)
  if(NOT result EQUAL 0)
    message(FATAL_ERROR "Cannot apply ${patch}")
  endif()
endif()
if(NO_RTTI)
  add_compile_definitions(DEVPKGS_X265_NO_RTTI)
endif()
