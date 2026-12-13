import os
from pathlib import Path
from tempfile import TemporaryDirectory

from osgeo import gdal, osr
from qgis.PyQt.QtCore import QT_VERSION_STR, PYQT_VERSION_STR
from qgis.analysis import QgsNativeAlgorithms
from qgis.core import (
    Qgis,
    QgsApplication,
    QgsCoordinateReferenceSystem,
    QgsCoordinateTransform,
    QgsPointXY,
    QgsProject,
    QgsProviderRegistry,
    QgsRasterLayer,
    QgsVectorLayer,
)
from qgis.gui import QgsMapCanvas


app = QgsApplication([], True)
app.setPrefixPath(os.environ["QGIS_PREFIX_PATH"], True)
app.initQgis()
print(f"QGIS {Qgis.QGIS_VERSION} | Qt {QT_VERSION_STR} | PyQt {PYQT_VERSION_STR}")
print(f"GDAL {gdal.VersionInfo('RELEASE_NAME')} | PROJ {osr.GetPROJVersionMajor()}.{osr.GetPROJVersionMinor()}.{osr.GetPROJVersionMicro()}")
assert Qgis.QGIS_VERSION.startswith("3.44.16"), Qgis.QGIS_VERSION
assert QT_VERSION_STR.startswith("5."), QT_VERSION_STR

providers = set(QgsProviderRegistry.instance().providerList())
print("Providers:", ", ".join(sorted(providers)))
required = {"memory", "ogr", "gdal", "postgres", "spatialite", "WFS", "wms", "mdal", "virtual", "pdal"}
assert not (required - providers), f"Missing providers: {required - providers}"

canvas = QgsMapCanvas()
app.processingRegistry().addProvider(QgsNativeAlgorithms())
assert app.processingRegistry().algorithmById("native:buffer")

source_crs = QgsCoordinateReferenceSystem("EPSG:4326")
target_crs = QgsCoordinateReferenceSystem("EPSG:3857")
assert source_crs.isValid() and target_crs.isValid()
converter = QgsCoordinateTransform(source_crs, target_crs, QgsProject.instance())
assert abs(converter.transform(QgsPointXY(1, 1)).x() - 111319.49) < 1

with TemporaryDirectory(dir=os.environ["QGIS_TEST_WORKDIR"]) as temp_dir:
    work = Path(temp_dir)
    feature_file = work / "point.geojson"
    feature_file.write_text(
        '{"type":"FeatureCollection","features":[{"type":"Feature","properties":{},'
        '"geometry":{"type":"Point","coordinates":[1,1]}}]}',
        encoding="utf-8",
    )
    vector = QgsVectorLayer(str(feature_file), "point", "ogr")
    assert vector.isValid() and vector.featureCount() == 1
    raster_file = work / "raster.tif"
    dataset = gdal.GetDriverByName("GTiff").Create(str(raster_file), 4, 4, 1)
    dataset.SetGeoTransform([0, 1, 0, 4, 0, -1])
    dataset.GetRasterBand(1).Fill(1)
    dataset = None
    raster = QgsRasterLayer(str(raster_file), "raster", "gdal")
    assert raster.isValid() and raster.bandCount() == 1
    del raster, vector

del canvas, converter
app.exitQgis()
print("Provider, raster, vector, processing, GUI and CRS checks passed.")
