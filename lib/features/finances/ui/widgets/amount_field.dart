import 'package:arca/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/formatters/money_formatter.dart';

/// Evaluador aritmético seguro para expresiones con +, -, *, / y paréntesis.
abstract final class AmountCalculator {
  static bool hasOperators(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return false;
    for (var i = 0; i < trimmed.length; i++) {
      final ch = trimmed[i];
      if (ch == '+' ||
          ch == '*' ||
          ch == '/' ||
          ch == '×' ||
          ch == '÷' ||
          ch == '(' ||
          ch == ')') {
        return true;
      }
      if (ch == '-' && i > 0) return true;
    }
    return false;
  }

  static double? evaluate(String rawInput) {
    final normalized = rawInput
        .replaceAll('×', '*')
        .replaceAll('÷', '/')
        .replaceAll('=', '')
        .trim();
    if (normalized.isEmpty) return null;

    final parser = _ExprParser(normalized);
    final result = parser.parse();
    if (result == null || !result.isFinite) return null;
    return result;
  }

  static int? evaluateToCents(String rawInput) {
    final value = evaluate(rawInput);
    if (value == null || !value.isFinite) return null;
    if (value.abs() > 9999999999) return null;
    return (value * 100).round();
  }

  static String formatPlainDecimal(int cents) {
    return (cents / 100.0).toStringAsFixed(2);
  }
}

class _ExprParser {
  final String input;
  int _pos = 0;

  _ExprParser(this.input);

  double? parse() {
    final value = _parseExpression();
    _skipWhitespace();
    if (value == null || _pos != input.length) return null;
    return value;
  }

  void _skipWhitespace() {
    while (_pos < input.length && input.codeUnitAt(_pos) <= 0x20) {
      _pos++;
    }
  }

  double? _parseExpression() {
    final first = _parseTerm();
    if (first == null) return null;
    var left = first;

    while (true) {
      _skipWhitespace();
      if (_pos >= input.length) break;
      final op = input[_pos];
      if (op != '+' && op != '-') break;
      _pos++;
      final right = _parseTerm();
      if (right == null) return null;
      left = op == '+' ? left + right : left - right;
    }
    return left;
  }

  double? _parseTerm() {
    final first = _parseUnary();
    if (first == null) return null;
    var left = first;

    while (true) {
      _skipWhitespace();
      if (_pos >= input.length) break;
      final op = input[_pos];
      if (op != '*' && op != '/') break;
      _pos++;
      final right = _parseUnary();
      if (right == null) return null;
      if (op == '/') {
        if (right == 0) return null;
        left = left / right;
      } else {
        left = left * right;
      }
    }
    return left;
  }

  double? _parseUnary() {
    _skipWhitespace();
    if (_pos >= input.length) return null;
    final ch = input[_pos];
    if (ch == '+') {
      _pos++;
      return _parseUnary();
    }
    if (ch == '-') {
      _pos++;
      final val = _parseUnary();
      return val == null ? null : -val;
    }
    return _parsePrimary();
  }

  double? _parsePrimary() {
    _skipWhitespace();
    if (_pos >= input.length) return null;
    if (input[_pos] == '(') {
      _pos++;
      final inner = _parseExpression();
      _skipWhitespace();
      if (inner == null || _pos >= input.length || input[_pos] != ')') {
        return null;
      }
      _pos++;
      return inner;
    }
    return _parseNumber();
  }

  double? _parseNumber() {
    _skipWhitespace();
    final start = _pos;
    while (_pos < input.length) {
      final ch = input[_pos];
      final isDigit = ch.codeUnitAt(0) >= 0x30 && ch.codeUnitAt(0) <= 0x39;
      if (isDigit || ch == '.' || ch == ',') {
        _pos++;
      } else {
        break;
      }
    }
    if (_pos == start) return null;
    final token = input.substring(start, _pos);
    final cents = MoneyFormatter.parseToCents(token);
    if (cents == null) return null;
    return cents / 100.0;
  }
}

/// Formateador que permite expresiones aritméticas y evalúa automáticamente al
/// ingresar `=`.
class AmountCalculatorFormatter extends TextInputFormatter {
  static final RegExp _allowedChars = RegExp(r'[0-9.,+\-*/() =×÷]');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final buf = StringBuffer();
    var hasEquals = false;
    for (var i = 0; i < newValue.text.length; i++) {
      var ch = newValue.text[i];
      if (!_allowedChars.hasMatch(ch)) continue;
      if (ch == '×') ch = '*';
      if (ch == '÷') ch = '/';
      if (ch == '=') {
        hasEquals = true;
        continue;
      }
      buf.write(ch);
    }

    final filtered = buf.toString();
    if (hasEquals) {
      final cents = AmountCalculator.evaluateToCents(filtered);
      if (cents != null && cents >= 0) {
        final formatted = AmountCalculator.formatPlainDecimal(cents);
        return TextEditingValue(
          text: formatted,
          selection: TextSelection.collapsed(offset: formatted.length),
        );
      }
    }

    if (filtered == newValue.text) {
      return newValue;
    }

    final offset = newValue.selection.extentOffset.clamp(0, filtered.length);
    return TextEditingValue(
      text: filtered,
      selection: TextSelection.collapsed(offset: offset),
    );
  }
}

/// Campo de monto con calculadora integrada (+, -, *, /, paréntesis).
class AmountField extends StatefulWidget {
  final TextEditingController controller;
  final String currency;
  final String? labelText;
  final bool enabled;
  final bool allowZero;
  final bool showQuickOperators;
  final String? Function(String?)? validator;
  final ValueChanged<int?>? onCentsChanged;

  const AmountField({
    super.key,
    required this.controller,
    this.currency = 'USD',
    this.labelText,
    this.enabled = true,
    this.allowZero = false,
    this.showQuickOperators = true,
    this.validator,
    this.onCentsChanged,
  });

  /// Evalúa cualquier expresión pendiente y devuelve los centavos resultantes.
  static int? resolveCents(String rawText) {
    return AmountCalculator.evaluateToCents(rawText);
  }

  @override
  State<AmountField> createState() => _AmountFieldState();
}

class _AmountFieldState extends State<AmountField> {
  final FocusNode _focusNode = FocusNode();
  final AmountCalculatorFormatter _formatter = AmountCalculatorFormatter();

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChanged);
    widget.controller.addListener(_onTextChanged);
  }

  @override
  void didUpdateWidget(covariant AmountField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onTextChanged);
      widget.controller.addListener(_onTextChanged);
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChanged);
    _focusNode.dispose();
    widget.controller.removeListener(_onTextChanged);
    super.dispose();
  }

  void _onFocusChanged() {
    if (!_focusNode.hasFocus) {
      _evaluateAndFormat();
    }
  }

  void _onTextChanged() {
    if (mounted) {
      setState(() {});
    }
    widget.onCentsChanged?.call(
      AmountCalculator.evaluateToCents(widget.controller.text),
    );
  }

  void _evaluateAndFormat() {
    final text = widget.controller.text.trim();
    if (text.isEmpty) return;
    final cents = AmountCalculator.evaluateToCents(text);
    if (cents == null || cents < 0) return;

    final formatted = AmountCalculator.formatPlainDecimal(cents);
    if (widget.controller.text != formatted) {
      widget.controller.value = TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
    }
  }

  void _insertToken(String token) {
    if (!widget.enabled) return;
    if (token == '=') {
      _evaluateAndFormat();
      return;
    }

    final value = widget.controller.value;
    final text = value.text;
    final selection = value.selection;
    final start = selection.isValid ? selection.start : text.length;
    final end = selection.isValid ? selection.end : text.length;

    final nextText = text.replaceRange(start, end, token);
    final nextOffset = start + token.length;
    widget.controller.value = TextEditingValue(
      text: nextText,
      selection: TextSelection.collapsed(offset: nextOffset),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final raw = widget.controller.text;
    final hasOps = AmountCalculator.hasOperators(raw);
    final evaluatedCents = AmountCalculator.evaluateToCents(raw);
    final symbol = MoneyFormatter.symbolFor(widget.currency);

    String? helperText;
    if (hasOps) {
      if (evaluatedCents != null) {
        helperText =
            '= ${MoneyFormatter.formatCents(evaluatedCents, currency: widget.currency)}';
      } else {
        helperText = l10n.txCompleteOperation;
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          controller: widget.controller,
          focusNode: _focusNode,
          enabled: widget.enabled,
          keyboardType: TextInputType.text,
          textInputAction: TextInputAction.next,
          inputFormatters: [_formatter],
          onEditingComplete: () {
            _evaluateAndFormat();
            FocusScope.of(context).nextFocus();
          },
          onFieldSubmitted: (_) => _evaluateAndFormat(),
          decoration: InputDecoration(
            labelText: widget.labelText ?? l10n.commonAmount,
            hintText: l10n.txAmountHint,
            prefixText: '$symbol ',
            helperText: helperText,
            suffixIcon: hasOps
                ? IconButton(
                    tooltip: l10n.txCalculateResult,
                    onPressed: widget.enabled ? _evaluateAndFormat : null,
                    icon: const Icon(
                      Icons.calculate_outlined,
                      semanticLabel: '',
                    ),
                  )
                : null,
          ),
          validator:
              widget.validator ??
              (value) {
                final text = value?.trim() ?? '';
                if (text.isEmpty) {
                  return l10n.txErrorEnterAmount;
                }
                final cents = AmountCalculator.evaluateToCents(text);
                if (cents == null) {
                  return l10n.txErrorInvalidExpression;
                }
                if (widget.allowZero ? cents < 0 : cents <= 0) {
                  return widget.allowZero
                      ? l10n.txErrorNegativeAmount
                      : l10n.txErrorAmountPositive;
                }
                return null;
              },
        ),
        if (widget.showQuickOperators) ...[
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final op in const ['+', '-', '*', '/', '(', ')', '='])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ActionChip(
                      visualDensity: VisualDensity.compact,
                      label: Text(
                        op,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      onPressed: widget.enabled ? () => _insertToken(op) : null,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
