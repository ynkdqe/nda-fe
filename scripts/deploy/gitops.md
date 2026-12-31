# Phát hành nda-fe qua GitOps

Job production dùng SCM `nda-fe`, nhánh `main`, Script Path `Jenkinsfile.gitops`. Chỉ dùng job này cho nhánh main được tin cậy. Giữ job tắt đến khi duyệt phát hành. Agent Linux cần Bash, Git, awk, Docker Buildx có thể build linux/arm64 và chạy node:22-slim.

## Jenkins Credentials

Job sử dụng ba Secret text. Credential `nda-infra-contents-write` có phạm vi Global. Các job khác trên Jenkins có thể sử dụng token này.

- `docker-registry-user` và `docker-registry-pass` dùng để push GHCR như pipeline cũ. Kiểm tra kiểu credential trước khi chuyển job.
- `nda-infra-contents-write` là token GitHub chỉ cho repo `ynkdqe/nda-infra` với Contents read/write. Nhánh main phải cho phép bot push. Nếu bị chặn, dừng để xem xét quy trình PR. Không dùng lại Deploy Key của Argo CD.

## Kiểm thử tại thư mục gốc nda-fe

Chạy `bash scripts/deploy/test-gitops.sh ../nda-infra` để kiểm tra Git cục bộ, giả lập Docker và render chart. Bỏ đối số cuối để bỏ qua Helm.

## Vận hành

Pipeline ghi nhận SHA hạ tầng trước khi build, push image ARM64, kiểm tra SSO và cập nhật duy nhất `image.tag` trong `charts/nda-fe/values-prod.yaml`. Nếu SHA thay đổi, kiểm tra commit mới trước khi build lại. Không force push.

Push tag mới lên main của nda-infra có thể kích hoạt deploy production ngay. Sau khi Jenkins thành công, kiểm tra revision, trạng thái Synced và Healthy của `nda-fe-prod` trong Argo CD và mở https://admin.gggnda.tech/.

Để quay lại image cũ, revert commit đổi tag trên nda-infra và kiểm tra Argo CD. Nếu muốn quay lại Jenkinsfile SSH, dừng job và tắt Auto Sync cùng Self Heal trước khi chuyển Script Path về `Jenkinsfile`. Chỉ để một bên quản lý Deployment.
