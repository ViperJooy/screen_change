# ScreenChange 隐私政策 — 静态页面

把这两个文件直接复制到你自己的 HTTPS 服务器即可。

## 文件

- `privacy.html` — 隐私政策正文（App Store Connect / 应用内"隐私政策"菜单会指向这里）
- `index.html` — 根路径自动跳转到 `privacy.html`

## 部署方式（任选其一）

- **自己的 VPS / 虚拟主机**：把这两个文件放到站点根目录即可，例如 Nginx 站点根下的 `privacy.html` 与 `index.html`。
- **对象存储 / CDN**：阿里云 OSS、腾讯云 COS、AWS S3 + CloudFront、七牛云、又拍云等都能直接当静态站点托管；上传后开启"静态网站托管"，把 `index.html` 设为默认首页，`privacy.html` 作为隐私政策页面。

## 发布前必改

打开 `privacy.html`，把这一行的邮箱替换成你的真实支持邮箱：

```html
<a href="mailto:support@example.com">support@example.com</a>
```

## 发布后

1. 浏览器访问 `https://你的域名/privacy.html` 确认能正常打开且为 HTTPS。
2. 把这个 URL 填到：
   - App Store Connect → App Privacy → Privacy Policy
   - App 内"隐私政策"菜单（Build 时通过环境变量 `PRIVACY_POLICY_URL` 注入）
3. HTTPS 由你的服务器 / CDN / 证书负责；Apple 不会强制要求特定的部署平台。

## 本地预览

```bash
cd docs/privacy-site
python3 -m http.server 8000
# 浏览器访问 http://localhost:8000/privacy.html
```
