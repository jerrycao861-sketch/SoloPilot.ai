/// 演示版装饰素材占位。
///
/// 原版的语音面板使用了一批远程切图；H5 版本使用浏览器语音，不走这个面板。
/// 这里返回随 H5 发布的本地占位图，保证旧代码仍能编译。
String ossImage(String path) {
  final file = path.toLowerCase().endsWith('.svg')
      ? 'static/brand/placeholder.svg'
      : 'static/brand/placeholder.png';
  return Uri.base.resolve(file).toString();
}
