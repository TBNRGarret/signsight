import sys
from types import SimpleNamespace

import pytest
from PIL import Image, ImageDraw, ImageFont

pytest.importorskip('cv2')
pytest.importorskip('numpy')

SIGN_BOX = (60, 20, 240, 200)


def speed_sign(speed, size=(300, 220)):
    image = Image.new('RGB', size, (90, 140, 90))
    draw = ImageDraw.Draw(image)
    draw.ellipse(SIGN_BOX, fill=(210, 30, 30))
    draw.ellipse((82, 42, 218, 178), fill=(245, 245, 245))
    draw.text((150, 110), str(speed), font=ImageFont.load_default(size=72), fill=(15, 15, 15),
              anchor='mm', stroke_width=2, stroke_fill=(15, 15, 15))
    return image


@pytest.mark.parametrize('speed', [40, 60, 70, 80])
def test_reader_identifies_clear_close_up_speed_signs(speed):
    from ai_engine.speed_reader import read_speed
    assert read_speed(speed_sign(speed), SIGN_BOX) == speed


def test_reader_abstains_on_small_blank_or_non_speed_crops():
    from ai_engine.speed_reader import read_speed
    assert read_speed(speed_sign(60), (100, 60, 130, 90)) is None  # below the readable size
    assert read_speed(Image.new('RGB', (200, 200), (240, 240, 240)), (10, 10, 190, 190)) is None
    assert read_speed(speed_sign(120), SIGN_BOX) is None  # unsupported three-digit sign
    assert read_speed(speed_sign(50), SIGN_BOX) in (50, None)  # never another speed


class Tensor:
    def __init__(self, values): self.values = values
    def cpu(self): return self
    def tolist(self): return self.values


def fake_detector(tmp_path, monkeypatch, outputs):
    """Legacy-taxonomy detector whose fake model returns ``outputs[imgsz]`` (None = primary pass)."""
    from ai_engine.config import CLASS_MAPPING
    from ai_engine.detection import YoloDetector
    weights = tmp_path / 'best.pt'; weights.write_bytes(b'synthetic checkpoint')
    calls = []

    class Model:
        task = 'detect'
        names = {k: v['qcvn_code'] for k, v in CLASS_MAPPING.items()}  # 0 = P.127 (50), 1 = P.127 (60)
        def __init__(self, *args, **kwargs): pass
        def predict(self, **kwargs):
            assert kwargs['conf'] == .35 and kwargs['max_det'] == 25
            calls.append(kwargs.get('imgsz'))
            boxes, scores, classes = outputs.get(kwargs.get('imgsz'), ([], [], []))
            return [SimpleNamespace(boxes=SimpleNamespace(xyxy=Tensor(boxes), conf=Tensor(scores), cls=Tensor(classes)))]

    monkeypatch.setitem(sys.modules, 'ultralytics', SimpleNamespace(YOLO=Model))
    return YoloDetector(weights, confidence=.35), calls

def test_large_sign_missed_at_training_scale_is_recovered_by_downscaled_pass(tmp_path, monkeypatch):
    image = Image.new('RGB', (300, 220), (90, 140, 90))
    detector, calls = fake_detector(tmp_path, monkeypatch, {
        None: ([[5, 5, 20, 20]], [.8], [5.]),
        416: ([[60, 20, 240, 200], [6, 6, 21, 21], [250, 10, 262, 22]], [.9, .7, .6], [5., 5., 5.]),
    })
    result = detector.predict(image)
    assert calls == [None, 416]
    boxes = [p.bbox for p in result.predictions]
    # Primary box kept; the large close-up box added; a small second-pass box is not.
    assert boxes == [(60., 20., 240., 200.), (5., 5., 20., 20.)]  # ordered by score


def test_speed_digits_correct_the_label_for_a_readable_sign(tmp_path, monkeypatch):
    detector, _ = fake_detector(tmp_path, monkeypatch, {None: ([list(SIGN_BOX)], [.6], [0.])})
    result = detector.predict(speed_sign(60))
    (prediction,) = result.predictions
    # The checkpoint's own output (index 0 = P.127 (50)) stays as provenance; only the catalog label changes.
    assert prediction.model_class_id == 0 and prediction.predicted_class == 1
    assert prediction.confidence == .6
