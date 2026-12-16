# Kubernetes cục bộ

Dùng Docker Desktop ở chế độ Linux containers, kind v0.33.0 và kubectl v1.36. Chạy lệnh PowerShell từ thư mục gốc của repo.

```powershell
$env:DOCKER_CONTEXT = 'desktop-linux'
rtk proxy kind create cluster --name luyen-tranh --config k8s/kind.yaml --kubeconfig k8s/.env.kubeconfig --wait 180s
rtk proxy powershell -NoProfile -File k8s/deploy.ps1
```

Khi cụm đã tồn tại, chạy lại `k8s/deploy.ps1` để build image, chạy migration EF Core và cập nhật ứng dụng. Script kiểm tra trang đăng nhập, API health và thư viện sau khi các pod sẵn sàng.

- Web và API dùng [http://127.0.0.1:18080](http://127.0.0.1:18080).
- Mailpit nhận mã xác thực thử tại [http://127.0.0.1:18025](http://127.0.0.1:18025).
- PostgreSQL dùng PVC `data-db-0`. Mật khẩu và khóa ký JWT sinh ngẫu nhiên trong Secret của namespace `luyen-tranh`.

```powershell
rtk proxy kubectl --kubeconfig k8s/.env.kubeconfig -n luyen-tranh get pods,svc,pvc
```

Xóa cụm sẽ mất dữ liệu thử trong PVC. Sao lưu dữ liệu cần giữ trước khi xóa.
