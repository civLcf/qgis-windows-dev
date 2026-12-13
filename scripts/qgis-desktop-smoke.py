import json
import os
from pathlib import Path

from qgis.PyQt.QtCore import QTimer
from qgis.core import Qgis, QgsProject
from qgis.utils import iface


def record_result():
    valid_layers = {
        layer.name(): layer.featureCount()
        for layer in QgsProject.instance().mapLayers().values()
        if layer.isValid() and layer.providerType() == "ogr"
    }
    result = {
        "version": Qgis.version(),
        "window_visible": iface.mainWindow().isVisible(),
        "window_title": iface.mainWindow().windowTitle(),
        "vector_features": valid_layers,
    }
    destination = Path(os.environ["QGIS_DESKTOP_TEST_RESULT"])
    temporary = destination.with_suffix(".tmp")
    temporary.write_text(json.dumps(result, ensure_ascii=False, indent=2), encoding="utf-8")
    temporary.replace(destination)


QTimer.singleShot(250, record_result)
