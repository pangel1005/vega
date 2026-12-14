// «Moodle», como Recordatorios de iOS: a la izquierda, las cuatro listas en tarjetas (vencidas, hoy, esta semana, después)
// con su círculo de color y cuántas hay (tocar una deja ver solo esa); a la derecha, las entregas por grupos, cada una con
// su círculo para marcarla. Al tocar el círculo, iOS pregunta (un menú de cristal) y el PC deja de avisar de ella.

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import 'ios.dart';
import 'link.dart';
import 'page.dart';

/// Las cuatro listas, de lo más urgente a lo más lejano.
enum Lane {
  overdue('Vencidas', 'Vencidas', CupertinoIcons.exclamationmark),
  today('Hoy', 'Hoy', CupertinoIcons.calendar_today),
  week('Esta semana', 'Semana', CupertinoIcons.calendar),
  later('Después', 'Después', CupertinoIcons.tray_fill);

  const Lane(this.label, this.short, this.icon);
  final String label;

  /// El nombre corto, para la tarjeta.
  final String short;
  final IconData icon;

  Color color(Ios p) => switch (this) {
    Lane.overdue => p.red,
    Lane.today => p.blue,
    Lane.week => p.orange,
    Lane.later => p.gray,
  };

  static Lane of(String s) => Lane.values.firstWhere((l) => l.name == s, orElse: () => Lane.later);
}

class MoodlePage extends StatefulWidget {
  const MoodlePage({super.key, required this.link});
  final Link link;

  @override
  State<MoodlePage> createState() => _MoodlePageState();
}

class _MoodlePageState extends State<MoodlePage> {
  Lane? only;

  /// Las que ya se marcaron aquí: se tachan al momento, mientras el PC contesta.
  final done = <String>{};

  @override
  Widget build(BuildContext context) {
    final link = widget.link;
    final raw = link.state.m['tasks'];
    final tasks = raw == null ? null : link.state.list('tasks');
    final count = {for (final l in Lane.values) l: 0};
    for (final x in tasks ?? const <J>[]) {
      count[Lane.of(x.s('lane'))] = count[Lane.of(x.s('lane'))]! + 1;
    }
    final pending = (tasks?.length ?? 0) - count[Lane.overdue]!;
    final overdue = count[Lane.overdue]!;
    return AppPage(
      link: link,
      title: 'Moodle',
      subtitle: tasks == null ? null : '$pending por entregar${overdue > 0 ? ' · $overdue vencida${overdue == 1 ? '' : 's'}' : ''}',
      offline: offlineNote(link.state, 'tasks', queue: true),
      body: (context, p) => Flex(
        direction: tall(context) ? Axis.vertical : Axis.horizontal,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Las listas, como las tarjetas de arriba de Recordatorios.
          Expanded(
            flex: 36,
            child: Column(
              children: [
                for (final row in const [
                  [Lane.overdue, Lane.today],
                  [Lane.week, Lane.later],
                ]) ...[
                  if (row.first == Lane.week) const SizedBox(height: 10),
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final l in row) ...[
                          if (l != row.first) const SizedBox(width: 10),
                          Expanded(
                            child: _LaneTile(
                              p: p,
                              lane: l,
                              count: count[l]!,
                              on: only == l,
                              onTap: () => setState(() => only = only == l ? null : l),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox.square(dimension: 16),
          Expanded(
            flex: 64,
            child: tasks == null
                ? _Empty(p: p, loading: link.state.b('pcLink'))
                : tasks.isEmpty
                ? _Empty(p: p, loading: false, none: true)
                : _List(
                    p: p,
                    tasks: tasks,
                    only: only,
                    done: done,
                    linked: true,
                    onDone: (uid) {
                      setState(() => done.add(uid));
                      link.act('taskDone', uid);
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _LaneTile extends StatelessWidget {
  const _LaneTile({required this.p, required this.lane, required this.count, required this.on, required this.onTap});
  final Ios p;
  final Lane lane;
  final int count;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = lane.color(p);
    return Press(
      onTap: onTap,
      scale: 0.96,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.fromLTRB(12, 11, 14, 10),
        decoration: ShapeDecoration(
          color: on ? color : p.card,
          shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(22)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: on ? const Color(0xFFFFFFFF) : color, shape: BoxShape.circle),
                  child: Glyph(lane.icon, size: 18, color: on ? color : const Color(0xFFFFFFFF), weight: 0.7, shadow: false),
                ),
                const Spacer(),
                Text('$count', style: t(30, on ? const Color(0xFFFFFFFF) : p.label, weight: FontWeight.w700, height: 32)),
              ],
            ),
            const Spacer(),
            Text(lane.short, maxLines: 1, style: t(16, on ? const Color(0xFFFFFFFF) : p.label2, weight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.p, required this.loading, this.none = false});
  final Ios p;
  final bool loading, none;

  @override
  Widget build(BuildContext context) => Container(
    decoration: ShapeDecoration(color: p.card, shape: squircle(24)),
    alignment: Alignment.center,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (loading)
          const CupertinoActivityIndicator(radius: 12)
        else
          Icon(none ? CupertinoIcons.checkmark_circle_fill : CupertinoIcons.wifi_slash, size: 40, color: none ? p.green : p.label3),
        const SizedBox(height: 10),
        Text(
          loading
              ? 'Leyendo Moodle…'
              : none
              ? 'Todo entregado'
              : 'Sin conexión con el PC',
          style: t(17, p.label, weight: FontWeight.w600),
        ),
        if (none) Text('No hay entregas pendientes en Moodle.', style: t(14, p.label2)),
      ],
    ),
  );
}

class _List extends StatelessWidget {
  const _List({required this.p, required this.tasks, required this.only, required this.done, required this.linked, required this.onDone});
  final Ios p;
  final List<J> tasks;
  final Lane? only;
  final Set<String> done;
  final bool linked;
  final ValueChanged<String> onDone;

  @override
  Widget build(BuildContext context) {
    final lanes = only == null ? Lane.values : [only!];
    final groups = [
      for (final l in lanes) (l, tasks.where((x) => Lane.of(x.s('lane')) == l).toList()),
    ].where((g) => g.$2.isNotEmpty || only != null).toList();
    return ListView(
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      padding: EdgeInsets.zero,
      children: [
        for (final (i, (lane, list)) in groups.indexed) ...[
          if (i > 0) const SizedBox(height: 16),
          // El título del grupo, grande y de su color, como en Recordatorios.
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
            child: Text(lane.label, style: t(20, lane.color(p), weight: FontWeight.w700)),
          ),
          Container(
            decoration: ShapeDecoration(color: p.card, shape: squircle(22)),
            child: list.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text('Nada aquí.', style: t(15, p.label2)),
                  )
                : Column(
                    children: [
                      for (final (j, x) in list.indexed) ...[
                        if (j > 0)
                          Padding(
                            padding: const EdgeInsets.only(left: 52),
                            child: Container(height: 0.5, color: p.separator),
                          ),
                        _Task(p: p, x: x, lane: lane, done: done.contains(x.s('uid')), linked: linked, onDone: onDone),
                      ],
                    ],
                  ),
          ),
        ],
        const SizedBox(height: 12),
      ],
    );
  }
}

class _Task extends StatelessWidget {
  const _Task({required this.p, required this.x, required this.lane, required this.done, required this.linked, required this.onDone});
  final Ios p;
  final J x;
  final Lane lane;
  final bool done, linked;
  final ValueChanged<String> onDone;

  Future<void> _ask(BuildContext context, GlassMorphAnchor anchor) => showGlassConfirmationDialog<void>(
    context: context,
    morphFrom: anchor,
    title: x.s('title'),
    message: '¿La marco como entregada? El PC dejará de avisarte.',
    actions: [
      GlassConfirmationDialogAction(
        label: 'Marcar como entregada',
        icon: const Icon(CupertinoIcons.checkmark_circle_fill),
        isPrimary: true,
        tintColor: p.blue,
        onPressed: () => onDone(x.s('uid')),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final color = lane.color(p);
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 9, 14, 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // El círculo de Recordatorios: vacío, y relleno al marcarla.
          GlassMorphTrigger(
            builder: (context, anchor) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: linked && !done ? () => _ask(context, anchor) : null,
              child: SizedBox(
                width: 34,
                height: 30,
                child: Center(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: done ? p.blue : null,
                      border: Border.all(color: done ? p.blue : p.label3, width: 1.6),
                    ),
                    child: done ? const Icon(CupertinoIcons.checkmark, size: 13, color: Color(0xFFFFFFFF)) : null,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 250),
              opacity: done ? 0.4 : 1,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(x.s('title'), maxLines: 2, overflow: TextOverflow.ellipsis, style: t(16, p.label, height: 21)),
                  const SizedBox(height: 2),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: x.s('left'),
                          style: t(14, lane == Lane.overdue ? p.red : color, weight: FontWeight.w500),
                        ),
                        if (x.s('course').isNotEmpty) TextSpan(text: '  ·  ${x.s('course')}', style: t(14, p.label2)),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
