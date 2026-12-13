get_filename_component(qgis_dev_root "${CMAKE_CURRENT_LIST_DIR}/.." ABSOLUTE)
set(qgis_dev_deps "${qgis_dev_root}/deps/OSGeo4W")
set(qgis_dev_prefix "${qgis_dev_root}/install/$<CONFIG>")
set(qgis_dev_qt "${qgis_dev_deps}/apps/Qt5")
set(qgis_dev_python "${qgis_dev_deps}/apps/Python312")
set(qgis_dev_grass "${qgis_dev_deps}/apps/grass/grass85")
set(qgis_dev_path "${qgis_dev_prefix}/bin;${qgis_dev_qt}/bin;${qgis_dev_deps}/bin;${qgis_dev_python};${qgis_dev_grass}/bin;${qgis_dev_grass}/lib;$ENV{WINDIR}/System32;$ENV{WINDIR}")
string(REPLACE "/" "\\" qgis_dev_path "${qgis_dev_path}")
set_property(DIRECTORY PROPERTY VS_STARTUP_PROJECT qgis)
add_compile_options(
  "$<$<COMPILE_LANG_AND_ID:C,MSVC>:/MP2>"
  "$<$<COMPILE_LANG_AND_ID:CXX,MSVC>:/MP2>"
)
set(CMAKE_VS_DEBUGGER_WORKING_DIRECTORY "${qgis_dev_prefix}/bin")
string(CONCAT CMAKE_VS_DEBUGGER_ENVIRONMENT
  "PATH=${qgis_dev_path}\n"
  "QGIS_PREFIX_PATH=${qgis_dev_prefix}\n"
  "QGIS_CUSTOM_CONFIG_PATH=${qgis_dev_root}/profiles/$<CONFIG>\n"
  "PYTHONHOME=${qgis_dev_python}\n"
  "PYTHONNOUSERSITE=1\n"
  "PYTHONPATH=${qgis_dev_prefix}/python;${qgis_dev_prefix}/python/plugins\n"
  "QT_PLUGIN_PATH=${qgis_dev_prefix}/qtplugins;${qgis_dev_qt}/plugins\n"
  "GDAL_DATA=${qgis_dev_deps}/apps/gdal/share/gdal\n"
  "GDAL_DRIVER_PATH=${qgis_dev_deps}/apps/gdal/lib/gdalplugins\n"
  "PROJ_DATA=${qgis_dev_deps}/share/proj\n"
  "PDAL_DRIVER_PATH=${qgis_dev_deps}/bin\n"
  "GISBASE=${qgis_dev_grass}\n"
  "GRASS_CONFIG_DIR=${qgis_dev_root}/profiles/grass\n"
  "SSL_CERT_FILE=${qgis_dev_deps}/bin/curl-ca-bundle.crt"
)
