# WeChatTextReplace · TrollFools

## 0.71 功能范围

- 目标：官方微信 `com.tencent.xin` 与多开版 `com.tencent.wx`；同一 arm64 dylib 需在 TrollFools 分别注入。插件管理器入口版本 0.71。
- 设置页保留「启用双击添加」和「词句规则」，新增独立的「启用长按添加」开关，默认关闭。双击偏好与规则数据键不变。
- 开启长按后，尝试对微信界面聊天消息之外的普通单行文字长按；弹出添加词句窗口，将整条原文填入可编辑的「原词」。保存只新增插件本地显示规则，不写微信聊天数据库、不改发送内容。
- 命中可用文字时，插件长按优先弹窗，并可能取代该文字所在界面的微信原生长按菜单；普通点击不取消。聊天消息/输入控件/插件自身界面和无法可靠定位的富文本、多行、缩放标签会跳过。
- 0.6 的图片/GIF 开关、图片长按示例、媒体私有 Hook、媒体存储与解码源码已从当前工程移除。历史 0.6 构建产物不代表 0.71。

## 构建与验库

在符合随附锁策略的原生 arm64 Mac 上：

```sh
export DEVELOPER_DIR="$(python3 scripts/toolchain.py select-xcode)"
python3 scripts/toolchain.py prepare
python3 tests/run_tests.py -v
sh tests/run_rules_tests.sh
sh tests/run_plugin_manager_tests.sh
./build.sh
python3 tests/verify_dylib.py --project . artifacts/WeChatTextReplace.dylib
```

`build.sh` 核验固定工具链和 `iPhoneOS16.5.sdk` 后编译 arm64/iOS 15 dylib、ad-hoc 签名并离线验库。Actions 只上传 artifact，不创建 GitHub Release。源码测试、Actions 构建与两种微信上的真机验收分开判定；本说明不把静态测试当作真机可用证明。


## 0.71 长按诊断候选
本诊断构建在 Documents/WeChatTextReplace-longpress.log 写入仅阶段码；在插件设置页点“复制长按诊断”即可复制，不记录长按文字或聊天内容。该诊断构建只用于定位，不代表真机问题已修复。
