# WeChatTextReplace · TrollFools

当前双版本兼容修复尚未构建：同一个 dylib 将同时允许官方版 `com.tencent.xin` 与多开版 `com.tencent.wx`，并分别由 TrollFools 注入。插件管理器入口采用 `WCPluginsMgr` 控制器注册协议；管理器缺失或 ABI 不符时安全跳过。

此前已构建的 `com.tencent.wx` 单版本包不放行官方 Bundle；这次会重新构建双版本包，不要继续把旧包用于官方微信。

显示替换仅挂在 UIKit `UILabel -drawTextInRect:`，渲染时临时替换并恢复文字；消息输入控件和发送接口不处理。普通 UILabel 以及使用 UILabel 绘制的按钮标题可能命中；微信自绘、CoreText、Web 内容、自定义控件和其他绕过路径不保证覆盖，因此不称“全微信文字已覆盖”。替换长度变化可能影响当前 UILabel 的截断和布局；实际运行效果、发送内容差分、设置页入口均未真机验证。

规则为固定字面词句、区分大小写、单次不级联；同位置冲突时较长原词优先，等长按规则顺序；替换词可留空以删除命中词。
在符合随附锁策略的原生 arm64 Mac 上：

```sh
export DEVELOPER_DIR="$(python3 scripts/toolchain.py select-xcode)"
python3 scripts/toolchain.py prepare
python3 tests/run_tests.py -v
sh tests/run_rules_tests.sh  # 需要原生 macOS Xcode
./build.sh
python3 tests/verify_dylib.py --project . artifacts/WeChatTextReplace.dylib
```

`prepare` 准备固定来源及 `iPhoneOS16.5.sdk`。`build.sh` 会清除上次同名产物，工具链通过实查后才编译；原生 ad-hoc 签名、本机签名检查和离线 dylib 契约校验均通过后才提交新产物。随附工作流只上传 artifact，不创建 GitHub Release。

`tests/source_checks.py` 提供纯静态接口 `check_project(project, meta) -> list[str]`，不执行项目命令。`tests/verify_dylib.py` 提供 `inspect_dylib(path, manifest=None) -> dict`，返回可 JSON 序列化的证据（含同一次读取计算的 `size`、`sha256`）；无效输入抛出 `ValueError` 或 `OSError`。给出 `--project` 时另外比对 `tweak.json` 中的名称、包名和部署版本；不使用 deb 版本字段。校验只针对此模板生成的单架构设备 dylib，依赖为显式 Apple 系统库/公开框架白名单。扩展需要其他公开框架时，同时审查 SDK install name、编译参数和白名单。CodeDirectory 页哈希不能证明来源或设备信任，源码回归也不代表 Mac 构建、TrollFools 注入或真机行为已验证。

## 当前验证状态

- 本地源码测试：19/19 通过；包含两个允许 Bundle 的 allowlist 检查和替换任一 ID 必须失败的负向回归。
- 生产源码及管理器测试夹具已编译为 arm64 iOS 目标对象；这不等于 dylib 链接/签名。
- 双版本 Actions、Mac 原生测试、管理器实际加载和两款微信的真机显示仍待验证。
- 之前 run `46144776098` 仅放行 `com.tencent.wx`；不算双版本兼容构建。
