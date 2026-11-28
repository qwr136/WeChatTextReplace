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

## 当前 0.3 已构建候选

- 插件管理器版本升为 `0.3`；双击弹窗开关单独持久化，关闭只停用快捷弹窗，不关闭已有文字替换。
- 会话显示 Hook 已扩展到运行时已加载的 UILabel 子类（ABI 匹配时各自保存并调用原 IMP），可能覆盖走这条 UIKit 路径的消息气泡；未取到微信8.0.72气泡的实际类/运行时证据，不能保证已解决。UITextView、CoreText、Web、自绘及后加载子类仍不保证覆盖。
- 本地源码测试 23/23 通过；全部生产 Objective-C 源码与测试夹具已编译为 arm64 iOS 目标对象。
- Actions run `46159838807` 对提交 `fcdf66cc89b658880bd66387f3951ff85ffe6a30` 成功：源码23/23，规则原生18项、管理器注册3项、管理器缺失安全退出1项；arm64 dylib 编译、签名、验库及上传通过。
- 产物 `WeChatTextReplace-0.3-dual-wechat-quickadd-switch.dylib`：127792B；SHA-256 `c3cf9f5ed69cf841dcef62cd62b1eadea9d21900a9a5365090e7d54a4296091f`; UUID `243c30fd-6e7d-34b1-b27a-1773f2eb8b55`；arm64，最低iOS15.0。
- 真机尚未验证版本显示、开关持久化、气泡是否命中UILabel子类、双击手势竞争和发送差分。双击控件时允许原动作并发是当前设计边界。
