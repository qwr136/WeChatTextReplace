# WeChatTextReplace 双 Bundle 兼容状态

- 插件：WeChatTextReplace 0.1，`com.minis.wechattextreplace`，作者 Xiaofei。
- 用户确认需同时适配官方微信 `com.tencent.xin` 和多开版 `com.tencent.wx`；同一 arm64 TrollFools dylib，TrollFools 分别注入到两个 App。
- `tweak.json.bundle` 保持主目标 `com.tencent.wx`，新增 `compatible_bundles: ["com.tencent.xin"]`；Entry 对 Bundle ID 精确 allowlist，nil/其他 ID 立即返回。两端共享插件逻辑，但各自 App 沙盒 `NSUserDefaults` 独立。
- 插件设置入口通过 `WCPluginsMgr.registerControllerWithTitle:version:controller:` 注册，管理器类/selector ABI 动态校验；没安装管理器时安全跳过。
## 最终交付状态
- 双版本源码提交：`e480449cb19b4a2b598b39914b9742e50ed8d590`；Actions run `46147548766` 全部成功。
- macOS原生测试：固定规则18项、插件管理器注册3项、管理器缺失安全跳过1项通过；来源测试19/19通过。
- dylib：`WeChatTextReplace-0.1-dual-wechat.dylib`，119664B，SHA-256 `532fc3ceeae1fa6998a5a392b2db51656d4e0b0d246fe6bbe937ed69748271e9`，UUID `716bd978-b72a-38db-b610-eddce9065904`；arm64/iOS最低15.0，仅依赖Apple系统库；本地再次验库通过。
- 二进制字符串确认含`com.tencent.xin`、`com.tencent.wx`、`WCPluginsMgr`和注册selector。
- 两个微信版本的TrollFools实际注入、插件管理器实际加载/列表显示、点击打开编辑器均未真机验收；勿将构建通过声称为手机已可用。
- 旧run `46144776098` 只放行多开版，不能替代本双版本包。
