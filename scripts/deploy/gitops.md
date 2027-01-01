# Phát hành nda-fe qua GitOps

Job production dùng SCM `nda-fe`, nhánh `main`, Script Path `Jenkinsfile.gitops`. Chỉ dùng job này cho nhánh main được tin cậy. Khi job đang bật, push lên `main` có thể phát hành ngay lên production. Agent Linux cần Bash, Git, awk, Docker Buildx có thể build linux/arm64 và chạy node:22-slim.

## Jenkins Credentials

Job sử dụng ba Secret text. Credential `nda-infra-contents-write` có phạm vi Global. Các job khác trên Jenkins có thể sử dụng token này.

- `docker-registry-user` và `docker-registry-pass` dùng để push GHCR như pipeline cũ. Kiểm tra kiểu credential trước khi chuyển job.
- `nda-infra-contents-write` là token GitHub chỉ cho repo `ynkdqe/nda-infra` với Contents read/write. Nhánh main phải cho phép bot push. Nếu bị chặn, dừng để xem xét quy trình PR. Không dùng lại Deploy Key của Argo CD.

## Cache Buildx

Jenkins đặt `BUILDX_CACHE_MODE=local` cho builder `nda-fe-builder`. Buildx tự giữ cache theo từng máy, vẫn push image phát hành lên GHCR. Lần đầu trên agent mới hoặc sau khi dọn cache sẽ cài lại dependency. Khi dùng agent tạm thời, đặt `BUILDX_CACHE_MODE=registry` để đọc và ghi cache GHCR `prod-latest-buildcache` như trước. Đây cũng là mặc định khi gọi script trực tiếp.

Dockerfile cài dependency trước khi chép toàn bộ source. Bước này phụ thuộc vào các `package.json`, lockfile, cấu hình pnpm và source dùng để chạy `postinstall`. Nếu thêm workspace có script `stub`, kiểm tra và bổ sung source cần thiết trước `pnpm install`. Khi chỉ sửa giao diện trên cùng builder, kiểm tra dòng `pnpm install` trong log có trạng thái `CACHED` và Vite vẫn chạy lại.

## Kiểm thử tại thư mục gốc nda-fe

Chạy `bash scripts/deploy/test-gitops.sh ../nda-infra` để kiểm tra Git cục bộ, giả lập Docker và render chart. Bỏ đối số cuối để bỏ qua Helm.

## Vận hành

Pipeline ghi nhận tree hash của `charts/nda-fe` trên nda-infra trước khi build, push image ARM64, kiểm tra SSO và cập nhật duy nhất `image.tag` trong `charts/nda-fe/values-prod.yaml`. Commit chỉ thay đổi ứng dụng khác, như deploy BE, không chặn phát hành. Nếu bên khác push trước, script clone và kiểm tra lại từ đầu, tối đa 3 lần. Nếu `charts/nda-fe` thay đổi trong lúc build, kiểm tra commit mới trước khi build lại. Không force push.

Push tag mới lên main của nda-infra có thể kích hoạt deploy production ngay. Sau khi Jenkins thành công, kiểm tra revision, trạng thái Synced và Healthy của `nda-fe-prod` trong Argo CD và mở https://admin.gggnda.tech/.

Để quay lại image cũ, revert commit đổi tag trên nda-infra và kiểm tra Argo CD. Nếu muốn quay lại Jenkinsfile SSH, dừng job và tắt Auto Sync cùng Self Heal trước khi chuyển Script Path về `Jenkinsfile`. Chỉ để một bên quản lý Deployment.
