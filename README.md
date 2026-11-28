# WeChatTextReplace · TrollFools

双版本目标为官方 `com.tencent.xin` 与多开 `com.tencent.wx`，TrollFools 需分别注入。微信应用窗口内任意位置双击弹出“原词/替换词”快速添加框；开关位于规则页加号旁。双击不取消原触摸且与微信手势同时识别，因此按钮、消息气泡或输入区的原操作可能同时发生；系统键盘独立窗口不保证覆盖。历史消息只在本机显示替换，不写聊天数据库、不改发送内容。

当前 0.5 回退候选保留基础 `UILabel -drawTextInRect:` 显示替换和列表预览，不再 Hook UILabel 子类，也不做延迟类扫描。规则仍只作用于本机显示，不写聊天数据库、不改发送；因此会话气泡如果依赖子类专属绘制，可能仍显示原文。这次按你的要求回退掉 0.3/0.4 为聊天气泡添加的代码。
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

## 当前 0.5 回退候选（撤销气泡子类扩展）

- 保留双版本 `com.tencent.xin`/`com.tencent.wx`、`WCPluginsMgr` 插件管理入口、规则编辑、双击添加和加号旁开关。
- 移除 0.3/0.4 为会话气泡增加的 UILabel 子类专属 Hook、类扫描和延迟重扫；保留基础 UILabel 显示替换，列表预览仍可能替换。0.5 尚待 Actions 构建，当前没有回退版 dylib。
- 不改聊天数据库、不改发送内容。会话气泡若需要子类专属绘制，回退后仍不会被替换；这是用户指定的源码回退范围。
- 插件管理器版本升至0.5；本地回归和 arm64 编译完成后需再触发 Actions，真机未验证。不得用旧0.4包冒充本回退候选。
- 旧 0.4 候选记录：Actions run `46163896801`，SHA-256 `20ccd1296b88a0c8da4f5742e31f0e0ac913bc037ba8fae731066df916716b42`。不要把旧0.4包冒充本回退候选。
