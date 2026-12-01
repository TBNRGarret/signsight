from types import SimpleNamespace

import pytest
from PIL import Image

from ai_engine.config import CLASS_MAPPING


NAMES = [entry['qcvn_code'] for _, entry in sorted(CLASS_MAPPING.items())]


@pytest.mark.parametrize('confidence', [.25, .65])
def test_detector_adapter_enforces_taxonomy_and_returns_pixel_boxes(tmp_path,monkeypatch,confidence):
    import sys
    from ai_engine.detection import YoloDetector, DetectorUnavailable
    weights = tmp_path/'detector.pt'; weights.write_bytes(b'adapter test fixture')
    class Tensor:
        def __init__(self,values): self.values = values
        def cpu(self): return self
        def tolist(self): return self.values
    class Model:
        task = 'detect'
        names = dict(enumerate(NAMES))
        def __init__(self,*args,**kwargs): pass
        def predict(self,**kwargs):
            assert kwargs['conf'] == confidence and kwargs['max_det'] == 25
            return [SimpleNamespace(boxes=SimpleNamespace(xyxy=Tensor([[-1,2,101,40],[40,5,90,75]]),
                                                          conf=Tensor([.9,.6]),cls=Tensor([0.,9.])))]
    monkeypatch.setitem(sys.modules,'ultralytics',SimpleNamespace(YOLO=Model))
    detector = YoloDetector(weights, confidence=confidence)
    result = detector.predict(Image.new('RGB',(100,80)))
    assert len(result.predictions) == 2 and result.predictions[0].bbox == (0.,2,100,40)
    assert result.predictions[1].predicted_class == 9
    assert detector.status()['ready'] is True
    Model.names = {0:'person'}
    wrong = YoloDetector(weights)
    with pytest.raises(DetectorUnavailable,match='taxonomy'):
        wrong.predict(Image.new('RGB',(100,80)))
    assert wrong.status()['reason'] == 'taxonomy_mismatch'


@pytest.mark.parametrize('confidence', [0, -.1, 1.1, float('nan'), float('inf')])
def test_detector_rejects_invalid_confidence(tmp_path, confidence):
    from ai_engine.detection import YoloDetector
    with pytest.raises(ValueError, match='confidence'):
        YoloDetector(tmp_path/'weights.pt', confidence=confidence)


def test_api_confidence_setting_reaches_detector(tmp_path, monkeypatch):
    from backend.app.core.settings import Settings
    from backend.app.db.database import make_engine
    from backend.app.main import create_app
    assert Settings().yolo_confidence == .65
    monkeypatch.setenv('SIGNSIGHT_YOLO_CONFIDENCE', '0.42')
    settings = Settings.from_env()
    assert settings.yolo_confidence == .42
    engine = make_engine(f"sqlite:///{tmp_path/'settings.db'}")
    try:
        app = create_app(engine, settings)
        assert app.state.detector.confidence == .42
    finally:
        engine.dispose()


@pytest.mark.parametrize('confidence', ['0', '-0.1', '1.1', 'nan', 'inf'])
def test_api_rejects_invalid_confidence_setting(monkeypatch, confidence):
    from backend.app.core.settings import Settings
    monkeypatch.setenv('SIGNSIGHT_YOLO_CONFIDENCE', confidence)
    with pytest.raises(ValueError, match='confidence'):
        Settings.from_env()


def test_detector_configuration_prepares_an_explicit_writable_settings_directory(tmp_path, monkeypatch):
    from ai_engine.detection import configure_ultralytics
    config = tmp_path / "fresh-checkout" / "yolo-settings"
    monkeypatch.setenv("YOLO_CONFIG_DIR", str(config))
    monkeypatch.delenv("YOLO_AUTOINSTALL", raising=False)
    configure_ultralytics()
    assert config.is_dir(), "A new checkout must not fall back to writing Ultralytics/ into source"
    import os
    assert os.environ["YOLO_AUTOINSTALL"] == "false"
