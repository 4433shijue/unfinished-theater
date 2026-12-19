# 第三方材料与素材说明

源码的非商业许可仅涵盖项目权利人有权许可的内容，不替代第三方素材自己的授权。第三方字体允许商用，也不意味着本项目原版或二改版允许商用。

## Dart 与 Flutter 依赖

依赖及锁定版本见 `pubspec.yaml` 和 `pubspec.lock`。打包时保留 Flutter 生成的第三方许可信息，不删除 Web 构建中的 `NOTICES` 等许可产物。

## 随包字体

以下文件已存在于项目中。已核对字体内部版权与许可元数据，五款已补许可全文和版权声明，见 `assets/licenses/`。另外两款由项目提供者确认为免费商用字体，保留原始权利归属，不套用项目源码许可。

| 文件 | 当前处理状态 |
| --- | --- |
| `assets/fonts/gkai00mp-2.ttf` | 已从字体元数据提取完整 ARPHIC PUBLIC LICENSE |
| `assets/fonts/SourceHanSerifCN-Regular.otf` | SIL OFL 1.1，已附许可全文及字体内版权声明 |
| `assets/fonts/SourceHanSansSC-Regular.otf` | SIL OFL 1.1，已附许可全文及字体内版权声明 |
| `assets/fonts/LXGWWenKai-Regular.ttf` | SIL OFL 1.1，已附许可全文及字体内版权声明 |
| `assets/fonts/Xiaolai-Regular.ttf` | SIL OFL 1.1，已附许可全文及字体内版权声明 |
| `assets/fonts/ZhanKuXiaoLOGOTi.otf` | 站酷官方免费商用声明，见下方来源 |
| `assets/fonts/ZiTiChuanQiTeZhanTi.ttf` | 字体内名称标注免费商用，项目提供者确认 |

## 图片与音乐

4.0 新增的 `assets/edition/` 插画及由其制作的应用图标由项目使用即梦 AI 生成，经过裁切和压缩后随应用分发。独立复用前请联系项目提供者。

`assets/branding`、`assets/bubble_skins`、`assets/theme_skins` 中的图片由项目提供者确认为 AI 生成，并同意随项目公开分发。图片不自动套用源码的商业授权条件，独立复用前请联系项目提供者。

原始音乐目录 `Music/` 不纳入源码发布，公开包不提供音乐文件。用户自行导入的音频遵守原授权。

用户导入的角色、图片、故事与存档由用户自行管理，不随本项目源码授权。

## 字体来源

- [思源字体官方项目](https://github.com/adobe-fonts/source-han-serif)
- [霞鹜文楷](https://github.com/lxgw/LxgwWenKai)
- [小赖字体](https://github.com/lxgw/kose-font)
- [站酷小薇 LOGO 体官方说明](https://www.zcool.com.cn/assets/ZNzg0OA%3D%3D)
- 字体传奇特战体的字体内部标注作者网站 `www.ziticq.com`；本次未能取得网站上的完整授权附件，二次分发字体本身前请向原作者核实。

启动基础字体 `TheaterBootstrapSans.otf` 是思源黑体的改名子集，继续采用 SIL OFL 1.1，详见 `assets/licenses/FONT-COPYRIGHTS.md`。原始主题字体保留，按当前主题加载。
