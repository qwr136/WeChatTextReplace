# WeChatTextReplace · TrollFools

双版本目标为官方 `com.tencent.xin` 与多开 `com.tencent.wx`，TrollFools 需分别注入。微信应用窗口内任意位置双击弹出“原词/替换词”快速添加框；开关位于规则页加号旁。双击不取消原触摸且与微信手势同时识别，因此按钮、消息气泡或输入区的原操作可能同时发生；系统键盘独立窗口不保证覆盖。历史消息只在本机显示替换，不写聊天数据库、不改发送内容。

显示路径对 UILabel 及启动时已加载且自行实现标准 `drawTextInRect:`、ABI 匹配的 UILabel 子类临时替换并在绘制后恢复；自绘、CoreText、Web、UITextView 或之后才加载的子类不保证覆盖。文本长度变化可能影响截断与布局。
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

## 当前 0.4 气泡延迟子类重扫候选

- 管理器版本显示 `0.4`；双击开关与原规则替换保持独立。
- UILabel Hook 在页面出现、窗口显示与 App 激活时会重扫新加载的 UILabel 子类；只接 ABI 匹配 `drawTextInRect:` 的类，按子类保存并转发原 IMP；类列表扩容不稳定时安全退出。
- 本地源码测试 23/23 通过；全部生产 Objective-C 源码与测试夹具已编译为 arm64 iOS 目标对象。
- Actions run `46163896801` 对提交 `69e59b497e5f6a41b692d490728bbe0cba2f1af6` 成功：源码23/23，原生规则18项、管理器注册3项、缺管理器安全跳过1项；arm64 dylib编译/签名/验库通过。
- 0.4 产物 `WeChatTextReplace-0.4-dual-wechat-late-label-rescan.dylib`：128560B；SHA-256 `20ccd1296b88a0c8da4f5742e31f0e0ac913bc037ba8fae731066df916716b42`；UUID `3d146e42-bef2-33c5-b59d-65fed71150ff`；arm64，最低 iOS 15.0。
- 真机尚未验证气泡路径是否命中新扫描子类、版本显示、开关持久化、双击手势竞争和发送差分；不能把 0.4 Actions 通过说成气泡已修复。
