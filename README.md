# WeChatTextReplace · TrollFools

双版本目标为官方 `com.tencent.xin` 与多开 `com.tencent.wx`，TrollFools 需分别注入。微信应用窗口内任意位置双击会弹出“原词/替换词”快速添加框；识别器不取消原触摸并与微信原有手势同时识别，因此双击按钮、消息气泡或输入区时，原控件行为也可能同时发生。系统键盘等独立窗口不保证能接收此手势。历史消息仅经 UIKit `UILabel` 路径本机显示替换，不写聊天数据库、不改变发送内容。
显示替换仅挂在 UIKit `UILabel -drawTextInRect:`，渲染时临时替换并恢复文字；消息输入控件和发送接口不处理。普通 UILabel 以及使用 UILabel 绘制的按钮标题可能命中；微信自绘、CoreText、Web 内容、自定义控件和其他绕过路径不保证覆盖，因此不称“全微信文字已覆盖”。替换长度变化可能影响当前 UILabel 的截断和布局；实际运行效果、发送内容差分、设置页入口均未真机验证。

规则为固定字面词句、区分大小写、单次不级联；同位置冲突时较长原词优先，等长按规则顺序；替换词可留空以删除命中词。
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

## 当前 0.3 修复候选状态

- 插件管理器注册版本升为 `0.3`；双击弹窗开关单独持久化，关闭只停用快捷弹窗，不关闭已有文字替换。
- UILabel Hook 已扩展到启动时已加载、且自身覆盖 `drawTextInRect:` 并通过完整 ABI 检查的 UILabel 子类；各子类使用独立 IMP 闭包转发原实现。这可能覆盖会话气泡的 UILabel 子类，但不能证明该微信气泡实际走此接口；UITextView/CoreText/Web/自绘路径仍不覆盖。
- 本地源码测试23/23通过；生产代码和测试夹具arm64 iOS目标对象编译通过。
- 当前双击范围是窗口级任意应用区域；双击按钮、输入区或消息气泡时，原操作可能与添加框并发，系统键盘等独立窗口不保证覆盖。
- 历史聊天显示只改视图文本，不修改数据库或发送内容；非 UILabel 或未匹配 ABI 的渲染路径仍可能不替换。
- 官方/多开真机气泡覆盖、版本显示、弹窗开关运行效果均待 Actions 与设备验收。
