import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/fmt.dart';
import '../core/theme.dart';

// ───────────── Layout ─────────────

class PageHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  const PageHeader(this.title, {super.key, this.subtitle, this.actions = const []});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        runSpacing: 12,
        spacing: 12,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Small orange accent bar, echoing the site's highlighted buttons
              Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFFFFD54F), Color(0xFFFFB300)]),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              Text(
                title,
                style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: Color(0xFF0D2340), letterSpacing: -0.3),
              ),
              if (subtitle != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(subtitle!, style: const TextStyle(color: AppColors.muted)),
                ),
            ],
          ),
          Wrap(spacing: 8, runSpacing: 8, children: actions),
        ],
      ),
    );
  }
}

/// Scrollable page body with consistent padding.
class PageBody extends StatelessWidget {
  final List<Widget> children;
  const PageBody({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    return SingleChildScrollView(
      padding: EdgeInsets.all(w < 700 ? 14 : 28),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );
  }
}

class AppCard extends StatelessWidget {
  final String? title;
  final Widget child;
  final List<Widget> actions;
  final EdgeInsets padding;
  const AppCard({super.key, this.title, required this.child, this.actions = const [], this.padding = const EdgeInsets.all(20)});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (title != null || actions.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Row(
                  children: [
                    if (title != null)
                      Expanded(
                        child: Text(title!, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                      ),
                    ...actions,
                  ],
                ),
              ),
            child,
          ],
        ),
      ),
    );
  }
}

/// Responsive grid of equal-width tiles.
class ResponsiveGrid extends StatelessWidget {
  final List<Widget> children;
  final double minTileWidth;
  final double spacing;
  const ResponsiveGrid({super.key, required this.children, this.minTileWidth = 220, this.spacing = 16});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final cols = (c.maxWidth / (minTileWidth + spacing)).floor().clamp(1, 6);
        final w = (c.maxWidth - spacing * (cols - 1)) / cols;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [for (final ch in children) SizedBox(width: w, child: ch)],
        );
      },
    );
  }
}

class StatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final String? hint;
  final VoidCallback? onTap;
  const StatCard({super.key, required this.icon, required this.label, required this.value, this.color = AppColors.primary, this.hint, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                child: Icon(icon, color: color),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                    const SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                    ),
                    if (hint != null)
                      Text(
                        hint!,
                        style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w500),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class StatusChip extends StatelessWidget {
  final String? status;
  const StatusChip(this.status, {super.key});

  static Color colorFor(String s) {
    switch (s) {
      case 'COMPLETED':
      case 'PAID':
      case 'VERIFIED':
      case 'DISPENSED':
      case 'AVAILABLE':
      case 'APPROVED':
      case 'PRESENT':
      case 'CLOSED':
      case 'ACTIVE':
      case 'NORMAL':
      case 'DISCHARGED':
      case 'OK':
        return AppColors.success;
      case 'CANCELLED':
      case 'NO_SHOW':
      case 'REJECTED':
      case 'ABSENT':
      case 'CRITICAL':
      case 'OCCUPIED':
      case 'LOW':
      case 'URGENT':
      case 'EXPIRED':
        return AppColors.danger;
      case 'PARTIALLY_PAID':
      case 'PARTIAL':
      case 'PENDING':
      case 'HALF_DAY':
      case 'HIGH':
      case 'IN_PROGRESS':
      case 'SAMPLE_COLLECTED':
      case 'RESULTED':
      case 'MAINTENANCE':
      case 'ISSUED':
      case 'LEAVE':
      case 'ON_LEAVE':
        return AppColors.warning;
      case 'IN_CONSULTATION':
      case 'CHECKED_IN':
      case 'ADMITTED':
      case 'OPEN':
        return AppColors.info;
      default:
        return AppColors.muted;
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = status ?? '-';
    final c = colorFor(s);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
      child: Text(
        Fmt.label(s),
        style: TextStyle(color: c, fontWeight: FontWeight.w600, fontSize: 12),
      ),
    );
  }
}

class KeyValue extends StatelessWidget {
  final String label;
  final String? value;
  final Widget? child;
  const KeyValue(this.label, this.value, {super.key, this.child});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 150,
            child: Text(label, style: const TextStyle(color: AppColors.muted)),
          ),
          Expanded(
            child: child ?? SelectableText(value == null || value!.isEmpty ? '-' : value!, style: const TextStyle(fontWeight: FontWeight.w500)),
          ),
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  final String text;
  final IconData icon;
  const EmptyState(this.text, {super.key, this.icon = Icons.inbox_outlined});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 36),
    child: Column(
      children: [
        Icon(icon, size: 44, color: const Color(0xFFB7C5CA)),
        const SizedBox(height: 10),
        Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.muted),
        ),
      ],
    ),
  );
}

class ErrorBox extends StatelessWidget {
  final Object error;
  final VoidCallback? onRetry;
  const ErrorBox(this.error, {super.key, this.onRetry});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(24),
    child: Column(
      children: [
        const Icon(Icons.error_outline, color: AppColors.danger, size: 40),
        const SizedBox(height: 8),
        Text('$error', textAlign: TextAlign.center),
        if (onRetry != null) TextButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: const Text('Try again')),
      ],
    ),
  );
}

/// Loads data with [load] and builds it; [reload] refetches. Shows a spinner and errors.
class Loader<T> extends StatefulWidget {
  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data, VoidCallback reload) builder;
  const Loader({super.key, required this.load, required this.builder});

  @override
  State<Loader<T>> createState() => LoaderState<T>();
}

class LoaderState<T> extends State<Loader<T>> {
  late Future<T> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.load();
  }

  void reload() => setState(() => _future = widget.load());

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<T>(
      future: _future,
      builder: (context, s) {
        if (s.hasError) return ErrorBox(s.error!, onRetry: reload);
        if (!s.hasData) {
          return const Padding(
            padding: EdgeInsets.all(40),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        return widget.builder(context, s.data as T, reload);
      },
    );
  }
}

/// Horizontally scrollable data table.
class TableCard extends StatelessWidget {
  final List<String> columns;
  final List<DataRow> rows;
  final String empty;
  const TableCard({super.key, required this.columns, required this.rows, this.empty = 'Nothing to show'});

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return EmptyState(empty);
    return LayoutBuilder(
      builder: (context, c) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: c.maxWidth),
          child: DataTable(
            columnSpacing: 24,
            horizontalMargin: 12,
            showCheckboxColumn: false,
            columns: [for (final c in columns) DataColumn(label: Text(c))],
            rows: rows,
          ),
        ),
      ),
    );
  }
}

// ───────────── Feedback ─────────────

void showSnack(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(message), behavior: SnackBarBehavior.floating, width: 460, backgroundColor: error ? AppColors.danger : const Color(0xFF14284A)),
  );
}

/// Runs an API action, shows the server's message on failure, and a success message.
Future<T?> runAction<T>(BuildContext context, Future<T> Function() action, {String? success}) async {
  try {
    final r = await action();
    if (success != null && context.mounted) showSnack(context, success);
    return r;
  } catch (e) {
    if (context.mounted) showSnack(context, e is ApiError ? e.message : 'Something went wrong: $e', error: true);
    return null;
  }
}

Future<bool> confirm(BuildContext context, String title, String message, {String ok = 'Confirm', bool danger = false}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(
          style: danger ? FilledButton.styleFrom(backgroundColor: AppColors.danger) : null,
          onPressed: () => Navigator.pop(c, true),
          child: Text(ok),
        ),
      ],
    ),
  );
  return r == true;
}

/// Standard form dialog. [onSave] returns true to close. Shows server errors inline.
Future<dynamic> showFormDialog(
  BuildContext context, {
  required String title,
  required Widget Function(BuildContext context, StateSetter setState) body,
  required Future<dynamic> Function() onSave,
  String saveLabel = 'Save',
  double width = 560,
}) {
  final formKey = GlobalKey<FormState>();
  return showDialog<dynamic>(
    context: context,
    barrierDismissible: false,
    builder: (dctx) {
      bool busy = false;
      String? error;
      return StatefulBuilder(
        builder: (ctx, setState) {
          return AlertDialog(
            title: Text(title),
            content: SizedBox(
              width: width,
              child: Form(
                key: formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (error != null)
                        Container(
                          margin: const EdgeInsets.only(bottom: 14),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(color: AppColors.danger.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(8)),
                          child: Text(error!, style: const TextStyle(color: AppColors.danger)),
                        ),
                      body(ctx, setState),
                    ],
                  ),
                ),
              ),
            ),
            actions: [
              TextButton(onPressed: busy ? null : () => Navigator.pop(dctx), child: const Text('Cancel')),
              FilledButton(
                onPressed: busy
                    ? null
                    : () async {
                        if (!formKey.currentState!.validate()) return;
                        setState(() {
                          busy = true;
                          error = null;
                        });
                        try {
                          final r = await onSave();
                          if (dctx.mounted) Navigator.pop(dctx, r);
                        } catch (e) {
                          setState(() {
                            busy = false;
                            error = e is ApiError ? e.message : '$e';
                          });
                        }
                      },
                child: busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : Text(saveLabel),
              ),
            ],
          );
        },
      );
    },
  );
}

// ───────────── Form fields ─────────────

String? requiredField(String? v) => v == null || v.trim().isEmpty ? 'Required' : null;

class Field extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final bool required;
  final TextInputType? keyboard;
  final int maxLines;
  final String? Function(String?)? validator;
  final bool obscure;
  final String? hint;
  final Widget? prefix;
  const Field(
    this.controller,
    this.label, {
    super.key,
    this.required = false,
    this.keyboard,
    this.maxLines = 1,
    this.validator,
    this.obscure = false,
    this.hint,
    this.prefix,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboard,
        maxLines: maxLines,
        obscureText: obscure,
        decoration: InputDecoration(labelText: required ? '$label *' : label, hintText: hint, prefixIcon: prefix),
        validator: (v) {
          if (required && (v == null || v.trim().isEmpty)) return 'Required';
          if (keyboard == TextInputType.number && v != null && v.isNotEmpty && num.tryParse(v) == null) return 'Enter a number';
          return validator?.call(v);
        },
      ),
    );
  }
}

class Dropdown<T> extends StatelessWidget {
  final String label;
  final T? value;
  final List<(T, String)> items;
  final ValueChanged<T?> onChanged;
  final bool required;
  const Dropdown({super.key, required this.label, required this.value, required this.items, required this.onChanged, this.required = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: DropdownButtonFormField<T>(
        initialValue: items.any((i) => i.$1 == value) ? value : null,
        isExpanded: true,
        decoration: InputDecoration(labelText: required ? '$label *' : label),
        items: [
          for (final i in items)
            DropdownMenuItem(
              value: i.$1,
              child: Text(i.$2, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: onChanged,
        validator: required ? (v) => v == null ? 'Required' : null : null,
      ),
    );
  }
}

class DateField extends StatelessWidget {
  final String label;
  final DateTime? value;
  final ValueChanged<DateTime> onChanged;
  final DateTime? first;
  final DateTime? last;
  final bool required;
  const DateField({super.key, required this.label, required this.value, required this.onChanged, this.first, this.last, this.required = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: FormField<DateTime>(
        initialValue: value,
        validator: required ? (_) => value == null ? 'Required' : null : null,
        builder: (state) => InkWell(
          onTap: () async {
            final lo = first ?? DateTime(1900), hi = last ?? DateTime(2100);
            var init = value ?? DateTime.now();
            // The picker refuses a start date outside its range (e.g. "To" before the chosen "From").
            if (init.isBefore(lo)) init = lo;
            if (init.isAfter(hi)) init = hi;
            final d = await showDatePicker(context: context, initialDate: init, firstDate: lo, lastDate: hi);
            if (d != null) {
              onChanged(d);
              state.didChange(d);
            }
          },
          child: InputDecorator(
            decoration: InputDecoration(
              labelText: required ? '$label *' : label,
              errorText: state.errorText,
              suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
            ),
            child: Text(value == null ? '' : Fmt.date(value!.toIso8601String())),
          ),
        ),
      ),
    );
  }
}

/// Search-as-you-type patient selector.
class PatientPicker extends StatelessWidget {
  final ValueChanged<Map<String, dynamic>?> onSelected;
  final Map<String, dynamic>? initial;
  const PatientPicker({super.key, required this.onSelected, this.initial});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Autocomplete<Map<String, dynamic>>(
        initialValue: initial == null ? null : TextEditingValue(text: '${Fmt.patientName(initial)} (${initial!['mrn']})'),
        displayStringForOption: (p) => '${Fmt.patientName(p)} (${p['mrn']})',
        optionsBuilder: (v) async {
          if (v.text.trim().length < 2) return const [];
          final r = await api.get('/patients', query: {'q': v.text.trim(), 'size': 10});
          return List<Map<String, dynamic>>.from(r['content']);
        },
        onSelected: onSelected,
        fieldViewBuilder: (context, controller, focus, onSubmit) => TextFormField(
          controller: controller,
          focusNode: focus,
          decoration: const InputDecoration(labelText: 'Patient *', hintText: 'Type name, MRN, NIC or phone', prefixIcon: Icon(Icons.search)),
          validator: (v) => v == null || v.isEmpty ? 'Select a patient' : null,
        ),
        optionsViewBuilder: (context, onSel, options) => Align(
          alignment: Alignment.topLeft,
          child: Material(
            elevation: 4,
            borderRadius: BorderRadius.circular(10),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 280, maxWidth: 520),
              child: ListView(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                children: [
                  for (final p in options)
                    ListTile(
                      dense: true,
                      leading: CircleAvatar(radius: 16, child: Text(p['firstName'][0])),
                      title: Text(Fmt.patientName(p)),
                      subtitle: Text('${p['mrn']} · ${p['phone']} · ${p['age']} yrs'),
                      onTap: () => onSel(p),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Simple vertical bar chart (no external chart package needed).
class BarChart extends StatelessWidget {
  final List<(String, double)> data;
  final Color color;
  final String Function(double) valueLabel;
  const BarChart({super.key, required this.data, this.color = AppColors.primary, required this.valueLabel});

  @override
  Widget build(BuildContext context) {
    final max = data.fold<double>(0, (m, e) => e.$2 > m ? e.$2 : m);
    return SizedBox(
      height: 220,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final d in data)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Tooltip(
                      message: valueLabel(d.$2),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 500),
                        height: max == 0 ? 2 : (d.$2 / max) * 160 + 2,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(colors: [color.withValues(alpha: 0.65), color], begin: Alignment.topCenter, end: Alignment.bottomCenter),
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(d.$1, style: const TextStyle(fontSize: 11, color: AppColors.muted)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Debounces search box input.
class SearchBox extends StatefulWidget {
  final String hint;
  final ValueChanged<String> onChanged;
  final double width;
  const SearchBox({super.key, required this.hint, required this.onChanged, this.width = 320});

  @override
  State<SearchBox> createState() => _SearchBoxState();
}

class _SearchBoxState extends State<SearchBox> {
  Timer? _t;

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: widget.width,
    child: TextField(
      decoration: InputDecoration(hintText: widget.hint, prefixIcon: const Icon(Icons.search)),
      onChanged: (v) {
        _t?.cancel();
        _t = Timer(const Duration(milliseconds: 350), () => widget.onChanged(v.trim()));
      },
    ),
  );
}
