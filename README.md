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

## 当前 0.6 源码候选状态

- 本地源码门禁：`tests/run_tests.py` **26/26 通过**，包括设置主页开关、规则二级页、微信原长按菜单追加“替换”、安全消息键和不写数据库/发送路径的静态契约。
- 11 个生产 Objective-C `.m` 文件编译为 **arm64 iOS Mach-O 目标对象通过**；这是交叉编译，不是链接/签名或真机验证。
- Images/GIF 适配候选只接微信 `BaseMessageCellView.filteredMenuItems:` 过滤结果，并运行时校验菜单/图片布局/复用方法完整 ABI；来自本地 WeChat **8.0.0** 旧二进制证据（NSBundle `com.tencent.xin`，版本8.0.0.34），不是用户目标 **8.0.72** 的直接证明。0.6 源码没有当前8.0.72 IPA/Trace。
- 适配目标含官方 `com.tencent.xin` 和多开 `com.tencent.wx`，但两种 Bundle 菜单方法存在/ABI、图片与动图真实挂载类尚未真机核对；未知或不匹配会fail-safe不追加“替换”，不冒险猜Hook。
- 当前会话尚未执行macOS原生媒体解码/存储运行测试，也尚无本次 Actions 或0.6 `.dylib`；真机相册选择、普通图片/GIF显示、关闭开关恢复与复用安全均未验收。
- 明确保留风险：双击输入区可能与原微信手势并发；媒体支持限静态 PNG/JPEG/HEIC/HEIF 和 GIF（APNG/WebP/其他多帧拒绝）；资源上限详见前文。
