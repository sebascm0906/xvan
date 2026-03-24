import 'dart:async';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:xvanFieldOpt/HR/customers/CustomerInventory/CustInvModel.dart';

class MyInventoryGridScreen extends StatefulWidget {
  final int? customerId;
  const MyInventoryGridScreen({super.key, this.customerId});

  @override
  State<MyInventoryGridScreen> createState() => _MyInventoryGridScreenState();
}

enum Filter { all, near, expired }
enum Sort { expirySoonest, expiryLatest, product, qty1, qty2 }

class _MyInventoryGridScreenState extends State<MyInventoryGridScreen> {
  late Future<List<CustomerInventory>> _future;
  int _rev = 0;

  // UX controls
  final _searchCtl = TextEditingController();
  Timer? _debounce;
  Filter _filter = Filter.all;
  Sort _sort = Sort.expirySoonest;
  bool _hideZero = true;

  bool _isDisposed = false;

  @override
  void initState() {
    super.initState();
    _future = InventoryApi.fetchMine(customerId: widget.customerId);
    _searchCtl.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _isDisposed = true;
    _debounce?.cancel();
    _searchCtl.removeListener(_onSearchChanged);
    _searchCtl.dispose();
    ScaffoldMessenger.maybeOf(context)?.clearSnackBars();
    super.dispose();
  }

  void _onSearchChanged() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () => setState(() => _rev++));
  }

  Future<void> _refresh() async {
    setState(() {
      _rev++; // force rebuild key
      _future = InventoryApi.fetchMine(customerId: widget.customerId);
    });
    try {
      await _future;
    } catch (_) {}
  }


  void _editRow(CustomerInventory row) async {
    final edited = await showDialog<CustomerInventory>(
      context: context,
      builder: (_) => _EditRowDialog(row: row),
    );
    if (!mounted || _isDisposed) return;
    if (edited != null) {
      await InventoryApi.updateRow(edited.id, edited.toUpdatePayload());
      if (!mounted || _isDisposed) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr("saved"))));
      await _refresh();
    }
  }

  // ---------- Filtering / sorting ----------
  List<CustomerInventory> _apply(List<CustomerInventory> rows) {
    final q = _searchCtl.text.trim().toLowerCase();

    bool matches(CustomerInventory r) {
      final inSearch = q.isEmpty ||
          r.productName.toLowerCase().contains(q) ||
          r.customerName.toLowerCase().contains(q) ||
          (r.branch ?? '').toLowerCase().contains(q);
      if (!inSearch) return false;

      if (_hideZero && (r.qty1 == 0 && r.qty2 == 0)) return false;

      switch (_filter) {
        case Filter.all:
          return true;
        case Filter.near:
          return _expiryState(r.exp1) == ExpiryState.near || _expiryState(r.exp2) == ExpiryState.near;
        case Filter.expired:
          return _expiryState(r.exp1) == ExpiryState.expired || _expiryState(r.exp2) == ExpiryState.expired;
      }
    }

    int cmpDate(String? a, String? b) {
      final da = _tryParseDate(a);
      final db = _tryParseDate(b);
      if (da == null && db == null) return 0;
      if (da == null) return 1;
      if (db == null) return -1;
      return da.compareTo(db);
    }

    final list = rows.where(matches).toList();

    list.sort((a, b) {
      switch (_sort) {
        case Sort.expirySoonest:
          final c1 = cmpDate(a.exp1, b.exp1);
          return c1 != 0 ? c1 : cmpDate(a.exp2, b.exp2);
        case Sort.expiryLatest:
          final c2 = cmpDate(b.exp1, a.exp1);
          return c2 != 0 ? c2 : cmpDate(b.exp2, a.exp2);
        case Sort.product:
          return a.productName.toLowerCase().compareTo(b.productName.toLowerCase());
        case Sort.qty1:
          return b.qty1.compareTo(a.qty1);
        case Sort.qty2:
          return b.qty2.compareTo(a.qty2);
      }
    });

    return list;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasCustomerFilter = widget.customerId != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(hasCustomerFilter
            ? '${tr("inventory")} • ${tr("customer")} #${widget.customerId}'
            : tr("customers_inventory")),
        centerTitle: true,
      ),
      body: FutureBuilder<List<CustomerInventory>>(
        key: ValueKey('fb_$_rev'),
        future: _future,
        builder: (c, s) {
          if (s.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (s.hasError) {
            return _ErrorState(onRetry: _refresh, message: '${s.error}');
          }
          final all = s.data ?? [];
          final rows = _apply(all);

          if (all.isEmpty) {
            return _EmptyState(onRetry: _refresh, hasFilter: hasCustomerFilter);
          }

          final controls = _ControlsBar(
            searchCtl: _searchCtl,
            filter: _filter,
            onFilter: (f) => setState(() => _filter = f),
            sort: _sort,
            onSort: (srt) => setState(() => _sort = srt),
            hideZero: _hideZero,
            onHideZero: (v) => setState(() => _hideZero = v),
            onRefresh: _refresh,
          );

          if (hasCustomerFilter) {
            return RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  controls,
                  const SizedBox(height: 8),
                  _SummaryBar(rows: rows),
                  const SizedBox(height: 8),
                  _TableCard(rows: rows, hideCustomer: true, onEdit: _editRow),
                  const SizedBox(height: 24),
                ],
              ),
            );
          }

          // Group by customer (when no customer filter)
          final Map<String, List<CustomerInventory>> byCustomer = {};
          for (final r in rows) {
            final key = r.customerName.isEmpty ? tr("no_customer") : r.customerName;
            (byCustomer[key] ??= []).add(r);
          }
          final entries = byCustomer.entries.toList()
            ..sort((a, b) => a.key.toLowerCase().compareTo(b.key.toLowerCase()));

          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: entries.length + 2,
              itemBuilder: (context, index) {
                if (index == 0) return controls;
                if (index == 1) return const SizedBox(height: 8);

                final i = index - 2;
                final custName = entries[i].key;
                final list = entries[i].value;

                return _ExpandableCard(
                  key: ValueKey('cust_${i}_$_rev'),
                  title: custName,
                  subtitle: '${tr("items")}: ${list.length} • '
                      '${tr("shelf")}: ${list.fold<double>(0, (p, e) => p + e.qty1).toStringAsFixed(1)} • '
                      '${tr("storage")}: ${list.fold<double>(0, (p, e) => p + e.qty2).toStringAsFixed(1)}',
                  initiallyExpanded: i == 0,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: _TableCard(
                      key: ValueKey('group_table_${i}_$_rev'),
                      rows: list,
                      hideCustomer: true,
                      onEdit: _editRow,
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
// FAB
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () { _refresh(); },
        icon: const Icon(Icons.refresh),
        label: Text(tr('refresh')),
      ),
    );
  }
}

/* -------------------------- Controls / Summary -------------------------- */

class _ControlsBar extends StatelessWidget {
  final TextEditingController searchCtl;
  final Filter filter;
  final ValueChanged<Filter> onFilter;
  final Sort sort;
  final ValueChanged<Sort> onSort;
  final bool hideZero;
  final ValueChanged<bool> onHideZero;
  final Future<void> Function() onRefresh;

  const _ControlsBar({
    required this.searchCtl,
    required this.filter,
    required this.onFilter,
    required this.sort,
    required this.onSort,
    required this.hideZero,
    required this.onHideZero,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      color: theme.colorScheme.surfaceContainerHighest,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: searchCtl,
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search),
                      hintText: tr('search'),
                      isDense: true,
                      filled: true,
                      // 👇 put actions inside the field
                      suffixIcon: SizedBox(
                        width: 96,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            IconButton(
                              tooltip: tr('clear'),
                              onPressed: () {
                                if (searchCtl.text.isNotEmpty) searchCtl.clear();
                              },
                              icon: const Icon(Icons.clear),
                              splashRadius: 18,
                            ),
                            IconButton(
                              tooltip: tr('refresh'),
                              onPressed: () { onRefresh(); },
                              icon: const Icon(Icons.refresh),
                              splashRadius: 18,
                            ),
                          ],
                        ),
                      ),
                      // allow two icons without overflow
                      suffixIconConstraints: const BoxConstraints(minWidth: 96, maxWidth: 128),
                    ),
                  ),
                ),
              ],
            )
,
            const SizedBox(height: 8),
            LayoutBuilder(
              builder: (context, constraints) {
                final narrow = constraints.maxWidth < 600;

                final chipBar = Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: Text(tr('all')),
                      selected: filter == Filter.all,
                      onSelected: (_) => onFilter(Filter.all),
                    ),
                    ChoiceChip(
                      label: Text(tr('near')),
                      selected: filter == Filter.near,
                      onSelected: (_) => onFilter(Filter.near),
                    ),
                    ChoiceChip(
                      label: Text(tr('expired')),
                      selected: filter == Filter.expired,
                      onSelected: (_) => onFilter(Filter.expired),
                    ),
                  ],
                );

                final sortWidget = ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 280),
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: tr('sort'),
                      isDense: true,
                      border: const OutlineInputBorder(),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<Sort>(
                        value: sort,
                        isExpanded: true, // ✅ prevents overflow
                        onChanged: (v) => v == null ? null : onSort(v),
                        items: [
                          DropdownMenuItem(value: Sort.expirySoonest, child: Text(tr('expiry_soonest'))),
                          DropdownMenuItem(value: Sort.expiryLatest, child: Text(tr('expiry_latest'))),
                          DropdownMenuItem(value: Sort.product,       child: Text(tr('product'))),
                          DropdownMenuItem(value: Sort.qty1,          child: Text('${tr("shelf")} ↓')),
                          DropdownMenuItem(value: Sort.qty2,          child: Text('${tr("storage")} ↓')),
                        ],
                      ),
                    ),
                  ),
                );

                final hideZeroToggle = Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Switch(value: hideZero, onChanged: onHideZero),
                    Flexible(child: Text(tr('hide_zero'), overflow: TextOverflow.ellipsis)),
                  ],
                );

                if (narrow) {
                  // Stack vertically on small widths
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      chipBar,
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(child: sortWidget),
                          const SizedBox(width: 8),
                          hideZeroToggle,
                        ],
                      ),
                    ],
                  );
                }

                // Wide: single row, no overflow
                return Row(
                  children: [
                    Expanded(child: chipBar),
                    const SizedBox(width: 12),
                    sortWidget,
                    const SizedBox(width: 12),
                    hideZeroToggle,
                  ],
                );
              },
            )

          ],
        ),
      ),
    );
  }
}

class _SummaryBar extends StatelessWidget {
  final List<CustomerInventory> rows;
  const _SummaryBar({required this.rows});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total1 = rows.fold<double>(0, (p, e) => p + e.qty1);
    final total2 = rows.fold<double>(0, (p, e) => p + e.qty2);
    final countNear = rows.where((r) =>
    _expiryState(r.exp1) == ExpiryState.near || _expiryState(r.exp2) == ExpiryState.near).length;
    final countExpired = rows.where((r) =>
    _expiryState(r.exp1) == ExpiryState.expired || _expiryState(r.exp2) == ExpiryState.expired).length;

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _pill(theme, '${tr("items")}: ${rows.length}'),
        _pill(theme, '${tr("shelf")}: ${total1.toStringAsFixed(1)}'),
        _pill(theme, '${tr("storage")}: ${total2.toStringAsFixed(1)}'),
        _pill(theme, '${tr("near")}: $countNear'),
        _pill(theme, '${tr("expired")}: $countExpired'),
      ],
    );
  }

  Widget _pill(ThemeData theme, String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: theme.colorScheme.primaryContainer,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(text, style: TextStyle(color: theme.colorScheme.onPrimaryContainer)),
  );
}

/* -------------------------- Expandable / Table -------------------------- */

class _ExpandableCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final bool initiallyExpanded;
  final Widget child;

  const _ExpandableCard({
    super.key,
    required this.title,
    this.subtitle,
    this.initiallyExpanded = false,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Theme(
        data: theme.copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: initiallyExpanded,
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          title: Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          subtitle: subtitle == null ? null : Text(subtitle!, style: theme.textTheme.bodySmall),
          trailing: const Icon(Icons.expand_more),
          children: [child],
        ),
      ),
    );
  }
}

class _TableCard extends StatelessWidget {
  final List<CustomerInventory> rows;
  final bool hideCustomer;
  final void Function(CustomerInventory) onEdit;

  const _TableCard({super.key, required this.rows, required this.hideCustomer, required this.onEdit});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final columns = <DataColumn>[
      if (!hideCustomer) DataColumn(label: Text(tr("customer"))),
      DataColumn(label: Text(tr("product"))),
      DataColumn(label: Text(tr("shelf"))),
      DataColumn(label: Text(tr("shelf_expiration"))),
      DataColumn(label: Text(tr("storage"))),
      DataColumn(label: Text(tr("storage_expiration"))),
      DataColumn(label: Text(tr("branch"))),
      DataColumn(label: Text(tr("notes1"))),
      DataColumn(label: Text(tr("notes2"))),
      DataColumn(label: Text(tr("edit")))
    ];

    Color? rowBg(CustomerInventory r, ThemeData theme) {
      final s1 = _expiryState(r.exp1);
      final s2 = _expiryState(r.exp2);
      final s = (s1.index > s2.index) ? s1 : s2; // worst
      switch (s) {
        case ExpiryState.expired:
          return theme.colorScheme.errorContainer.withOpacity(.5);
        case ExpiryState.near:
          return theme.colorScheme.tertiaryContainer.withOpacity(.35);
        default:
          return null;
      }
    }

    Widget productCell(String name) => SizedBox(
      width: 200,
      child: Text(name, softWrap: true, maxLines: 3),
    );

    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Theme(
          data: theme.copyWith(
            dataTableTheme: DataTableThemeData(
              headingRowColor: WidgetStatePropertyAll(theme.colorScheme.surfaceContainerHighest),
              headingTextStyle: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              dataRowMinHeight: 44,
              dataRowMaxHeight: 60,
              dividerThickness: .6,
            ),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columns: columns,
              rows: rows.map((r) {
                return DataRow(
                  color: WidgetStatePropertyAll(rowBg(r, theme)),
                  cells: [
                    if (!hideCustomer) DataCell(Text(r.customerName)),
                    DataCell(productCell(r.productName)),

                    // ✅ correct column order:
                    // shelf qty, shelf expiry, storage qty, storage expiry
                    DataCell(Text(r.qty1.toStringAsFixed(2))),
                    DataCell(expiryChip(context, r.exp1)),
                    DataCell(Text(r.qty2.toStringAsFixed(2))),
                    DataCell(expiryChip(context, r.exp2)),

                    DataCell(Text(r.branch ?? '')),
                    DataCell(_ellipsis(r.notes1)),
                    DataCell(_ellipsis(r.notes2)),
                    DataCell(
                      FilledButton.icon(
                        onPressed: () => onEdit(r),
                        icon: const Icon(Icons.edit),
                        label: Text(tr("edit")),
                      ),
                    ),
                  ],
                );
              }).toList(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _ellipsis(String? v) {
    if (v == null || v.isEmpty) return const Text('');
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 220),
      child: Text(v, overflow: TextOverflow.ellipsis, maxLines: 1),
    );
  }
}

/* ------------------------- Expiry helpers ------------------------- */

const int kNearExpiryDays = 30;

enum ExpiryState { expired, near, ok, none }

DateTime? _tryParseDate(String? s) {
  if (s == null || s.trim().isEmpty) return null;
  try { return DateTime.parse(s); } catch (_) { return null; }
}

int? _daysTo(String? iso) {
  final d = _tryParseDate(iso);
  if (d == null) return null;
  final now = DateTime.now();
  return d.difference(DateTime(now.year, now.month, now.day)).inDays;
}

ExpiryState _expiryState(String? iso, {int nearDays = kNearExpiryDays}) {
  final days = _daysTo(iso);
  if (days == null) return ExpiryState.none;
  if (days < 0) return ExpiryState.expired;
  if (days <= nearDays) return ExpiryState.near;
  return ExpiryState.ok;
}

Widget expiryChip(BuildContext context, String? iso) {
  final state = _expiryState(iso);
  final theme = Theme.of(context);
  switch (state) {
    case ExpiryState.none:
      return const Text('');
    case ExpiryState.expired:
      return Chip(
        label: Text(tr("expired_days", args: ['${_daysTo(iso)!.abs()}'])),
        avatar: const Icon(Icons.warning_amber_rounded, size: 18),
        backgroundColor: theme.colorScheme.errorContainer,
        labelStyle: TextStyle(color: theme.colorScheme.onErrorContainer),
      );
    case ExpiryState.near:
      return Chip(
        label: Text(tr("near_days", args: ['${_daysTo(iso)}'])),
        avatar: const Icon(Icons.schedule, size: 18),
        backgroundColor: theme.colorScheme.tertiaryContainer,
        labelStyle: TextStyle(color: theme.colorScheme.onTertiaryContainer),
      );
    case ExpiryState.ok:
      return Chip(
        label: Text(iso ?? ''),
        backgroundColor: theme.colorScheme.primaryContainer.withOpacity(.25),
        labelStyle: TextStyle(color: theme.colorScheme.onPrimaryContainer),
      );
  }
}

/* ---------------------------- Edit dialog ---------------------------- */

class _EditRowDialog extends StatefulWidget {
  final CustomerInventory row;
  const _EditRowDialog({required this.row});

  @override
  State<_EditRowDialog> createState() => _EditRowDialogState();
}

class _EditRowDialogState extends State<_EditRowDialog> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController qty1, qty2, exp1, exp2, branch, notes1, notes2;

  @override
  void initState() {
    super.initState();
    qty1 = TextEditingController(text: widget.row.qty1.toString());
    qty2 = TextEditingController(text: widget.row.qty2.toString());
    exp1 = TextEditingController(text: widget.row.exp1 ?? '');
    exp2 = TextEditingController(text: widget.row.exp2 ?? '');
    branch = TextEditingController(text: widget.row.branch ?? '');
    notes1 = TextEditingController(text: widget.row.notes1 ?? '');
    notes2 = TextEditingController(text: widget.row.notes2 ?? '');
  }

  @override
  void dispose() {
    qty1.dispose(); qty2.dispose(); exp1.dispose(); exp2.dispose();
    branch.dispose(); notes1.dispose(); notes2.dispose();
    super.dispose();
  }

  Future<void> _pickDate(TextEditingController controller) async {
    final now = DateTime.now();
    final initial = _tryParseDate(controller.text) ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 10),
    );
    if (picked != null) {
      controller.text = '${picked.year.toString().padLeft(4, '0')}-'
          '${picked.month.toString().padLeft(2, '0')}-'
          '${picked.day.toString().padLeft(2, '0')}';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Row(
        children: [
          const Icon(Icons.edit),
          const SizedBox(width: 8),
          Text('${tr("edit")} #${widget.row.id}'),
        ],
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 360,
                child: TextFormField(
                  initialValue: widget.row.productName,
                  enabled: false,
                  decoration: InputDecoration(
                    labelText: tr("product"),
                    border: const OutlineInputBorder(),
                    filled: true,
                  ),
                ),
              ),
              const SizedBox(height: 16),

              Row(
                children: [
                  SizedBox(width: 140, child: _numField(qty1, tr("shelf"))),
                  const SizedBox(width: 16),
                  SizedBox(width: 200, child: _dateField(exp1, tr("shelf_expiration"))),
                  const SizedBox(width: 16),
                  Expanded(child: _textField(notes1, tr("notes1"), maxLines: 2)),
                ],
              ),
              const SizedBox(height: 12),

              Row(
                children: [
                  SizedBox(width: 140, child: _numField(qty2, tr("storage"))),
                  const SizedBox(width: 16),
                  SizedBox(width: 200, child: _dateField(exp2, tr("storage_expiration"))),
                  const SizedBox(width: 16),
                  Expanded(child: _textField(notes2, tr("notes2"), maxLines: 2)),
                ],
              ),
              const SizedBox(height: 16),

              _textField(branch, tr("branch")),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(tr("cancel"))),
        FilledButton.icon(
          icon: const Icon(Icons.save),
          label: Text(tr("save")),
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            final r = widget.row;
            r.qty1 = double.tryParse(qty1.text) ?? 0;
            r.qty2 = double.tryParse(qty2.text) ?? 0;
            r.exp1 = exp1.text.trim().isEmpty ? null : exp1.text.trim();
            r.exp2 = exp2.text.trim().isEmpty ? null : exp2.text.trim();
            r.branch = branch.text.trim().isEmpty ? null : branch.text.trim();
            r.notes1 = notes1.text.trim().isEmpty ? null : notes1.text.trim();
            r.notes2 = notes2.text.trim().isEmpty ? null : notes2.text.trim();
            Navigator.pop(context, r);
          },
        ),
      ],
    );
  }

  Widget _textField(TextEditingController c, String label, {int maxLines = 1, double width = 220}) {
    return SizedBox(
      width: width,
      child: TextFormField(
        controller: c,
        maxLines: maxLines,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          filled: true,
        ),
      ),
    );
  }

  Widget _numField(TextEditingController c, String label) {
    return SizedBox(
      width: 160,
      child: TextFormField(
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          filled: true,
        ),
        validator: (v) {
          if (v == null || v.trim().isEmpty) return null;
          return double.tryParse(v) == null ? tr("invalid_number") : null;
        },
      ),
    );
  }

  Widget _dateField(TextEditingController c, String label) {
    return SizedBox(
      width: 200,
      child: TextFormField(
        controller: c,
        readOnly: true,
        decoration: InputDecoration(
          labelText: '$label (YYYY-MM-DD)',
          border: const OutlineInputBorder(),
          filled: true,
          suffixIcon: IconButton(
            icon: const Icon(Icons.calendar_today),
            onPressed: () => _pickDate(c),
          ),
        ),
        validator: (v) {
          if (v == null || v.trim().isEmpty) return null;
          return _tryParseDate(v) == null ? tr("invalid_date") : null;
        },
      ),
    );
  }
}

/* -------------------------- Simple states -------------------------- */

class _EmptyState extends StatelessWidget {
  final VoidCallback onRetry;
  final bool hasFilter;
  const _EmptyState({required this.onRetry, required this.hasFilter});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.inbox_outlined, size: 48, color: theme.colorScheme.outline),
            const SizedBox(height: 12),
            Text(hasFilter ? tr("no_records_for_customer") : tr("no_records_found")),
            const SizedBox(height: 8),
            OutlinedButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: Text(tr("retry"))),
          ],
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  final VoidCallback onRetry;
  final String message;
  const _ErrorState({required this.onRetry, required this.message});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 48, color: theme.colorScheme.error),
            const SizedBox(height: 12),
            Text(tr("something_went_wrong")),
            const SizedBox(height: 6),
            Text(message, textAlign: TextAlign.center, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline)),
            const SizedBox(height: 12),
            FilledButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: Text(tr("try_again"))),
          ],
        ),
      ),
    );
  }
}
