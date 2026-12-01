# Đánh giá CAR35 trên ảnh thực địa

Dùng ảnh toàn cảnh chụp trên đường ở Việt Nam để so sánh checkpoint đang phục vụ với ứng viên mới. Giữ bộ test thực địa riêng khỏi CAR35, VR-TSD và các nguồn đã dùng để train hoặc chọn cấu hình. Báo cáo rõ số ảnh, số bbox và các lớp thiếu mẫu.

## Thu thập và gán nhãn

- Ưu tiên giới hạn tốc độ 40, 50, 60, 70 và 80. Chụp cả biển nhỏ, góc lệch, cảnh thiếu sáng, biển bị che và ảnh không có biển trong taxonomy. Chụp khi đứng yên hoặc từ ghế phụ.
- Giữ ảnh gốc. Ghi một dòng metadata cho mỗi ảnh với đường dẫn, địa điểm, phiên chụp và mã biển vật lý. Giữ ảnh cùng biển hoặc cùng cảnh trong một split và kiểm tra ảnh gần trùng trước khi chia.
- Dùng tên và thứ tự trong `data.yaml` của bộ CAR35 đã chuẩn bị. Gán bbox sát mép biển. Kiểm tra tất cả biển thuộc CAR35 trong mỗi ảnh được giữ. Dùng file nhãn rỗng cho ảnh đã xác minh không có biển thuộc taxonomy.
- Dùng validation để chọn checkpoint, kích thước ảnh và ngưỡng. Giữ test cố định sau khi chốt split. Lớp vắng trong validation hoặc test cần được ghi là chưa đánh giá.

## Chuẩn bị dataset và chạy đánh giá

Dùng [pipeline local](local_vietnam_pipeline.md) để audit nguồn, duyệt mapping nhãn và chuẩn bị YOLO dataset có manifest. Trong plan, bảo toàn thứ tự 35 tên lớp của checkpoint và dùng tên/nhãn đã duyệt. Đặt dữ liệu dưới thư mục dữ liệu riêng như `data/field/` và giữ ảnh, metadata và trọng số ngoài Git.

Sau khi chuẩn bị, chạy từ thư mục gốc của repo với Python đã cài `training/requirements.txt`.

```powershell
$checkpoint = 'D:\models\car35\best.pt'  # Thay bằng đường dẫn checkpoint thực tế.
python -m scripts.local_detection_pipeline validate --data data/field/pilot_v1/data.yaml
python -m scripts.local_detection_pipeline evaluate --data data/field/pilot_v1/data.yaml --model $checkpoint --split val --imgsz 640 --batch 8 --device 0 --output runs/field_v4_val
```

Chạy lại với từng checkpoint trên cùng split, cùng thiết lập và thư mục kết quả riêng. Chạy `--split test` sau khi chọn xong cấu hình bằng validation. Dùng `--device cpu` nếu máy không có GPU phù hợp.

Giữ `pipeline_report.json`, checksum checkpoint/manifest và các biểu đồ đánh giá. So sánh mAP tổng, precision/recall riêng theo lớp, số nhầm 50 với 60 và số nhận nhầm trên ảnh âm tính. Các số tổng do Ultralytics báo cáo có cách chọn ngưỡng riêng. Khi báo cáo theo ngưỡng phục vụ của API, tính chỉ số tại đúng ngưỡng đó và ghi kèm tiêu chí IoU.
