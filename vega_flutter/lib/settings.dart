// «Ajustes» del aspecto «Cristal», como una hoja de iOS 26: sube y empuja el inicio hacia atrás; arriba, los botones
// redondos de cristal (cerrar y «hecho»); listas agrupadas con las esquinas de iOS 26, y los controles de cristal líquido
// (`liquid_glass_widgets`): al tocarlos, la bola del interruptor y la píldora del segmentado se vuelven una lente.
// A la izquierda, todos los botones del PC como iconos de app; a la derecha, los ajustes.

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import 'home.dart';
import 'ios.dart';
import 'link.dart';

class Settings extends StatelessWidget {
  const Settings({super.key, required this.link});
  final Link link;

  /// La pestaña de la hoja en vertical (se recuerda al volver a abrirla).
  static final _tab = ValueNotifier<int>(0);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: link,
      builder: (context, _) {
        final s = link.state;
        final p = s.b('night') ? Ios.dark : Ios.day;
        final inset = s.safe(context);
        return CupertinoTheme(
          data: CupertinoThemeData(brightness: p.night ? Brightness.dark : Brightness.light, primaryColor: p.blue),
          child: ColoredBox(
            color: p.grouped,
            child: Padding(
              padding: EdgeInsets.only(left: inset.left, right: inset.right + s.d('railInset'), top: tall(context) ? inset.top + 6 : 0),
              child: Column(
                children: [
                  // La cabecera de las hojas de iOS 26: cerrar en un círculo de cristal, el título y «hecho» en azul.
                  SizedBox(
                    height: 58,
                    child: Row(
                      children: [
                        const SizedBox(width: 16),
                        RoundIcon(
                          p: p,
                          icon: CupertinoIcons.xmark,
                          iconSize: 17,
                          onTap: () => Navigator.of(context).maybePop(),
                          label: 'Cerrar',
                        ),
                        Expanded(
                          child: Center(
                            child: Text('Ajustes', style: t(17, p.label, weight: FontWeight.w600)),
                          ),
                        ),
                        RoundIcon(
                          p: p,
                          icon: CupertinoIcons.checkmark_alt,
                          color: p.blue,
                          ink: const Color(0xFFFFFFFF),
                          onTap: () => Navigator.of(context).maybePop(),
                          label: 'Hecho',
                        ),
                        const SizedBox(width: 16),
                      ],
                    ),
                  ),
                  // En vertical, un segmentado elige entre los ajustes y los botones del PC (no caben lado a lado).
                  if (tall(context))
                    Expanded(
                      child: ValueListenableBuilder<int>(
                        valueListenable: _tab,
                        builder: (context, tab, _) => Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                              child: _segmented(p, const ['Ajustes', 'Botones del PC'], tab, (i) => _tab.value = i),
                            ),
                            Expanded(
                              child: tab == 0 ? _List(link: link, p: p) : _Buttons(link: link, p: p),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            flex: 56,
                            child: _Buttons(link: link, p: p),
                          ),
                          Expanded(
                            flex: 44,
                            child: _List(link: link, p: p),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Un grupo con su título pequeño en mayúsculas, como en Ajustes de iOS.
Widget _section(Ios p, String? title, List<Widget> children, {String? footer}) => CupertinoListSection.insetGrouped(
  header: title == null ? null : Text(title, style: t(13, p.label2, weight: FontWeight.w600)),
  footer: footer == null ? null : Text(footer, style: t(12, p.label2, height: 16)),
  backgroundColor: p.grouped,
  decoration: BoxDecoration(
    color: p.card,
    borderRadius: BorderRadius.circular(22),
    border: Border.all(color: p.edge),
  ),
  separatorColor: p.separator,
  margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
  children: children,
);

/// Los botones del PC, por grupos, como iconos de app. Mantener uno pulsado abre su menú para editarlo.
class _Buttons extends StatelessWidget {
  const _Buttons({required this.link, required this.p});
  final Link link;
  final Ios p;

  @override
  Widget build(BuildContext context) {
    final s = link.state;
    final pending = s.s('pendingId');
    return ListView(
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        for (final g in s.list('groups'))
          _section(p, g.s('name'), [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Wrap(
                runSpacing: 12,
                children: [
                  for (final a in g.list('items'))
                    SizedBox(
                      width: 86,
                      child: HomeIcon(
                        p: p,
                        showLabel: true,
                        size: 48,
                        label: a.s('label'),
                        icon: a.s('icon'),
                        color: p.tone(a.s('color')),
                        image: link.image(a.m['art'] as String?),
                        imageColor: link.imageColor(a.m['art'] as String?),
                        enabled: s.b('canAct'),
                        confirming: pending == a.s('id'),
                        secondsLeft: s.i('secondsLeft'),
                        onTap: () => link.act('press', a.s('id')),
                        onEdit: () => link.act('edit', a.s('id')),
                      ),
                    ),
                ],
              ),
            ),
          ]),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Text(
            'Mantén pulsado un botón para cambiar su nombre, su color o si pide confirmación. Lo que hace se cambia en el PC.',
            style: t(12, p.label2, height: 16),
          ),
        ),
      ],
    );
  }
}

/// Un icono de ajuste: un cuadrado de color con esquinas continuas y el símbolo en blanco.
Widget _icon(String icon, Color color) => Container(
  width: 29,
  height: 29,
  decoration: ShapeDecoration(shape: squircle(7), color: color),
  child: icon == 'vega'
      ? CustomPaint(painter: VegaEyes(const Color(0xFFFFFFFF)))
      : Icon(symbol(icon), size: 18, color: const Color(0xFFFFFFFF)),
);

/// Un control segmentado de iOS 26 que ocupa todo el ancho: la píldora se estira al moverse y se vuelve lente al tocarla.
Widget _segmented(Ios p, List<String> labels, int selected, ValueChanged<int> onChanged) => SizedBox(
  width: double.infinity,
  child: CupertinoSlidingSegmentedControl<int>(
    groupValue: selected,
    backgroundColor: p.fill,
    thumbColor: p.night ? const Color(0xFF636366) : const Color(0xFFFFFFFF),
    padding: const EdgeInsets.all(3),
    onValueChanged: (i) {
      if (i != null) onChanged(i);
    },
    children: {
      for (var i = 0; i < labels.length; i++)
        i: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Text(labels[i], style: t(14, p.label, weight: i == selected ? FontWeight.w600 : FontWeight.w500)),
        ),
    },
  ),
);

class _Block extends StatelessWidget {
  const _Block({required this.p, required this.title, required this.child});
  final Ios p;
  final String title;
  final Widget child;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: t(13, p.label2, weight: FontWeight.w500)),
        const SizedBox(height: 7),
        child,
      ],
    ),
  );
}

class _List extends StatelessWidget {
  const _List({required this.link, required this.p});
  final Link link;
  final Ios p;

  CupertinoListTile _row(String icon, Color color, String title, {String? value, VoidCallback? onTap, Widget? trailing}) =>
      CupertinoListTile.notched(
        leading: _icon(icon, color),
        title: Text(title, style: t(17, p.label)),
        additionalInfo: value == null ? null : Text(value, style: t(17, p.label2)),
        trailing: trailing ?? (onTap != null ? const CupertinoListTileChevron() : null),
        onTap: onTap,
      );

  @override
  Widget build(BuildContext context) {
    final s = link.state;
    final st = s.o('settings') ?? const J({});
    final cam = s.o('camera') ?? const J({});
    final tiles = st.strings('tiles');
    final zooms = [1.0, 2.0, 4.0];
    final zoomAt = zooms.indexWhere((z) => z >= cam.d('zoom') - 0.01).clamp(0, 2);
    return ListView(
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        _section(p, 'Vega', [
          _Block(
            p: p,
            title: 'Dónde piensa',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _segmented(p, ['En el PC', 'En el teléfono'], st.b('brainOnPhone') ? 1 : 0, (_) => link.act('brain')),
                if (st.s('brainStatus').isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Text(st.s('brainStatus'), style: t(12, p.orange, weight: FontWeight.w600)),
                  ),
              ],
            ),
          ),
          if (st.s('voice').isNotEmpty) _row('mic', p.pink, 'Voz', value: st.s('voice'), onTap: () => link.act('voice')),
          _row('pad', p.indigo, 'Toque', value: st.s('touch'), onTap: () => link.act('touch')),
          _row(
            'vega',
            p.blue,
            'Accesorios',
            trailing: CupertinoSwitch(value: st.b('dress'), activeTrackColor: p.green, onChanged: (v) => link.act('dress', v)),
          ),
        ]),
        _section(p, 'Pantalla', [
          _Block(p: p, title: 'Aspecto', child: _segmented(p, ['Vega viva', 'Cristal'], 1, (i) => link.act('aspect', i == 1))),
          _Block(
            p: p,
            title: 'Inicio',
            child: _segmented(
              p,
              ['LED', 'Bento', 'Ambiente', 'Panel'],
              switch (st.s('home')) {
                'led' => 0,
                'bento' => 1,
                _ => st.b('standby') ? 2 : 3,
              },
              (i) => link.act('home', const ['led', 'bento', 'ambiente', 'panel'][i]),
            ),
          ),
          _Block(p: p, title: 'Tema', child: _segmented(p, ['Auto', 'Día', 'Noche'], st.i('theme'), (i) => link.act('theme', i))),
          _Block(
            p: p,
            title: 'Widgets del inicio · hasta 4',
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final f in st.list('allTiles'))
                  _Chip(p: p, label: f.s('label'), on: tiles.contains(f.s('key')), onTap: () => link.act('tile', f.s('key'))),
              ],
            ),
          ),
        ]),
        if (cam.b('available'))
          _section(p, 'Cámara', [
            _Block(
              p: p,
              title: 'Cámara',
              child: _segmented(
                p,
                ['Frontal', 'Trasera'],
                cam.s('facing') == 'back' ? 1 : 0,
                (i) => link.act('facing', i == 1 ? 'back' : 'front'),
              ),
            ),
            _Block(p: p, title: 'Zoom', child: _segmented(p, ['1×', '2×', '4×'], zoomAt, (i) => link.act('zoom', zooms[i]))),
            // Solo la cámara trasera tiene linterna.
            if (cam.s('facing') == 'back')
              _row(
                'flame',
                p.yellow,
                'Linterna',
                trailing: CupertinoSwitch(value: cam.b('torch'), activeTrackColor: p.green, onChanged: (v) => link.act('torch', v)),
              ),
          ]),
        _section(p, null, [_row('gear', p.gray, 'Ajustes de Android', onTap: () => link.act('android'))]),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.p, required this.label, required this.on, required this.onTap});
  final Ios p;
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GlassToggle.button(
    value: on,
    onChanged: (_) => onTap(),
    label: label,
    icon: on ? const Icon(CupertinoIcons.checkmark_alt) : null,
    iconSize: 13,
    minHeight: 30,
    activeColor: p.blue,
    labelStyle: t(13, p.label, weight: FontWeight.w500),
    surfaceStyle: GlassSurfaceStyle.solid,
  );
}
