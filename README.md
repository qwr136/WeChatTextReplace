# WeChatTextReplace · TrollFools

## 0.6 图片/GIF 本机显示候选

- 双目标：官方 `com.tencent.xin`、多开版 `com.tencent.wx`，TrollFools 分别注入；微信「插件管理」列表注册版本为 `0.6`。
- 插件主页为「启用双击添加」和「启用图片替换」两个独立开关；点入「词句规则」二级页管理映射。关闭双击开关不关闭已有词句替换。
- 图片开关默认关闭。开启后，对普通图片消息及 GIF 表情包长按微信原菜单，尝试增加「替换」；选一张静态图或 GIF 后，按当前 Bundle + 消息发送方 + 接收方 + 本地消息 ID 映射，只覆盖该消息视图。本功能不修改聊天数据库或发送内容；关闭图片开关会清理当前可见覆盖，重启后再次按映射展示。
- 静态格式支持 PNG/JPEG/HEIC/HEIF；动图支持 GIF。APNG、WebP、非 GIF 多帧容器当前明确拒绝。限制：输入文件≤8 MiB、单图≤512px边长、最多120帧、解码帧总量≤24 MiB、最多32条映射、存储≤64 MiB、动图循环≤120秒；超限拒绝替换，不截断动图。
- 图片资源存放在微信进程自己的 Application Support 私有目录，使用安全文件访问、消息键哈希索引和原子索引提交；不上传图片。
- 微信私有菜单接口只参考本地可核验的旧样本 **8.0.0.34**，与设备微信 **8.0.72** 不同；未取得目标版本 IPA 或运行时 Trace。每个 selector 都先检查完整 method encoding；不兼容时 Hook 安全跳过，菜单项可能不出现。Actions 成功不等于 8.0.72 真机兼容。
- 双击仍覆盖微信窗口区域，按钮/输入框上双击时原手势可能并发；系统键盘独立Window不保证覆盖。

在符合随附锁策略的原生 arm64 Mac 上：

```sh
export DEVELOPER_DIR="$(python3 scripts/toolchain.py select-xcode)"
python3 scripts/toolchain.py prepare
python3 tests/run_tests.py -v
sh tests/run_rules_tests.sh  # 规则原生测试，需要 macOS Xcode
sh tests/run_plugin_manager_tests.sh  # 管理器原生测试，需要 macOS Xcode
./build.sh
python3 tests/verify_dylib.py --project . artifacts/WeChatTextReplace.dylib
```

`prepare` 准备固定来源及 `iPhoneOS16.5.sdk`。`build.sh` 会清除上次同名产物，工具链通过实查后才编译；原生 ad-hoc 签名、本机签名检查和离线 dylib 契约校验均通过后才提交新产物。随附工作流只上传 artifact，不创建 GitHub Release。

`tests/source_checks.py` 提供纯静态接口 `check_project(project, meta) -> list[str]`，不执行项目命令。`tests/verify_dylib.py` 提供 `inspect_dylib(path, manifest=None) -> dict`，返回可 JSON 序列化的证据（含同一次读取计算的 `size`、`sha256`）；无效输入抛出 `ValueError` 或 `OSError`。给出 `--project` 时另外比对 `tweak.json` 中的名称、包名和部署版本；不使用 deb 版本字段。校验只针对此模板生成的单架构设备 dylib，依赖为显式 Apple 系统库/公开框架白名单。扩展需要其他公开框架时，同时审查 SDK install name、编译参数和白名单。CodeDirectory 页哈希不能证明来源或设备信任，源码回归也不代表 Mac 构建、TrollFools 注入或真机行为已验证。

## 当前 0.6 图片/GIF 双版本构建候选（已 Actions 验库）

- 插件管理主页为「启用双击添加」与「启用图片替换」两个独立开关；点「词句规则」进二级页。图片开关关闭时，已挂的覆盖层会清除；关闭双击开关不影响文字映射。
- 图片菜单接入候选定位于微信菜单过滤后的 `BaseMessageCellView.filteredMenuItems:`，不另外 Hook `operationMenuItems` 两个子类。仅在完整 ABI 和消息类/视图容器检查通过时追加「替换」。用户提供截图中的菜单 UI 与目标微信 8.0.72 一致；但私有方法实现证据来自本地旧 binary 8.0.0.34，不等于目标版运行时兼容证明。
- 支持静态 PNG/JPEG/HEIC/HEIF 与 GIF 多帧原始文件；APNG/WebP/其他多帧容器拒绝。上限：输入8MiB、最大边512px、120帧、解码帧24MiB、32条映射、私有媒体目录64MiB、动画总时长120秒。媒体按 App 沙盒目录安全存储及消息身份hash映射；全程不写微信数据库、不改发送内容。
- 源码测试 **27/27** 通过；Actions 原生 GIF decoder **31/31**、媒体映射 Store **26/26**、管理器注册 **3/3**及缺失安全跳过 **1/1**通过；arm64 dylib签名和离线验库成功。
- Actions run `46250483525`，构建源提交 `9b47f4a7735b13aa2ad78966638a701a74c0d3fa`；产物 `WeChatTextReplace-0.6-dual-wechat-image-gif-replacement.dylib`，**210,016B**，SHA-256 `60c9fbaf175c90c1904847d6d261a88f9666e6a64ee0464e27957ee66d0e8dfc`，UUID `f16aeeff-c564-3e4a-9ada-7b7b3889e3a7`，双版本 Bundle、最低 iOS 15.0。
- 真机尚未验收：8.0.72/官方版与多开版的菜单 Hook 是否命中、点击「替换」后相册选择、GIF播放、Cell复用和关闭开关恢复。ABI不兼容时菜单不会出现；构建通过不代表真机可用。
