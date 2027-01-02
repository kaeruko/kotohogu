import 'package:flutter/material.dart';

class AreaHeader extends StatelessWidget implements PreferredSizeWidget {
  const AreaHeader({
    super.key,
    required this.title,
    required this.backKey,
    this.onBack,
    this.tooltip = '戻る',
    this.action,
    this.showTitle = true,
  });

  final String title;
  final Key backKey;
  final VoidCallback? onBack;
  final String tooltip;
  final Widget? action;
  final bool showTitle;

  @override
  Size get preferredSize => const Size.fromHeight(60);

  Widget _label(String value, double size) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(
      value,
      maxLines: 1,
      style: TextStyle(
        color: const Color(0xFFFFF4D4),
        fontSize: size,
        fontWeight: FontWeight.w900,
        decoration: TextDecoration.none,
        shadows: const [
          Shadow(color: Color(0xFF512610), offset: Offset(-1, -1)),
          Shadow(color: Color(0xFF512610), offset: Offset(1, -1)),
          Shadow(color: Color(0xFF512610), offset: Offset(-1, 1)),
          Shadow(color: Color(0xFF512610), offset: Offset(1, 1)),
          Shadow(color: Color(0xFF512610), offset: Offset(0, 2)),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    child: SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Tooltip(
              message: tooltip,
              child: TextButton(
                key: backKey,
                onPressed: onBack ?? () => Navigator.maybePop(context),
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  fixedSize: const Size(84, 48),
                ),
                child: SizedBox(
                  width: 84,
                  height: 36,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.asset('assets/ui/back_button.webp', fit: BoxFit.fill),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(30, 4, 8, 5),
                        child: _label('戻る', 17),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 4),
            Flexible(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 276),
                child: showTitle
                    ? Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.asset('assets/ui/area_sign.webp', fit: BoxFit.fill),
                          FractionallySizedBox(
                            widthFactor: 0.76,
                            child: Padding(
                              padding: const EdgeInsets.only(top: 12, bottom: 4),
                              child: Semantics(header: true, child: _label(title, 21)),
                            ),
                          ),
                        ],
                      )
                    : const SizedBox.expand(),
              ),
            ),
            ?action,
          ],
        ),
      ),
    ),
  );
}
