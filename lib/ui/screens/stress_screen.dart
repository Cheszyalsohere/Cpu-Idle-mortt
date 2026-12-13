import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/balance.dart';
import '../../core/economy/costs.dart';
import '../../core/economy/format.dart';
import '../../core/economy/preview.dart';
import '../../core/economy/stress.dart';
import '../../core/models/stress.dart';
import '../../core/models/upgrade.dart';
import '../../core/sim/status.dart';
import '../../data/stress_data.dart';
import '../../state/game_controller.dart';
import '../../state/stress_controller.dart';
import '../theme/tokens.dart';
import '../widgets/common.dart';
import '../widgets/goal_strip.dart';
import '../widgets/screen_header.dart';
import '../widgets/upgrade_panel.dart';

/// Global → Stress Test (6.17): offline sandbox challenges.
class StressScreen extends ConsumerWidget {
  const StressScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playing = ref.watch(stressProvider);
    if (playing != null) return const _PlayView();
    return const _ListView();
  }
}

Color difficultyColor(BuildContext context, StressDifficulty d) {
  final c = context.rig;
  return switch (d) {
    StressDifficulty.easy => c.buyFill,
    StressDifficulty.normal => c.clock,
    StressDifficulty.hard => c.danger,
  };
}

String targetText(StressScenario s) {
  final t = s.target;
  final v = switch (t.kind) {
    StressTargetKind.serveReq => 'Layani ${_num(t.value)} req/s',
    StressTargetKind.serveTok => 'Capai ${_num(t.value)} tok/s',
    StressTargetKind.rejectBelow => 'Tolak < ${(t.value * 100).round()}% request',
  };
  return t.noThrottle ? '$v · tanpa throttle' : v;
}

String _num(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

class _Stars extends StatelessWidget {
  const _Stars(this.n, {this.size = 14});
  final int n;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.rig;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < 3; i++)
        Icon(i < n ? Icons.star_rounded : Icons.star_outline_rounded,
            size: size * context.sc, color: i < n ? c.token : c.textMuted),
    ]);
  }
}

// --- scenario list ---

class _ListView extends ConsumerWidget {
  const _ListView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.rig;
    final sc = context.sc;
    final s = ref.watch(gameProvider).s;
    final all = ref.watch(stressScenariosProvider);
    final now = DateTime.now();
    final day = StressRules.day(now);
    final reset = DateTime(now.year, now.month, now.day + 1).difference(now);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const ScreenHeader(title: 'STRESS TEST', subtitle: 'tantangan offline · latihan nyari bottleneck'),
      Expanded(
        child: all.when(
          loading: () => const SizedBox.shrink(),
          error: (e, _) => Center(child: Text('$e', style: Tokens.ui(size: 12 * sc, color: c.danger))),
          data: (list) {
            final today = StressRules.daily(list, day);
            final old = StressRules.unlocked(s, list, today);
            return ListView(padding: EdgeInsets.fromLTRB(16 * sc, 4 * sc, 16 * sc, 24 * sc), children: [
              Row(children: [
                const Caps('HARI INI'),
                const Spacer(),
                Caps('GANTI ${Fmt.duration(reset.inSeconds.toDouble())}', color: c.textMuted),
              ]),
              SizedBox(height: 8 * sc),
              for (final x in today) ...[
                _ScenarioCard(
                  scenario: x,
                  best: s.stress.best[x.id] ?? 0,
                  reward: s.stress.rewardDay[x.id] == day ? null : StressRules.gems(x.difficulty),
                  onPlay: () => ref.read(stressProvider.notifier).start(x, daily: true),
                ),
                SizedBox(height: 8 * sc),
              ],
              if (old.isNotEmpty) ...[
                SizedBox(height: 8 * sc),
                const Caps('SUDAH DIBUKA · LATIHAN'),
                SizedBox(height: 8 * sc),
                for (final x in old) ...[
                  _ScenarioCard(
                    scenario: x,
                    best: s.stress.best[x.id] ?? 0,
                    reward: null,
                    practice: true,
                    onPlay: () => ref.read(stressProvider.notifier).start(x, daily: false),
                  ),
                  SizedBox(height: 8 * sc),
                ],
              ],
              SizedBox(height: 4 * sc),
              Container(
                padding: EdgeInsets.fromLTRB(10 * sc, 8 * sc, 8 * sc, 8 * sc),
                decoration: BoxDecoration(border: Border(left: BorderSide(color: c.cyan, width: 3))),
                child: Text(
                  'Rig sandbox, terpisah dari rig lu. Waktu jalan ${Balance.stressSimSpeed.round()}× lebih cepat. '
                  'Bintang: target tercapai · sisa budget ≥ ${(Balance.stressBudgetStar * 100).round()}% · '
                  'akhir tanpa request ditolak. Bintang 3 di skenario Sulit pertama kali: +1 P.',
                  style: Tokens.ui(size: 11.5 * sc, color: c.textDim),
                ),
              ),
            ]);
          },
        ),
      ),
    ]);
  }
}

class _ScenarioCard extends StatelessWidget {
  const _ScenarioCard({
    required this.scenario,
    required this.best,
    required this.reward,
    required this.onPlay,
    this.practice = false,
  });
  final StressScenario scenario;
  final int best;
  final int? reward;
  final bool practice;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final c = context.rig;
    final sc = context.sc;
    final col = difficultyColor(context, scenario.difficulty);
    return Container(
      padding: EdgeInsets.all(12 * sc),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(Tokens.rCard),
        border: Border.all(color: col.withValues(alpha: 0.7), width: 1.5),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(
            padding: EdgeInsets.symmetric(horizontal: 6 * sc, vertical: 2 * sc),
            decoration: BoxDecoration(color: col.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(999)),
            child: Text(scenario.difficulty.label,
                style: Tokens.mono(size: 9.5 * sc, color: col, weight: FontWeight.w800, letterSpacing: 1)),
          ),
          SizedBox(width: 8 * sc),
          Expanded(
            child: Text(scenario.name.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Tokens.mono(size: 13 * sc, color: c.text, weight: FontWeight.w800)),
          ),
          _Stars(best),
        ]),
        SizedBox(height: 6 * sc),
        Text(scenario.desc, style: Tokens.ui(size: 12 * sc, color: c.textDim)),
        SizedBox(height: 8 * sc),
        Row(children: [
          _Tag(scenario.node.label),
          SizedBox(width: 6 * sc),
          _Tag('BUDGET ${Fmt.money(scenario.budget)}'),
          SizedBox(width: 6 * sc),
          _Tag(Fmt.duration(scenario.seconds)),
          const Spacer(),
          if (reward != null)
            Row(children: [
              Icon(Icons.diamond_outlined, size: 13 * sc, color: c.users),
              SizedBox(width: 2 * sc),
              Text('+$reward', style: Tokens.mono(size: 11 * sc, color: c.usersLight, weight: FontWeight.w700)),
            ])
          else
            Text(practice ? 'LATIHAN' : 'GEM DIAMBIL', style: Tokens.mono(size: 9.5 * sc, color: c.textMuted)),
        ]),
        SizedBox(height: 10 * sc),
        BuyButton(
          label: 'MULAI',
          enabled: true,
          height: 32,
          onTap: () {
            onPlay();
            return false;
          },
        ),
      ]),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.rig;
    final sc = context.sc;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 5 * sc, vertical: 2 * sc),
      decoration: BoxDecoration(border: Border.all(color: c.cardBorder), borderRadius: BorderRadius.circular(4)),
      child: Text(text, style: Tokens.mono(size: 9.5 * sc, color: c.textDim)),
    );
  }
}

// --- playing ---

class _PlayView extends ConsumerStatefulWidget {
  const _PlayView();

  @override
  ConsumerState<_PlayView> createState() => _PlayViewState();
}

class _PlayViewState extends ConsumerState<_PlayView> {
  late final StressController _ctl;

  @override
  void initState() {
    super.initState();
    _ctl = ref.read(stressProvider.notifier);
  }

  @override
  void dispose() {
    // Leaving the screen pauses the run.
    Future.microtask(() => _ctl.setVisible(false));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final v = ref.watch(stressProvider)!;
    final r = v.run;
    final c = context.rig;
    final sc = context.sc;
    final ctl = ref.read(stressProvider.notifier);
    final sn = r.last!;
    final cap = sn.capacity;
    final status = Status.of(sn);
    final col = difficultyColor(context, r.scenario.difficulty);
    final chip = r.s.chips[r.chip];

    return Stack(children: [
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: EdgeInsets.fromLTRB(16 * sc, 10 * sc, 8 * sc, 4 * sc),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(r.scenario.name.toUpperCase(),
                    style: Tokens.mono(size: 16 * sc, color: c.text, weight: FontWeight.w800, letterSpacing: 1)),
                Text('${r.scenario.difficulty.label} · ${r.scenario.node.label} · ${targetText(r.scenario)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Tokens.ui(size: 11 * sc, color: col)),
              ]),
            ),
            _IconBtn(
              icon: r.paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
              label: r.paused ? 'Lanjut' : 'Pause',
              onTap: ctl.togglePause,
            ),
            _IconBtn(icon: Icons.close_rounded, label: 'Keluar', onTap: ctl.quit),
          ]),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 16 * sc),
          child: Row(children: [
            Icon(Icons.schedule, size: 13 * sc, color: c.textMuted),
            SizedBox(width: 4 * sc),
            Text(Fmt.duration(r.remaining), style: Tokens.mono(size: 12 * sc, color: c.text)),
            SizedBox(width: 8 * sc),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(
                  value: (r.remaining / r.scenario.seconds).clamp(0.0, 1.0),
                  minHeight: 5 * sc,
                  color: c.cyan,
                  backgroundColor: c.rigBorder,
                ),
              ),
            ),
            SizedBox(width: 10 * sc),
            Text(Fmt.money(r.s.cash), style: Tokens.mono(size: 13 * sc, color: c.money, weight: FontWeight.w800)),
          ]),
        ),
        Expanded(
          child: ListView(padding: EdgeInsets.fromLTRB(16 * sc, 10 * sc, 16 * sc, 16 * sc), children: [
            _TargetCard(run: r),
            SizedBox(height: 8 * sc),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 6 * sc,
              crossAxisSpacing: 6 * sc,
              childAspectRatio: 1.9,
              children: [
                _Stat('USERS', '${_num1(cap.demand)} req/s', c.users),
                _Stat('UPLINK', '${_num1(cap.uplinkCap)} req/s', c.request),
                _Stat('DILAYANI', '${_num1(sn.servedReq)} req/s', c.money),
                _Stat('OUTPUT', '${_num1(sn.servedTok)} tok/s', c.token),
                _Stat('DAYA', '${Fmt.compact(cap.watts)}/${Fmt.compact(cap.psuCap)} W',
                    cap.watts > cap.psuCap ? c.danger : c.psu),
                _Stat('SUHU', '${cap.temp.round()}° / ${cap.tempLimit.round()}°', sn.throttled ? c.danger : c.temp,
                    sub: sn.throttled ? 'THROTTLE' : null),
              ],
            ),
            SizedBox(height: 8 * sc),
            Container(
              padding: EdgeInsets.all(8 * sc),
              decoration: BoxDecoration(
                color: statusColor(context, status).withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: statusColor(context, status).withValues(alpha: 0.6)),
              ),
              child: Row(children: [
                Icon(statusIcon(status), size: 16 * sc, color: statusColor(context, status)),
                SizedBox(width: 6 * sc),
                Text(Status.label(status),
                    style: Tokens.mono(size: 11 * sc, color: statusColor(context, status), weight: FontWeight.w800)),
                SizedBox(width: 8 * sc),
                Expanded(
                  child: Text(Status.advice(status),
                      maxLines: 2, overflow: TextOverflow.ellipsis, style: Tokens.ui(size: 11 * sc, color: c.textDim)),
                ),
              ]),
            ),
            if (r.scenario.hint.isNotEmpty) ...[
              SizedBox(height: 6 * sc),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.lightbulb_outline, size: 14 * sc, color: c.token),
                SizedBox(width: 4 * sc),
                Expanded(child: Text(r.scenario.hint, style: Tokens.ui(size: 11 * sc, color: c.textMuted))),
              ]),
            ],
            SizedBox(height: 10 * sc),
            Row(children: [
              const Caps('UPGRADE'),
              const Spacer(),
              for (var i = 0; i < chip.clusters.length; i++)
                Padding(
                  padding: EdgeInsets.only(left: 4 * sc),
                  child: GestureDetector(
                    onTap: () => ctl.selectCluster(i),
                    child: Container(
                      padding: EdgeInsets.symmetric(horizontal: 8 * sc, vertical: 3 * sc),
                      decoration: BoxDecoration(
                        color: i == chip.selectedCluster ? c.selected.withValues(alpha: 0.15) : c.cardBg,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: i == chip.selectedCluster ? c.selected : c.cardBorder),
                      ),
                      child: Text('C${i + 1} ${chip.clusters[i].cores}',
                          style: Tokens.mono(
                              size: 10 * sc,
                              color: i == chip.selectedCluster ? c.selected : c.textDim,
                              weight: FontWeight.w700)),
                    ),
                  ),
                ),
            ]),
            SizedBox(height: 6 * sc),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 6 * sc,
              crossAxisSpacing: 6 * sc,
              childAspectRatio: 0.92,
              children: [
                for (final id in UpgradeId.values)
                  if (id != UpgradeId.npu && Costs.applies(r.s.chips[r.chip], id))
                    _SandboxCard(
                      run: r,
                      id: id,
                      fix: Status.fixes(status).contains(id),
                      onBuy: () => ctl.buy(id),
                    ),
              ],
            ),
          ]),
        ),
      ]),
      if (r.paused && !r.done) Positioned.fill(child: _PausedOverlay(onResume: ctl.togglePause)),
      if (r.done) Positioned.fill(child: _ResultOverlay(view: v)),
    ]);
  }
}

String _num1(double v) => v >= 100 ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

class _IconBtn extends StatelessWidget {
  const _IconBtn({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.rig;
    final sc = context.sc;
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 36 * sc,
          height: 36 * sc,
          margin: EdgeInsets.only(left: 6 * sc),
          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: c.cardBorder, width: 1.5)),
          child: Icon(icon, size: 20 * sc, color: c.text),
        ),
      ),
    );
  }
}

class _TargetCard extends StatelessWidget {
  const _TargetCard({required this.run});
  final StressRun run;

  @override
  Widget build(BuildContext context) {
    final c = context.rig;
    final sc = context.sc;
    final t = run.scenario.target;
    final reject = t.kind == StressTargetKind.rejectBelow;
    final value = run.progressValue;
    final double frac;
    final String now;
    if (reject) {
      frac = (value / t.value).clamp(0.0, 1.0);
      now = '${(value * 100).toStringAsFixed(1)}% / ${(t.value * 100).round()}%';
    } else {
      frac = (value / t.value).clamp(0.0, 1.0);
      now = '${_num1(value)} / ${_num(t.value)} ${t.kind == StressTargetKind.serveReq ? 'req/s' : 'tok/s'}';
    }
    final ok = reject ? value < t.value : value >= t.value;
    final col = ok ? c.money : (reject ? c.danger : c.cyan);
    return Container(
      padding: EdgeInsets.all(10 * sc),
      decoration: c.panel(col, radius: 10, glow: false).copyWith(color: c.cardBg),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Caps(reject ? 'DITOLAK SEJAUH INI' : 'TARGET', color: col),
          const Spacer(),
          Text(now, style: Tokens.mono(size: 13 * sc, color: c.text, weight: FontWeight.w800)),
        ]),
        SizedBox(height: 6 * sc),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(value: frac, minHeight: 6 * sc, color: col, backgroundColor: c.rigBorder),
        ),
        SizedBox(height: 6 * sc),
        Text(
          reject
              ? (run.scenario.surge == null
                  ? 'Tahan sampai waktu habis.'
                  : 'Lonjakan user ×${run.scenario.surge!.multAt(run.t).toStringAsFixed(2)}. Tahan sampai waktu habis.')
              : ok
                  ? 'Tahan ${(Balance.stressHoldSeconds - run.held).clamp(0, 9).toStringAsFixed(1)} detik lagi...'
                  : t.noThrottle
                      ? 'Sekali throttle = gagal.'
                      : 'Tahan ${_num(Balance.stressHoldSeconds)} detik buat menang.',
          style: Tokens.ui(size: 11 * sc, color: c.textDim),
        ),
      ]),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value, this.color, {this.sub});
  final String label;
  final String value;
  final Color color;
  final String? sub;

  @override
  Widget build(BuildContext context) {
    final c = context.rig;
    final sc = context.sc;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 7 * sc, vertical: 5 * sc),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
        Text(sub ?? label, style: Tokens.mono(size: 8.5 * sc, color: sub != null ? c.danger : color, letterSpacing: 1)),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(value, style: Tokens.mono(size: 12 * sc, color: c.text, weight: FontWeight.w700)),
        ),
      ]),
    );
  }
}

class _SandboxCard extends StatelessWidget {
  const _SandboxCard({required this.run, required this.id, required this.fix, required this.onBuy});
  final StressRun run;
  final UpgradeId id;
  final bool fix;
  final bool Function() onBuy;

  @override
  Widget build(BuildContext context) {
    final c = context.rig;
    final sc = context.sc;
    final locked = run.isLocked(id);
    final p = Preview.of(run.s, run.chip, id);
    final label = locked
        ? 'KUNCI'
        : p.maxed
            ? 'MAX'
            : !p.available
                ? '—'
                : Fmt.money(p.price);
    return Container(
      padding: EdgeInsets.all(7 * sc),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(Tokens.rCard),
        border: Border.all(color: locked ? c.danger.withValues(alpha: 0.4) : (fix ? c.bottleneck : c.cardBorder), width: 1.5),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          if (Upgrades.def(id).scope == UpgradeScope.cluster) ...[
            Text('C${run.s.chips[run.chip].selectedCluster + 1} ', style: Tokens.mono(size: 8.5 * sc, color: c.selected)),
          ],
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(id == UpgradeId.clusterSlot ? '+ CLUSTER' : upgradeName(id),
                  style: Tokens.ui(size: 11 * sc, color: locked ? c.textMuted : c.text, weight: FontWeight.w800)),
            ),
          ),
        ]),
        Text(locked ? 'TERKUNCI' : 'LV ${p.level}', style: Tokens.mono(size: 8.5 * sc, color: c.textMuted)),
        const Spacer(),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(children: [
            Text(formatPreview(p.current, p.unit), style: Tokens.mono(size: 12 * sc, color: c.textDim)),
            if (p.next != null && !locked) ...[
              Text(' → ', style: Tokens.mono(size: 10 * sc, color: c.textMuted)),
              Text(formatPreview(p.next!, p.unit),
                  style: Tokens.mono(size: 12 * sc, color: c.money, weight: FontWeight.w700)),
            ],
          ]),
        ),
        const Spacer(),
        BuyButton(label: label, enabled: run.canBuy(id), height: 26, onTap: onBuy),
      ]),
    );
  }
}

class _PausedOverlay extends StatelessWidget {
  const _PausedOverlay({required this.onResume});
  final VoidCallback onResume;

  @override
  Widget build(BuildContext context) {
    final c = context.rig;
    final sc = context.sc;
    return GestureDetector(
      onTap: onResume,
      child: ColoredBox(
        color: c.scrim,
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.pause_circle_outline, size: 48 * sc, color: c.cyan),
            SizedBox(height: 6 * sc),
            Text('PAUSE', style: Tokens.mono(size: 18 * sc, color: c.text, weight: FontWeight.w800, letterSpacing: 2)),
            Text('tap buat lanjut', style: Tokens.ui(size: 12 * sc, color: c.textDim)),
          ]),
        ),
      ),
    );
  }
}

class _ResultOverlay extends ConsumerWidget {
  const _ResultOverlay({required this.view});
  final StressView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.rig;
    final sc = context.sc;
    final r = view.run.result!;
    final reward = view.reward;
    final col = r.won ? c.money : c.danger;
    final ctl = ref.read(stressProvider.notifier);
    return ColoredBox(
      color: c.scrim,
      child: Center(
        child: Container(
          margin: EdgeInsets.symmetric(horizontal: 28 * sc),
          padding: EdgeInsets.all(16 * sc),
          decoration: c.panel(col, radius: 12).copyWith(color: c.cardBg),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(r.won ? 'LULUS' : 'GAGAL',
                textAlign: TextAlign.center,
                style: Tokens.mono(size: 24 * sc, color: col, weight: FontWeight.w800, letterSpacing: 3)),
            SizedBox(height: 6 * sc),
            Center(child: _Stars(r.stars, size: 30)),
            SizedBox(height: 6 * sc),
            Text(r.reason, textAlign: TextAlign.center, style: Tokens.ui(size: 12 * sc, color: c.textDim)),
            SizedBox(height: 10 * sc),
            _Line('Target tercapai', r.won),
            _Line('Sisa budget ${(r.budgetLeft * 100).round()}% (≥ ${(Balance.stressBudgetStar * 100).round()}%)',
                r.won && r.budgetLeft >= Balance.stressBudgetStar),
            _Line('Akhir tanpa request ditolak', r.stars >= 3),
            if (reward != null && (reward.gems > 0 || reward.parameters > 0)) ...[
              SizedBox(height: 10 * sc),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                if (reward.gems > 0) ...[
                  Icon(Icons.diamond_outlined, size: 16 * sc, color: c.users),
                  SizedBox(width: 3 * sc),
                  Text('+${reward.gems}', style: Tokens.mono(size: 15 * sc, color: c.usersLight, weight: FontWeight.w800)),
                  SizedBox(width: 12 * sc),
                ],
                if (reward.parameters > 0)
                  Text('+${reward.parameters.round()} P',
                      style: Tokens.mono(size: 15 * sc, color: c.hbm, weight: FontWeight.w800)),
              ]),
            ],
            SizedBox(height: 14 * sc),
            BuyButton(
              label: 'ULANG',
              enabled: true,
              height: 36,
              onTap: () {
                ctl.start(view.run.scenario, daily: view.daily);
                return false;
              },
            ),
            SizedBox(height: 6 * sc),
            GestureDetector(
              onTap: ctl.quit,
              child: Padding(
                padding: EdgeInsets.all(6 * sc),
                child: Text('SELESAI',
                    textAlign: TextAlign.center, style: Tokens.mono(size: 12 * sc, color: c.textDim, weight: FontWeight.w700)),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.text, this.ok);
  final String text;
  final bool ok;

  @override
  Widget build(BuildContext context) {
    final c = context.rig;
    final sc = context.sc;
    return Padding(
      padding: EdgeInsets.only(top: 3 * sc),
      child: Row(children: [
        Icon(ok ? Icons.check_circle_outline : Icons.radio_button_unchecked,
            size: 14 * sc, color: ok ? c.money : c.textMuted),
        SizedBox(width: 6 * sc),
        Expanded(child: Text(text, style: Tokens.ui(size: 11.5 * sc, color: ok ? c.text : c.textMuted))),
      ]),
    );
  }
}
