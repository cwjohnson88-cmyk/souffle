import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../brand.dart';
import '../models.dart';
import 'converter_screen.dart';

/// Cook Mode — a hands-free, one-step-at-a-time full-screen view for cooking.
/// Big type, the screen stays awake, and the ingredient list is a tap away.
class CookModeScreen extends StatefulWidget {
  final Recipe recipe;
  const CookModeScreen(this.recipe, {super.key});
  @override
  State<CookModeScreen> createState() => _CookModeScreenState();
}

class _CookModeScreenState extends State<CookModeScreen> {
  final _pc = PageController();
  int _step = 0;
  Timer? _ticker;
  int _remaining = 0; // seconds left on the running timer
  String _timerLabel = '';

  @override
  void initState() {
    super.initState();
    // Best-effort: keep the screen on with messy hands. Never fatal if it fails.
    WakelockPlus.enable().catchError((_) {});
  }

  @override
  void dispose() {
    _ticker?.cancel();
    WakelockPlus.disable().catchError((_) {});
    _pc.dispose();
    super.dispose();
  }

  // ---- timers ----
  /// Durations mentioned in a step, e.g. "15-20 minutes" -> [(20 min, "20 min")].
  List<({int seconds, String label})> _durationsIn(String text) {
    final re = RegExp(
        r'(\d+)(?:\s*(?:-|–|to)\s*(\d+))?\s*(hours?|hrs?|minutes?|mins?|seconds?|secs?)',
        caseSensitive: false);
    final out = <({int seconds, String label})>[];
    final seen = <int>{};
    for (final m in re.allMatches(text)) {
      final n = int.parse(m.group(2) ?? m.group(1)!); // higher end of a range
      final u = m.group(3)!.toLowerCase();
      final unit = u.startsWith('h') ? 3600 : (u.startsWith('m') ? 60 : 1);
      final secs = n * unit;
      if (secs <= 0 || secs > 6 * 3600 || !seen.add(secs)) continue;
      final label = u.startsWith('h')
          ? '$n hr'
          : (u.startsWith('m') ? '$n min' : '$n sec');
      out.add((seconds: secs, label: label));
    }
    return out;
  }

  void _startTimer(int seconds, String label) {
    _ticker?.cancel();
    HapticFeedback.selectionClick();
    setState(() {
      _remaining = seconds;
      _timerLabel = label;
    });
    _ticker = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_remaining <= 1) {
        t.cancel();
        _ticker = null;
        setState(() => _remaining = 0);
        _alarm();
      } else {
        setState(() => _remaining--);
      }
    });
  }

  void _cancelTimer() {
    _ticker?.cancel();
    _ticker = null;
    setState(() => _remaining = 0);
  }

  Future<void> _alarm() async {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        backgroundColor: Brand.leafFill,
        content: Text('⏲  $_timerLabel timer done!'),
        duration: const Duration(seconds: 6)));
    // buzz a few times
    for (var i = 0; i < 4; i++) {
      HapticFeedback.heavyImpact();
      await Future.delayed(const Duration(milliseconds: 400));
    }
  }

  String _mmss(int s) =>
      '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';

  List<MethodStep> get _steps => widget.recipe.method;

  void _go(int i) {
    HapticFeedback.selectionClick();
    _pc.animateToPage(i,
        duration: const Duration(milliseconds: 240), curve: Curves.easeOut);
  }

  @override
  Widget build(BuildContext context) {
    final n = _steps.length;
    return Scaffold(
      backgroundColor: Brand.paper,
      body: SafeArea(
        child: Column(children: [
          // header: name + close
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
            child: Row(children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Text(
                    widget.recipe.name.isEmpty
                        ? 'Cooking'
                        : widget.recipe.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontFamily: Brand.displayFace,
                        fontSize: 18,
                        color: Brand.ink),
                  ),
                ),
              ),
              IconButton(
                icon: Icon(Icons.straighten, color: Brand.leaf),
                tooltip: 'Unit converter',
                onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const ConverterScreen())),
              ),
              TextButton.icon(
                onPressed: _showIngredients,
                icon: const Icon(Icons.list_alt, size: 18),
                label: const Text('Ingredients'),
                style: TextButton.styleFrom(foregroundColor: Brand.leaf),
              ),
              IconButton(
                icon: Icon(Icons.close, color: Brand.muted),
                tooltip: 'Exit cook mode',
                onPressed: () => Navigator.pop(context),
              ),
            ]),
          ),
          // progress bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: n == 0 ? 0 : (_step + 1) / n,
                minHeight: 6,
                backgroundColor: Brand.rule,
                valueColor: AlwaysStoppedAnimation(Brand.leaf),
              ),
            ),
          ),
          // steps
          Expanded(
            child: PageView.builder(
              controller: _pc,
              itemCount: n,
              onPageChanged: (i) => setState(() => _step = i),
              itemBuilder: (_, i) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('STEP ${i + 1} of $n',
                          style: TextStyle(
                              fontSize: 13,
                              letterSpacing: 2,
                              fontWeight: FontWeight.w700,
                              color: Brand.leaf)),
                      const SizedBox(height: 20),
                      if (_steps[i].lead.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Text(_steps[i].lead,
                              style: TextStyle(
                                  fontFamily: Brand.displayFace,
                                  fontSize: 22,
                                  fontWeight: FontWeight.w700,
                                  color: Brand.ink)),
                        ),
                      Text(_steps[i].text,
                          style: TextStyle(
                              fontSize: 26, height: 1.5, color: Brand.inkSoft)),
                      const SizedBox(height: 20),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final d in _durationsIn(_steps[i].text))
                          ActionChip(
                            avatar: Icon(Icons.timer_outlined,
                                size: 18, color: Brand.leaf),
                            label: Text('Start ${d.label}'),
                            backgroundColor: Brand.wash,
                            side: BorderSide(color: Brand.rule),
                            onPressed: () => _startTimer(d.seconds, d.label),
                          ),
                      ]),
                    ]),
              ),
            ),
          ),
          if (_ticker != null || _remaining > 0) _timerBar(),
          _controls(n),
        ]),
      ),
    );
  }

  Widget _timerBar() {
    final done = _remaining == 0;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 4),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
          color: done ? Brand.chili.withValues(alpha: 0.15) : Brand.wash,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: done ? Brand.chili : Brand.leaf)),
      child: Row(children: [
        Icon(Icons.timer, color: done ? Brand.chili : Brand.leaf),
        const SizedBox(width: 10),
        Text(done ? 'Time\'s up — $_timerLabel' : _mmss(_remaining),
            style: TextStyle(
                fontFamily: Brand.displayFace,
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: done ? Brand.chili : Brand.ink)),
        const Spacer(),
        TextButton(
          onPressed: _cancelTimer,
          child: Text(done ? 'Dismiss' : 'Cancel',
              style: TextStyle(color: Brand.muted)),
        ),
      ]),
    );
  }

  Widget _controls(int n) {
    final last = _step >= n - 1;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
      child: Row(children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: _step == 0 ? null : () => _go(_step - 1),
            icon: const Icon(Icons.arrow_back, size: 18),
            label: const Text('Back'),
            style: OutlinedButton.styleFrom(
                foregroundColor: Brand.leaf,
                side: BorderSide(
                    color: _step == 0 ? Brand.rule : Brand.leaf),
                minimumSize: const Size.fromHeight(52)),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 2,
          child: FilledButton.icon(
            onPressed: () => last ? Navigator.pop(context) : _go(_step + 1),
            icon: Icon(last ? Icons.check : Icons.arrow_forward, size: 18),
            label: Text(last ? 'Done' : 'Next step'),
            style: FilledButton.styleFrom(
                backgroundColor: Brand.leafFill,
                minimumSize: const Size.fromHeight(52)),
          ),
        ),
      ]),
    );
  }

  void _showIngredients() {
    final r = widget.recipe;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Brand.paper,
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.9,
        builder: (_, scroll) => ListView(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: [
            Text('Ingredients',
                style: TextStyle(
                    fontFamily: Brand.displayFace, fontSize: 22, color: Brand.ink)),
            const SizedBox(height: 12),
            for (final g in r.groups) ...[
              if (g.label != null && g.label!.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8, bottom: 4),
                  child: Text(g.label!,
                      style: TextStyle(
                          fontWeight: FontWeight.w700, color: Brand.leaf)),
                ),
              for (final it in g.items)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Text('•  ${it.text}',
                      style: TextStyle(
                          fontSize: 17, height: 1.4, color: Brand.inkSoft)),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
