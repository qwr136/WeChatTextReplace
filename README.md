# WeChatTextReplace · TrollFools

## 0.81 功能范围

- 目标：官方微信 `com.tencent.xin` 与多开版 `com.tencent.wx`；同一 arm64 dylib 需在 TrollFools 分别注入。插件管理器入口版本 0.81。
- 0.81 在 Began 的同一次主线程回调完成两阶段复核并提交弹窗，移除额外 dispatch_async 造成的松手竞态；不伪造识别、不降低0.65秒阈值，不在取消/重置后重新提交。
- 精确放行当前导航标题和群成员昵称角色，不放行整页聊天或全部控件。导航使用 topItem/titleView 身份；默认标题仅识别 UIKit 来源精确标题控件并核对当前标题文本。成员仅接受 CommonMessageCellView 直接声明的 m_chatRoomNameLabel 对象，并核对 BaseMessageCellView.m_contentView，候选必须位于正文容器外；运行时字段类型/布局或角色不符则跳过。绑定角色owner/item/titleHost并双阶段复验，正文同词不构成名字角色。
- 成员字段证据来源于本地微信8.0.0.34样本，不是8.0.72真机证明；运行时匹配仅防错，目标实际效果必须安装确认。测试中的成员类为合成 runtime 夹具，不能当作目标微信兼容性验收。
- 0.80 基于用户真机六次“准入成功 → Began 成功 → 二次查找 no_label”定位目标连续性缺陷：按下时弱绑定同次触摸的标签、搜索根、窗口及展示控制器；Began 和异步弹窗前重验同一标签，不再用新 hitTest 子树替换目标。文字变更、移除、重挂父级、遮挡、控件/聊天上下文变化、状态过期均拒绝；reset 清理绑定，原词快照不写日志或磁盘。
- 新增按压途中插入透明命中叶节点的真实 XCUITest 及标签失效反例。模拟器成功不代表用户微信触发率已验收，不声称私有微信视图身份已查明。
- 0.79 只放行能确认没有任何可见内容的普通空 UIImageView：图片、高亮/动画、图层内容/子图层、背景、边框、阴影、未知子类均保持保守阻断。不是透明像素识别，不保证放行“有透明 UIImage”的视图。
- 删除误导性的独立 `label_eligible` 诊断树，改为正式搜索输出决定性拒绝原因；每次触摸使用 `81#编号` 关联准入、手势生命周期、Began 和弹窗。最近96条、每条224字符；不保存文字、图像内容或绝对触点坐标。
- 专属长按子类原样转发 UIKit，只记录实际持续时间、位移、失败/取消/reset，不改变0.65秒门槛、默认移动容差或原有仲裁。新增真实 XCUITest 长按到生产编辑器预填测试及短按 Failed/reset 日志闭环门禁，运行结果须单独报告；不能替代微信8.0.72真机验收。
- 设置页保留「启用双击添加」和「词句规则」，新增独立的「启用长按添加」开关，默认关闭。双击偏好与规则数据键不变。
- 开启长按后，尝试对微信界面聊天消息之外的 UILabel 普通或富文本长按；弹出添加词句窗口，将整条原文填入可编辑的「原词」。支持多行。保存只新增插件本地显示规则，不写微信聊天数据库、不改发送内容。
- 命中时插件弹窗优先，可能取代命中标签原有的长按操作；普通点击不取消。聊天消息容器、输入控件、插件自身界面、截断或缩放且无法可靠定位的标签会跳过。
- 0.78 修复正式搜索被不在触点的图片或不透明视图提前截断：搜索限定实际触点子树，只有覆盖触点的遮挡才停止，并跨包装层传递遮挡状态；真实几何裁剪仍保留。搜索上限512节点、64层，超限安全跳过。日志只证明候选存在，尚不能证明真机只有这一项原因。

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


## 0.77 长按诊断候选
本诊断构建将最近阶段码保存到插件已有的 NSUserDefaults；在设置页点“复制长按诊断”即可复制，不记录长按文字或聊天内容。该诊断构建只用于定位，不代表真机问题已修复。


## 0.77 长按遍历诊断修正版
修复文字树 DFS 命中透明包装层后提前停止的问题；现在继续扫描非不透明兄弟视图，并记录触点 view 类名阶段码，仍不记录文字内容。尚未真机验证。


## 0.77 修复更新
基于诊断确认开关在部分尝试时关闭；另修正 WCTableView/UIView/UITableViewCellContentView 等包装视图未命中 pointInside 时停止子标签搜索的问题。请先打开「启用长按添加」；诊断里的 switch_disabled 即开关关闭阶段。真机仍待验。


## 0.77 标签命中边界
长按候选不再要求触点落入 UILabel 的二次文本矩形估算，仅要求触点位于 UILabel bounds；仍受开关、窗口、控件及聊天消息上下文过滤。诊断确认某些尝试时开关关闭，测试时请先确认开关打开。


## 0.77 视图层级诊断
长按仍未命中时，仅额外记录触点视图子树中的 UIKit 类名和 UILabel 状态（空、点在边界外、超长、符合候选）。为判定候选会在内存读取标签文字，但不保存或输出文字内容。诊断一次最多扫描20个节点。

## 0.78 回归与边界

`sh tests/run_long_press_uikit_tests.sh` 在真实 iOS Simulator UIKit 中执行生产搜索函数，输出 `artifacts/WeChatTextReplaceLongPressUIKit/`。UIKit夹具、源码测试、Actions编译和微信真机验收分别报告；本版尚待微信8.0.72安装复测，不承诺自绘文字或复杂遮罩，聊天排除仍是类名上下文策略。
