import 'package:material_ui/material_ui.dart';

import '../utils/motion.dart';

/// 根导航切换时的页面转场。
///
/// 参考 novelia 的根导航动画：新页面淡入并从切换方向滑入 24dp，
/// 旧页面淡出并向反方向退 12dp；进入 220ms，淡出 120ms，曲线
/// FastOutSlowIn。导航栏本身不参与动画，始终留在原位。
///
/// 所有页面都常驻在 Stack 中，只通过 [Offstage] 隐藏未选中的页面，
/// 因此切换 Tab 不会丢掉滚动位置、已加载列表或输入状态。
class AnimatedTabStack extends StatefulWidget {
  const AnimatedTabStack({
    super.key,
    required this.index,
    required this.children,
    this.duration = AppMotion.pageEnter,
    this.exitFadeDuration = const Duration(milliseconds: 120),
    this.travel = 24,
  });

  final int index;
  final List<Widget> children;
  final Duration duration;
  final Duration exitFadeDuration;

  /// 进入位移；退出位移固定为它的一半，与 novelia 保持一致。
  final double travel;

  @override
  State<AnimatedTabStack> createState() => _AnimatedTabStackState();
}

class _AnimatedTabStackState extends State<AnimatedTabStack>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
    value: 1,
  );

  int? _previousIndex;
  int _direction = 1;
  int _generation = 0;

  @override
  void didUpdateWidget(covariant AnimatedTabStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    _controller.duration = widget.duration;
    if (widget.index == oldWidget.index) return;

    final generation = ++_generation;
    _previousIndex = oldWidget.index;
    _direction = widget.index < oldWidget.index ? -1 : 1;
    _controller.forward(from: 0).whenComplete(() {
      if (!mounted || generation != _generation) return;
      setState(() => _previousIndex = null);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    return Stack(
      fit: StackFit.expand,
      children: [
        for (var i = 0; i < widget.children.length; i++)
          _buildLayer(context, i, reduceMotion),
      ],
    );
  }

  Widget _buildLayer(BuildContext context, int index, bool reduceMotion) {
    final current = index == widget.index;
    final previous =
        !reduceMotion && _previousIndex != null && index == _previousIndex;
    final visible = current || previous;
    final child = widget.children[index];

    return Offstage(
      offstage: !visible,
      child: TickerMode(
        enabled: current,
        child: IgnorePointer(
          ignoring: !current,
          // 无论显隐都保留同一棵 AnimatedBuilder 子树：如果隐藏时换成
          // 直接返回 child，元素类型变化会让页面 State 被销毁，切回来
          // 就丢滚动位置和输入内容了。
          child: AnimatedBuilder(
            animation: _controller,
            child: child,
            builder: (context, child) {
              // 始终保留 Opacity -> Transform -> child 的固定层级。
              // 隐藏时若直接返回 child，切回可见时多包一层 Transform
              // 会改变 child 的父级，Flutter 会重建整棵子树并丢掉 State。
              Widget layered(double opacity, double dx) {
                return Opacity(
                  opacity: opacity,
                  child: Transform.translate(
                    offset: Offset(dx, 0),
                    child: child,
                  ),
                );
              }

              if (!visible) return layered(1, 0);
              final raw = _controller.value;
              final eased = reduceMotion
                  ? 1.0
                  : Curves.fastOutSlowIn.transform(raw);
              if (current) {
                if (reduceMotion) return layered(1, 0);
                return layered(eased, (1 - eased) * widget.travel * _direction);
              }

              // 旧页面在 120ms 内先淡完，位移则走完整个 220ms。
              final total = widget.duration.inMilliseconds;
              final exit = total <= 0
                  ? 1.0
                  : (raw * widget.exitFadeDuration.inMilliseconds / total)
                        .clamp(0.0, 1.0);
              final exitOpacity = 1 - Curves.fastOutSlowIn.transform(exit);
              return layered(
                exitOpacity,
                -eased * widget.travel * 0.5 * _direction,
              );
            },
          ),
        ),
      ),
    );
  }
}
