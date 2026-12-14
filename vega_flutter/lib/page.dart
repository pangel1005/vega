// Lo común de las pantallas que se abren desde el inicio (Gastos, Moodle…), como una app de iOS 26: el fondo agrupado del
// sistema, la cabecera con el botón «atrás» redondo de cristal y el título grande, y los grupos con esquinas de iOS 26.
// Se entra con la transición de iOS (la pantalla llega desde la derecha y se vuelve deslizando desde el borde).

import 'package:cupertino_ui/cupertino_ui.dart';

import 'ios.dart';
import 'link.dart';

/// Una pantalla de app: fondo agrupado, cabecera y el cuerpo.
class AppPage extends StatelessWidget {
  const AppPage({super.key, required this.link, required this.title, this.subtitle, this.trailing, this.offline, required this.body});
  final Link link;

  /// Sin el PC: de cuándo es lo que se ve (una línea gris bajo la cabecera); vacío o null con el PC.
  final String? offline;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Widget Function(BuildContext context, Ios p) body;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: link,
      builder: (context, _) {
        final s = link.state;
        // Con el inicio «Ambiente», todas las pantallas son oscuras (como él); con el panel, de día o de noche.
        final p = s.b('night') || (s.o('settings')?.b('standby') ?? true) ? Ios.dark : Ios.day;
        final inset = s.safe(context);
        return CupertinoTheme(
          data: CupertinoThemeData(brightness: p.night ? Brightness.dark : Brightness.light, primaryColor: p.blue),
          child: ColoredBox(
            color: p.grouped,
            child: Padding(
              padding: EdgeInsets.fromLTRB(inset.left + 16, inset.top + 10, inset.right + 16 + s.d('railInset'), inset.bottom + 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // En vertical, como iOS: arriba «atrás» y el botón de la derecha; debajo, el título grande.
                  if (tall(context)) ...[
                    SizedBox(
                      height: 44,
                      child: Row(
                        children: [
                          RoundIcon(
                            p: p,
                            icon: CupertinoIcons.chevron_back,
                            iconSize: 20,
                            onTap: () => Navigator.of(context).maybePop(),
                            label: 'Atrás',
                          ),
                          const Spacer(),
                          ?trailing,
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t(32, p.label, weight: FontWeight.w700),
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty)
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t(15, p.label2, weight: FontWeight.w500),
                      ),
                  ] else
                    SizedBox(
                      height: 48,
                      child: LayoutBuilder(
                        builder: (context, box) => Row(
                          children: [
                            RoundIcon(
                              p: p,
                              icon: CupertinoIcons.chevron_back,
                              iconSize: 20,
                              onTap: () => Navigator.of(context).maybePop(),
                              label: 'Atrás',
                            ),
                            const SizedBox(width: 14),
                            // El título no pasa del centro: ahí arriba está la isla de Vega.
                            ConstrainedBox(
                              constraints: BoxConstraints(maxWidth: (box.maxWidth / 2 - 186).clamp(120, 2000)),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  // El título entero (solo se corta si no cabe ni solo); el subtítulo, con lo que sobre.
                                  ConstrainedBox(
                                    constraints: BoxConstraints(maxWidth: (box.maxWidth / 2 - 186).clamp(120, 2000)),
                                    child: Text(
                                      title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: t(30, p.label, weight: FontWeight.w700),
                                    ),
                                  ),
                                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                                    const SizedBox(width: 12),
                                    Flexible(
                                      child: Padding(
                                        padding: const EdgeInsets.only(top: 6),
                                        child: Text(
                                          subtitle!,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: t(15, p.label2, weight: FontWeight.w500),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const Spacer(),
                            ?trailing,
                          ],
                        ),
                      ),
                    ),
                  if (offline != null && offline!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Row(
                        children: [
                          Icon(CupertinoIcons.wifi_slash, size: 14, color: p.label2),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '${offline![0].toUpperCase()}${offline!.substring(1)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t(13, p.label2, weight: FontWeight.w500),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 10),
                  Expanded(child: body(context, p)),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Un grupo de iOS 26: tarjeta con esquinas grandes, con su título pequeño encima.
class Group extends StatelessWidget {
  const Group({super.key, required this.p, this.title, this.titleColor, required this.child, this.padding = const EdgeInsets.all(14)});
  final Ios p;
  final String? title;
  final Color? titleColor;
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      if (title != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
          child: Text(title!.toUpperCase(), style: t(13, titleColor ?? p.label2, weight: FontWeight.w500)),
        ),
      Container(
        padding: padding,
        decoration: ShapeDecoration(color: p.card, shape: squircle(24)),
        child: child,
      ),
    ],
  );
}

/// «RD$ 1,250.50» o «RD$ 300» (como lo escribe el banco).
String rd(double amount) {
  final cents = (amount * 100).round();
  final whole = (cents ~/ 100).abs();
  final digits = whole.toString();
  final b = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) b.write(',');
    b.write(digits[i]);
  }
  final sign = cents < 0 ? '−' : '';
  return cents % 100 == 0 ? 'RD\$ $sign$b' : 'RD\$ $sign$b.${(cents.abs() % 100).toString().padLeft(2, '0')}';
}
