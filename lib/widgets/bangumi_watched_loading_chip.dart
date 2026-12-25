import 'package:material_ui/material_ui.dart';

import '../design/app_controls.dart';

/// Bangumi 已看状态加载中的非阻塞提示胶囊。
///
/// 放在详情页左下角：不铺遮罩、不接管点击，用户仍可滚动、选集和播放。
class BangumiWatchedLoadingChip extends StatelessWidget {
  const BangumiWatchedLoadingChip({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.inverseSurface.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: scheme.onInverseSurface.withValues(alpha: 0.12),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 12,
                height: 12,
                child: AppProgressIndicator.circular(
                  strokeWidth: 1.6,
                  color: scheme.onInverseSurface,
                  showTrack: false,
                ),
              ),
              const SizedBox(width: 7),
              Text(
                'Bangumi 已看状态加载中',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: scheme.onInverseSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
