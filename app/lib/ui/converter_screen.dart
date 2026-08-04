import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../brand.dart';

/// A kitchen unit converter: volume, weight, and oven temperature.
class ConverterScreen extends StatefulWidget {
  const ConverterScreen({super.key});
  @override
  State<ConverterScreen> createState() => _ConverterScreenState();
}

class _ConverterScreenState extends State<ConverterScreen> {
  final _ctrl = TextEditingController(text: '1');
  int _cat = 0; // 0 volume, 1 weight, 2 temperature
  late String _from = _volume.keys.first;

  // factors to a base unit (ml / g)
  static const _volume = <String, double>{
    'tsp': 4.92892,
    'tbsp': 14.7868,
    'fl oz': 29.5735,
    'cup': 236.588,
    'pint': 473.176,
    'quart': 946.353,
    'ml': 1,
    'liter': 1000,
    'gallon': 3785.41,
  };
  static const _weight = <String, double>{
    'g': 1,
    'kg': 1000,
    'oz': 28.3495,
    'lb': 453.592,
  };

  Map<String, double> get _units => _cat == 0 ? _volume : _weight;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _setCat(int c) {
    setState(() {
      _cat = c;
      if (c == 0) _from = _volume.keys.first;
      if (c == 1) _from = _weight.keys.first;
      if (c == 2) _from = 'C';
    });
  }

  double get _value => double.tryParse(_ctrl.text.trim()) ?? 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Unit converter',
            style: TextStyle(fontFamily: Brand.displayFace, fontSize: 20)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<int>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 0, label: Text('Volume')),
              ButtonSegment(value: 1, label: Text('Weight')),
              ButtonSegment(value: 2, label: Text('Temp')),
            ],
            selected: {_cat},
            onSelectionChanged: (s) => _setCat(s.first),
            style: ButtonStyle(
              foregroundColor: WidgetStateProperty.resolveWith((st) =>
                  st.contains(WidgetState.selected) ? Colors.white : Brand.ink),
              backgroundColor: WidgetStateProperty.resolveWith((st) =>
                  st.contains(WidgetState.selected) ? Brand.leaf : null),
            ),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _ctrl,
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true, signed: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.\-]'))
            ],
            onChanged: (_) => setState(() {}),
            style: const TextStyle(fontFamily: Brand.displayFace, fontSize: 26),
            decoration: InputDecoration(
              labelText: 'Amount',
              filled: true,
              fillColor: Brand.wash,
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 14),
          Text('FROM',
              style: TextStyle(
                  fontSize: 11,
                  letterSpacing: 1,
                  fontWeight: FontWeight.w700,
                  color: Brand.leaf)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 4, children: [
            for (final u in _cat == 2 ? const ['C', 'F'] : _units.keys)
              ChoiceChip(
                label: Text(_cat == 2 ? '°$u' : u),
                selected: _from == u,
                showCheckmark: false,
                backgroundColor: Brand.wash,
                selectedColor: Brand.leaf,
                side: BorderSide(color: Brand.rule),
                labelStyle: TextStyle(
                    color: _from == u ? Colors.white : Brand.ink, fontSize: 13),
                onSelected: (_) => setState(() => _from = u),
              ),
          ]),
          const SizedBox(height: 22),
          Divider(color: Brand.rule),
          const SizedBox(height: 8),
          ..._cat == 2 ? _tempResults() : _unitResults(),
        ],
      ),
    );
  }

  List<Widget> _unitResults() {
    final base = _value * _units[_from]!;
    return [
      for (final e in _units.entries)
        if (e.key != _from) _resultRow(e.key, _fmt(base / e.value)),
    ];
  }

  List<Widget> _tempResults() {
    final v = _value;
    if (_from == 'C') {
      return [
        _resultRow('°F', _fmt(v * 9 / 5 + 32)),
        _resultRow('Gas mark', _gasMark(v * 9 / 5 + 32)),
      ];
    }
    return [
      _resultRow('°C', _fmt((v - 32) * 5 / 9)),
      _resultRow('Gas mark', _gasMark(v)),
    ];
  }

  Widget _resultRow(String unit, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(unit, style: TextStyle(color: Brand.muted, fontSize: 15)),
          Text(value,
              style: TextStyle(
                  fontFamily: Brand.displayFace,
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: Brand.ink)),
        ]),
      );

  static String _fmt(double v) {
    if (v == v.roundToDouble()) return v.toStringAsFixed(0);
    final s = v.toStringAsFixed(v.abs() < 1 ? 3 : 2);
    return s.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
  }

  static String _gasMark(double f) {
    if (f < 275) return '¼–½';
    const marks = [
      (275, '1'), (300, '2'), (325, '3'), (350, '4'), (375, '5'),
      (400, '6'), (425, '7'), (450, '8'), (475, '9')
    ];
    var best = marks.first;
    for (final m in marks) {
      if ((f - m.$1).abs() < (f - best.$1).abs()) best = m;
    }
    return best.$2;
  }
}
