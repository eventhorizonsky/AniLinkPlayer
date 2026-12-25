import 'package:material_ui/material_ui.dart';

import '../utils/image_source.dart';

/// 用户头像：有图时显示图片，加载失败或未设置时回退为用户名首字母。
///
/// 头像地址可能是 `/api/user/avatar/{id}?v=...` 这样的服务端相对地址，
/// 统一交给 [imageProviderFor] 补全当前服务器地址并复用 Flutter 图片缓存。
class UserAvatarView extends StatelessWidget {
  const UserAvatarView({
    super.key,
    required this.url,
    required this.initial,
    this.size = 48,
    this.radius = 16,
    this.onTap,
    this.semanticLabel,
  });

  final String? url;
  final String initial;
  final double size;
  final double radius;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final letter = initial.trim().isEmpty
        ? '用'
        : initial.trim().substring(0, 1).toUpperCase();
    final fallback = Container(
      color: scheme.primaryContainer,
      alignment: Alignment.center,
      child: Text(
        letter,
        style: TextStyle(
          fontSize: size * 0.38,
          fontWeight: FontWeight.w700,
          color: scheme.onPrimaryContainer,
        ),
      ),
    );

    final imageUrl = url?.trim();
    final avatar = ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: size,
        height: size,
        child: imageUrl == null || imageUrl.isEmpty
            ? fallback
            : Image(
                image: ResizeImage(
                  imageProviderFor(imageUrl),
                  width: (size * 3).round(),
                ),
                fit: BoxFit.cover,
                gaplessPlayback: true,
                frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
                  if (wasSynchronouslyLoaded || frame != null) return child;
                  return Stack(
                    fit: StackFit.expand,
                    children: [fallback, child],
                  );
                },
                errorBuilder: (_, _, _) => fallback,
              ),
      ),
    );

    final content = onTap == null
        ? avatar
        : Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(radius),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(radius),
              child: avatar,
            ),
          );

    return Semantics(
      button: onTap != null,
      label: semanticLabel,
      child: content,
    );
  }
}
