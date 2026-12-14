// «Gastos», como una app de iOS: a la izquierda se apunta uno (la cantidad grande, la categoría en un menú de iOS y un teclado de
// teclas en cápsula como la calculadora); a la derecha, el mes como «Almacenamiento» de Ajustes (una barra de colores por
// categoría con su leyenda), lo que avisó el banco esperando un toque y los últimos (deslizar a la izquierda para borrar).
// Los gastos los lleva el PC: aquí solo se enseñan y se mandan los toques.

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import 'ios.dart';
import 'link.dart';
import 'page.dart';

/// Cada categoría con su color y su símbolo.
Color categoryColor(String c, Ios p) => switch (c) {
  'comida' => p.orange,
  'transporte' => p.blue,
  'universidad' => p.purple,
  'ocio' => p.pink,
  'compras' => p.green,
  'salud' => p.red,
  'servicios' => p.teal,
  _ => p.gray,
};

IconData categoryIcon(String c) => switch (c) {
  'comida' => CupertinoIcons.cart_fill,
  'transporte' => CupertinoIcons.car_fill,
  'universidad' => CupertinoIcons.book_fill,
  'ocio' => CupertinoIcons.gamecontroller_fill,
  'compras' => CupertinoIcons.bag_fill,
  'salud' => CupertinoIcons.heart_fill,
  'servicios' => CupertinoIcons.bolt_fill,
  _ => CupertinoIcons.ellipsis,
};

String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

const _months = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sept', 'oct', 'nov', 'dic'];
String _day(int at) {
  if (at <= 0) return '';
  final d = DateTime.fromMillisecondsSinceEpoch(at * 1000);
  return '${d.day} ${_months[d.month - 1]}';
}

/// Lo que queda escrito al pulsar una tecla: cifras (como mucho 7 enteras y 2 decimales), «.» y «<» (borrar).
String keyIn(String typed, String key) {
  if (key == '<') return typed.isEmpty ? typed : typed.substring(0, typed.length - 1);
  if (key == '.') return typed.contains('.') ? typed : (typed.isEmpty ? '0.' : '$typed.');
  final dot = typed.indexOf('.');
  if (dot >= 0 && typed.length - dot > 2) return typed;
  if (dot < 0 && typed.length >= 7) return typed;
  return typed == '0' ? key : typed + key;
}

/// Lo escrito con comas de miles: «12500.5» → «12,500.5».
String typedLabel(String typed) {
  if (typed.isEmpty) return '0';
  final parts = typed.split('.');
  final n = int.tryParse(parts[0]);
  final whole = n == null ? parts[0] : rd(n.toDouble()).substring(4);
  return parts.length > 1 ? '$whole.${parts[1]}' : whole;
}

class GastosPage extends StatefulWidget {
  const GastosPage({super.key, required this.link});
  final Link link;

  @override
  State<GastosPage> createState() => _GastosPageState();
}

class _GastosPageState extends State<GastosPage> {
  /// En vertical: 0 = apuntar uno, 1 = el mes.
  int tab = 0;
  Link get link => widget.link;

  @override
  Widget build(BuildContext context) {
    final e = link.state.o('expenses') ?? const J({});
    final month = e.s('label');
    return AppPage(
      link: link,
      title: 'Gastos',
      subtitle: month.isEmpty ? null : _cap(month),
      offline: offlineNote(link.state, 'expenses', queue: true),
      body: (context, p) => tall(context)
          // En vertical no caben lado a lado: un segmentado arriba, como en las apps de iOS, elige qué se ve.
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 10),
                CupertinoSlidingSegmentedControl<int>(
                  groupValue: tab,
                  backgroundColor: p.fill,
                  thumbColor: const Color(0xFF636366),
                  onValueChanged: (v) => setState(() => tab = v ?? 0),
                  children: {
                    0: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Text('Apuntar', style: t(14, p.label, weight: FontWeight.w600)),
                    ),
                    1: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Text('El mes', style: t(14, p.label, weight: FontWeight.w600)),
                    ),
                  },
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: tab == 0 ? _NewExpense(link: link, p: p) : _Month(link: link, p: p),
                ),
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: 47,
                  child: _NewExpense(link: link, p: p),
                ),
                const SizedBox(width: 16),
                Expanded(
                  flex: 53,
                  child: _Month(link: link, p: p),
                ),
              ],
            ),
    );
  }
}

// ───────────────────────── apuntar uno ─────────────────────────

class _NewExpense extends StatefulWidget {
  const _NewExpense({required this.link, required this.p});
  final Link link;
  final Ios p;

  @override
  State<_NewExpense> createState() => _NewExpenseState();
}

class _NewExpenseState extends State<_NewExpense> {
  String typed = '';
  String? category;

  @override
  Widget build(BuildContext context) {
    final p = widget.p;
    final s = widget.link.state;
    final cats = (s.o('expenses') ?? const J({})).strings('categories');
    final cat = category ?? (cats.isEmpty ? 'otros' : cats.first);
    final amount = double.tryParse(typed) ?? 0;
    // Sin el PC también se apunta: queda en el teléfono y se manda al volver.
    final linked = s.b('pcLink');
    final ready = amount > 0;
    final accent = categoryColor(cat, p);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 14, 14),
      decoration: ShapeDecoration(color: p.card, shape: squircle(26)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // La cantidad, grande.
          SizedBox(
            height: 46,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: 'RD\$ ',
                      style: t(22, p.label2, weight: FontWeight.w600),
                    ),
                    TextSpan(
                      text: typedLabel(typed),
                      style: t(42, typed.isEmpty ? p.label3 : p.label, weight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          // La categoría en un menú desplegable de iOS, y «Apuntar» en una cápsula de su color.
          Row(
            children: [
              // La categoría: una cápsula lisa que abre la hoja de acciones de iOS (sin cristal: ver `RoundIcon`).
              Press(
                onTap: () => showCupertinoModalPopup<void>(
                  context: context,
                  builder: (ctx) => CupertinoActionSheet(
                    title: Text('Categoría', style: t(13, p.label2, weight: FontWeight.w600)),
                    actions: [
                      for (final c in cats)
                        CupertinoActionSheetAction(
                          onPressed: () {
                            setState(() => category = c);
                            Navigator.of(ctx).pop();
                          },
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(categoryIcon(c), size: 19, color: categoryColor(c, p)),
                              const SizedBox(width: 10),
                              Text(_cap(c), style: t(18, p.label, weight: c == cat ? FontWeight.w600 : FontWeight.w400)),
                            ],
                          ),
                        ),
                    ],
                    cancelButton: CupertinoActionSheetAction(
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: Text('Cancelar', style: t(18, p.blue, weight: FontWeight.w600)),
                    ),
                  ),
                ),
                child: Container(
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: ShapeDecoration(color: p.fill, shape: const StadiumBorder()),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(categoryIcon(cat), color: accent, size: 17),
                      const SizedBox(width: 8),
                      Text(_cap(cat), style: t(16, p.label, weight: FontWeight.w500)),
                      const SizedBox(width: 6),
                      Icon(CupertinoIcons.chevron_up_chevron_down, size: 13, color: p.label2),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              Press(
                onTap: ready
                    ? () {
                        widget.link.act('expense', {'op': 'add', 'amount': amount, 'category': cat});
                        setState(() => typed = '');
                      }
                    : null,
                scale: 0.94,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  alignment: Alignment.center,
                  decoration: ShapeDecoration(color: ready ? accent : p.fill, shape: const StadiumBorder()),
                  child: Text(
                    linked ? 'Apuntar' : 'Guardar',
                    style: t(16, ready ? const Color(0xFFFFFFFF) : p.label3, weight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // El teclado, con teclas en cápsula como la calculadora del iPhone en horizontal.
          Expanded(
            child: Column(
              children: [
                for (final row in const [
                  ['1', '2', '3'],
                  ['4', '5', '6'],
                  ['7', '8', '9'],
                  ['.', '0', '<'],
                ])
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          for (final k in row)
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 3),
                                child: _Key(p: p, k: k, onTap: () => setState(() => typed = keyIn(typed, k))),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({required this.p, required this.k, required this.onTap});
  final Ios p;
  final String k;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Press(
    onTap: onTap,
    scale: 0.9,
    dim: true,
    child: Container(
      alignment: Alignment.center,
      decoration: ShapeDecoration(color: p.fill, shape: const StadiumBorder()),
      child: k == '<'
          ? Icon(CupertinoIcons.delete_left_fill, size: 22, color: p.label)
          : Text(k, style: t(24, p.label, weight: FontWeight.w500)),
    ),
  );
}

// ───────────────────────── el mes ─────────────────────────

class _Month extends StatelessWidget {
  const _Month({required this.link, required this.p});
  final Link link;
  final Ios p;

  @override
  Widget build(BuildContext context) {
    final s = link.state;
    final e = s.o('expenses') ?? const J({});
    // Confirmar o borrar necesita el PC (y lo apuntado sin él aún no tiene número: id negativo).
    final linked = s.b('pcLink');
    final by = e.list('byCategory');
    final total = by.fold<double>(0, (a, c) => a + c.d('amount'));
    final pending = e.list('pending');
    final recent = e.list('recent');
    return GlassSwipeActionScope(
      child: ListView(
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        padding: EdgeInsets.zero,
        children: [
          // El mes, como «Almacenamiento del iPhone»: el total, la barra de colores y la leyenda.
          Group(
            p: p,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(rd(e.d('total')), style: t(30, p.label, weight: FontWeight.w700)),
                    const Spacer(),
                    Text('7 días: ${rd(e.d('week'))}', style: t(14, p.label2, weight: FontWeight.w500)),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(5),
                  child: SizedBox(
                    height: 18,
                    child: total <= 0
                        ? Container(color: p.fill)
                        : Row(
                            children: [
                              for (final (i, c) in by.indexed) ...[
                                if (i > 0) const SizedBox(width: 2),
                                Expanded(
                                  flex: (c.d('amount') / total * 1000).round().clamp(1, 1000),
                                  child: Container(color: categoryColor(c.s('category'), p)),
                                ),
                              ],
                            ],
                          ),
                  ),
                ),
                const SizedBox(height: 10),
                if (by.isEmpty)
                  Text('Aún nada este mes.', style: t(14, p.label2))
                else
                  Wrap(
                    spacing: 14,
                    runSpacing: 6,
                    children: [
                      for (final c in by)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 9,
                              height: 9,
                              decoration: BoxDecoration(color: categoryColor(c.s('category'), p), shape: BoxShape.circle),
                            ),
                            const SizedBox(width: 5),
                            Text(_cap(c.s('category')), style: t(13, p.label, weight: FontWeight.w500)),
                            const SizedBox(width: 4),
                            Text(rd(c.d('amount')), style: t(13, p.label2)),
                          ],
                        ),
                    ],
                  ),
              ],
            ),
          ),
          if (pending.isNotEmpty) ...[
            const SizedBox(height: 18),
            Group(
              p: p,
              title: 'Del banco · ¿los apunto?',
              titleColor: p.orange,
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (final (i, it) in pending.indexed) ...[
                    if (i > 0) _Divider(p: p),
                    _PendingRow(p: p, it: it, linked: linked, link: link),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: 18),
          Group(
            p: p,
            title: 'Últimos',
            padding: EdgeInsets.zero,
            child: recent.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text('Aún no hay gastos apuntados.', style: t(15, p.label2)),
                  )
                : Column(
                    children: [
                      for (final (i, it) in recent.indexed) ...[
                        if (i > 0) _Divider(p: p),
                        _RecentRow(p: p, it: it, linked: linked, link: link),
                      ],
                    ],
                  ),
          ),
          if (recent.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: Text('Desliza uno a la izquierda para borrarlo.', style: t(12, p.label2)),
            ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider({required this.p});
  final Ios p;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 60),
    child: Container(height: 0.5, color: p.separator),
  );
}

/// El icono redondo de la categoría, como los de las listas de Cartera.
class _CatBadge extends StatelessWidget {
  const _CatBadge({required this.p, required this.c});
  final Ios p;
  final String c;
  @override
  Widget build(BuildContext context) {
    final color = categoryColor(c, p);
    return Container(
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        shape: const CircleBorder(),
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [lighter(color), color]),
      ),
      child: Glyph(categoryIcon(c), size: 17, color: const Color(0xFFFFFFFF), weight: 0.6, shadow: false),
    );
  }
}

class _RecentRow extends StatelessWidget {
  const _RecentRow({required this.p, required this.it, required this.linked, required this.link});
  final Ios p;
  final J it;
  final bool linked;
  final Link link;

  @override
  Widget build(BuildContext context) {
    final c = it.s('category');
    final row = Container(
      color: p.card,
      padding: const EdgeInsets.fromLTRB(14, 9, 16, 9),
      child: Row(
        children: [
          _CatBadge(p: p, c: c),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(it.s('note').isEmpty ? _cap(c) : it.s('note'), maxLines: 1, overflow: TextOverflow.ellipsis, style: t(16, p.label)),
                Text(_day(it.i('at')), style: t(13, p.label2)),
              ],
            ),
          ),
          Text(rd(it.d('amount')), style: t(16, p.label, weight: FontWeight.w600)),
        ],
      ),
    );
    if (!linked) return row;
    return GlassSwipeActions(
      trailingActions: [
        GlassSwipeAction(
          icon: const Icon(CupertinoIcons.trash_fill),
          label: const Text('Borrar'),
          isDestructive: true,
          onTap: () => link.act('expense', {'op': 'delete', 'amount': 0, 'category': c, 'id': it.i('id')}),
        ),
      ],
      child: row,
    );
  }
}

class _PendingRow extends StatelessWidget {
  const _PendingRow({required this.p, required this.it, required this.linked, required this.link});
  final Ios p;
  final J it;
  final bool linked;
  final Link link;

  @override
  Widget build(BuildContext context) {
    final c = it.s('category');
    void send(String op) => link.act('expense', {'op': op, 'amount': 0, 'category': c, 'id': it.i('id')});
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 9, 10, 9),
      child: Row(
        children: [
          _CatBadge(p: p, c: c),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(rd(it.d('amount')), style: t(16, p.label, weight: FontWeight.w600)),
                Text(
                  '${it.s('note').isEmpty ? 'Banco Popular' : it.s('note')} · ${_cap(c)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t(13, p.label2),
                ),
              ],
            ),
          ),
          if (linked) ...[
            GlassIconButton(
              icon: const Icon(CupertinoIcons.xmark),
              iconSize: 15,
              size: 34,
              surfaceStyle: GlassSurfaceStyle.solid,
              onPressed: () => send('delete'),
              semanticLabel: 'No es un gasto',
            ),
            const SizedBox(width: 8),
            GlassIconButton(
              icon: const Icon(CupertinoIcons.checkmark_alt),
              iconSize: 17,
              size: 34,
              style: GlassButtonStyle.prominent,
              tintColor: p.green,
              iconColor: const Color(0xFFFFFFFF),
              surfaceStyle: GlassSurfaceStyle.solid,
              onPressed: () => send('confirm'),
              semanticLabel: 'Apuntarlo',
            ),
          ],
        ],
      ),
    );
  }
}
