cmake_minimum_required(VERSION 3.22)
project(PdalArrowReader LANGUAGES CXX)

get_filename_component(workspace "${CMAKE_CURRENT_SOURCE_DIR}/../.." ABSOLUTE)
set(pdal_source "${workspace}/src/PDAL-2.10.0-arrow-fix")
set(osgeo "${workspace}/deps/OSGeo4W")
set(arrow "${workspace}/deps/arrow-cpp-devel-26")

add_library(libpdal_plugin_reader_arrow SHARED
    "${pdal_source}/plugins/arrow/io/ArrowReader.cpp")
target_compile_features(libpdal_plugin_reader_arrow PRIVATE cxx_std_20)
target_compile_definitions(libpdal_plugin_reader_arrow PRIVATE PDAL_DLL_EXPORT NOMINMAX)
target_compile_options(libpdal_plugin_reader_arrow PRIVATE /bigobj)
target_include_directories(libpdal_plugin_reader_arrow PRIVATE
    "${osgeo}/include" "${arrow}/include" "${pdal_source}/vendor/nlohmann")
target_link_libraries(libpdal_plugin_reader_arrow PRIVATE
    "${osgeo}/lib/pdalcpp.lib" "${osgeo}/lib/gdal.lib"
    "${arrow}/lib/arrow.lib" "${arrow}/lib/parquet.lib" ws2_32)
