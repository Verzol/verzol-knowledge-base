# Verzol

Verzol là cún xanh mắt ngố, tai hồng lớn và đeo cà vạt sọc. Bộ này chứa ảnh minh họa, avatar, sprite riêng, hoạt ảnh chạy sẵn và gói nhập Orca.

## Chọn file theo mục đích

| Muốn dùng cho | Mở file hoặc thư mục |
| --- | --- |
| Mascot cầm chuột sát miệng, đủ hai chân và đuôi | [Verzol-cam-chuot-toan-than.png](mascot/Verzol-cam-chuot-toan-than.png) |
| Mascot đứng để đặt vào slide, banner hoặc sticker | [Verzol-toan-than.png](mascot/Verzol-toan-than.png) |
| So sánh chính diện, góc ¾ và dáng cầm chuột | [Verzol-ba-tu-the.png](mascot/Verzol-ba-tu-the.png) |
| Ảnh đại diện | [Avatar toàn thân cầm chuột, nền xanh nhạt](avatars/Verzol-avatar.png) để tự crop và [avatar cận mặt](avatars/Verzol-avatar-cam-chuot.png) |
| Xem nhanh tất cả tư thế động | [Verzol-xem-tat-ca.webp](animations/Verzol-xem-tat-ca.webp) |
| Dùng một hoạt ảnh chạy lặp | `animations/` có 11 WebP trong suốt theo từng trạng thái |
| Tạo hoạt ảnh trong game, web hoặc app | `sprites/frames/` có 44 PNG và [index.json](sprites/index.json) có thứ tự, thời lượng, tọa độ |
| Nhập pet vào Orca | `orca/Verzol.codex-pet/` |
| Dựng lại hoặc chỉnh sprite từ ảnh nguồn | `sources/` có bốn sheet gốc và logo tham chiếu |

Hai ảnh mascot toàn thân là PNG 1254 × 1254 px có nền trong suốt. Avatar chính là ảnh toàn thân cầm chuột 1254 × 1254 px trên nền xanh nhạt, giữ cả tai, chân và đuôi để anh tự crop. Avatar cận mặt cùng kích thước và có khoảng trống để cắt tròn.

## Nhập Orca

1. Giải nén `Verzol.zip`.
2. Mở **Pet menu** trên thanh trạng thái Orca và chọn **Import .codex-pet bundle…**.
3. Chọn thư mục `orca/Verzol.codex-pet` hoặc `pet.json` bên trong. Orca đọc ảnh từ `spritesheet.png` cùng thư mục.
4. Chọn **Verzol** trong Pet menu nếu cần.

Orca dùng các trạng thái mà phiên bản đang cài ánh xạ theo sự kiện. Cả 11 hoạt ảnh đều có file WebP riêng để xem và dùng bên ngoài Orca.

## Bố cục và nhịp hoạt ảnh

Atlas PNG trong gói Orca có kích thước 768 × 2288 px, gồm 4 cột và 11 hàng. Mỗi khung là 192 × 208 px. Một hàng tương ứng với một trạng thái. Đọc từ trái sang phải, bắt đầu ở khung `00.png`. Các tọa độ `x` và `y` trong index tính từ góc trên trái của atlas.

Dùng các file PNG ở nguyên kích thước khi dựng animation để giữ khoảng đệm và vị trí nhân vật qua từng khung. Các trường `durationMs` là thời gian giữ từng khung. Các đường dẫn trong index tính từ thư mục `Verzol`.

| Trạng thái | Khung | Thời lượng từng khung (ms) | Cả vòng |
| --- | ---: | --- | ---: |
| Đứng chờ và chớp mắt (idle) | 4 | 2400 / 450 / 140 / 650 | 3640 ms |
| Chạy sang phải (running-right) | 4 | 140 / 140 / 140 / 140 | 560 ms |
| Chạy sang trái (running-left) | 4 | 140 / 140 / 140 / 140 | 560 ms |
| Vẫy tay (waving) | 4 | 350 / 160 / 200 / 350 | 1060 ms |
| Nhảy vui (jumping) | 4 | 200 / 140 / 180 / 320 | 840 ms |
| Bối rối, đổ mồ hôi (failed) | 4 | 500 / 280 / 300 / 800 | 1880 ms |
| Ngồi chờ (waiting) | 4 | 1200 / 750 / 150 / 1000 | 3100 ms |
| Ôm chuột máy tính làm việc (running) | 4 | 400 / 220 / 400 / 220 | 1240 ms |
| Hoàn thành, cười và vẫy đuôi (review) | 4 | 800 / 350 / 180 / 800 | 2130 ms |
| Suy nghĩ, chống cằm (thinking) | 4 | 900 / 600 / 600 / 900 | 3000 ms |
| Cuộn tròn ngủ (sleeping) | 4 | 900 / 1000 / 1000 / 900 | 3800 ms |

## Tạo biến thể sau này

Đính kèm một trong hai ảnh mascot toàn thân để làm mẫu. Thêm ảnh ba tư thế nếu cần đổi góc nhìn. Khi dùng logo gốc làm tham chiếu, lấy màu và khuôn mặt từ logo và lấy tỷ lệ toàn thân từ ảnh mascot.

Giữ tai lớn lòng hồng, mắt tròn hơi lệch, vệt lông trắng từ trán xuống mõm, lông xanh cobalt, viền xanh đậm, cà vạt sọc chéo, chân ngắn và đuôi chóp trắng. Có thể đổi biểu cảm, đạo cụ, phông nền và hành động theo mục đích.

> Dùng ảnh đính kèm làm mẫu nhân vật Verzol. Giữ khuôn mặt, màu lông, tai hồng, cà vạt sọc và tỷ lệ chibi. Vẽ Verzol [hành động] trong [bối cảnh], theo nét cartoon 2D của mẫu. Xuất PNG nền trong suốt nếu cần ghép hình.

Ảnh minh họa được tạo bằng ImageGen tích hợp. [Prompt ảnh toàn thân cầm chuột](sources/prompt-toan-than-cam-chuot.md) và [prompt các sheet sprite](sources/prompt-sprites.md) nằm trong thư mục nguồn. [Prompt avatar toàn thân](sources/prompt-avatar-toan-than.md) dùng ảnh mascot cầm chuột làm mẫu.
