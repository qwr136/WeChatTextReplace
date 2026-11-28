# WeChatTextReplace 双 Bundle 兼容状态

- 插件：WeChatTextReplace 0.1，`com.minis.wechattextreplace`，作者 Xiaofei。
- 用户确认需同时适配官方微信 `com.tencent.xin` 和多开版 `com.tencent.wx`；同一 arm64 TrollFools dylib，TrollFools 分别注入到两个 App。
- `tweak.json.bundle` 保持主目标 `com.tencent.wx`，新增 `compatible_bundles: ["com.tencent.xin"]`；Entry 对 Bundle ID 精确 allowlist，nil/其他 ID 立即返回。两端共享插件逻辑，但各自 App 沙盒 `NSUserDefaults` 独立。
- 插件设置入口通过 `WCPluginsMgr.registerControllerWithTitle:version:controller:` 注册，管理器类/selector ABI 动态校验；没安装管理器时安全跳过。
- 本地源码测试19/19通过、doctor通过；生产与原生测试 Objective-C 源码交叉编译arm64 iOS目标对象通过。Actions/新 dylib/真机未验证。
- 官方 Bundle ID 源自用户确认和 Apple Lookup；多开 Bundle ID 用户确认。不要把之前仅`com.tencent.wx`的run46144776098产物冒充双版本包。
