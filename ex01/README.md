# Ex01 - Khởi tạo môi trường phát triển cơ bản với Docker Compose

File đã sửa: [docker-compose.yml](docker-compose.yml). File gốc (lỗi) giữ lại ở [docker-compose.broken.yml](docker-compose.broken.yml) để tái hiện lỗi.

## Nguyên nhân lỗi `Connection refused`

Mỗi container có network namespace riêng. Trong container `backend`, `localhost` (127.0.0.1 / ::1) là chính container `backend`, không phải máy host và không phải container `postgres`. Trong `backend` không có tiến trình nào nghe cổng 5432 nên kết nối bị từ chối ngay (`Connection refused`).

Docker Compose tự tạo một network chung (`<project>_default`) cho mọi service và có DNS nội bộ: tên service (`postgres`) được phân giải ra IP của container đó. Vì vậy Backend phải gọi `postgres:5432`.

Mapping `"5432:5432"` chỉ mở cổng cho máy host, không giúp container khác gọi qua `localhost`.

```mermaid
flowchart LR
  subgraph net["network storex_default (DNS nội bộ của Compose)"]
    B["backend<br/>localhost = chính nó"]
    P["postgres:5432"]
  end
  B -- "jdbc:postgresql://localhost:5432 (sai, Connection refused)" --> B
  B -- "jdbc:postgresql://postgres:5432 (đúng)" --> P
  classDef g fill:#f1f5f9,stroke:#475569,color:#0f172a
  class B,P g
  style net fill:#e2e8f0,stroke:#475569,color:#0f172a
```

## Thay đổi

```diff
-      - SPRING_DATASOURCE_URL=jdbc:postgresql://localhost:5432/storex
+      - SPRING_DATASOURCE_URL=jdbc:postgresql://postgres:5432/storex
```

Thêm (không bắt buộc nhưng nên có): `healthcheck` cho `postgres` bằng `pg_isready` và `depends_on: condition: service_healthy` cho `backend`, để Backend chỉ khởi động khi DB đã nhận kết nối (nếu không, vài lần kết nối đầu vẫn bị refused vì Postgres chưa chạy xong).

Bỏ dòng `version: '3'` vì Compose v2 không dùng nữa (chỉ in cảnh báo).

Image `storex-backend:latest` không có trên Docker Hub nên repo kèm mã nguồn một backend Spring Boot nhỏ ở [backend/](backend/) (Spring Boot 3.5, JDBC + Actuator). Khi khởi động, backend chạy `SELECT version()` và ghi log `Connected to database ...` hoặc `Cannot connect to database ...`.

## Chạy

```bash
docker compose up -d --build
docker compose logs backend | grep "Connected to database"
curl localhost:8080/actuator/health
```

Script [run-demo.sh](run-demo.sh) chạy cả hai trường hợp: file gốc (log `Connection refused` tới `localhost:5432`, `getent hosts` cho thấy `postgres` được DNS phân giải) và file đã sửa (log `HikariPool-1 - Start completed`, `Connected to database jdbc:postgresql://postgres:5432/storex`, health `UP`).

![evidence_01](evidence_01.png)

Môi trường chạy: Ubuntu 24.04 (container `rikkei-lab`, Docker Engine `docker.io` 29.1 + `docker-compose-v2` từ repo Ubuntu). Toàn bộ text trong [run-output.txt](run-output.txt). Ảnh log cũng được đính kèm ở mục Releases của repo.
