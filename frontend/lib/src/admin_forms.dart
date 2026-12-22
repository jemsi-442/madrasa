import 'date_selection.dart';
import 'dart:math';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'api_client.dart';
import 'dashboard_components.dart';
import 'foundation_ui.dart';
import 'workspace_form_dialog.dart';
import 'madrasa_location_fields.dart';

typedef PageSubmitter =
    Future<dynamic> Function(String path, Map<String, dynamic> body);

String submissionId() {
  final random = Random.secure();
  final bytes = List.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 15) | 64;
  bytes[8] = (bytes[8] & 63) | 128;
  final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

class AdminField {
  const AdminField(
    this.name,
    this.label, {
    this.required = true,
    this.kind = 'text',
    this.options,
    this.optionsSearchLabel,
    this.lookupPath,
    this.lookupLabel = 'fullName',
    this.lookupSubtitle,
    this.initial,
    this.initialLocation,
    this.minLength,
    this.maxLength,
  });
  final String name, label, kind, lookupLabel;
  final bool required;
  final Map<String, String>? options;
  final String? optionsSearchLabel;
  final String? lookupPath, lookupSubtitle, initial;
  final Map<String, String>? initialLocation;
  final int? minLength, maxLength;
}

Future<bool> showAdminForm(
  BuildContext context, {
  required String title,
  required List<AdminField> fields,
  required Future<void> Function(Map<String, dynamic>) onSave,
  PageLoader? load,
  String saveLabel = 'Save',
  String? note,
  String? conflictMessage,
  String? Function(Object)? errorMessage,
}) async =>
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _AdminForm(
        title: title,
        fields: fields,
        onSave: onSave,
        load: load,
        saveLabel: saveLabel,
        note: note,
        conflictMessage: conflictMessage,
        errorMessage: errorMessage,
      ),
    ) ??
    false;

class _AdminForm extends StatefulWidget {
  const _AdminForm({
    required this.title,
    required this.fields,
    required this.onSave,
    required this.load,
    required this.saveLabel,
    this.note,
    this.conflictMessage,
    this.errorMessage,
  });
  final String title, saveLabel;
  final String? note, conflictMessage;
  final String? Function(Object)? errorMessage;
  final List<AdminField> fields;
  final Future<void> Function(Map<String, dynamic>) onSave;
  final PageLoader? load;
  @override
  State<_AdminForm> createState() => _AdminFormState();
}

class _AdminFormState extends State<_AdminForm> {
  final formKey = GlobalKey<FormState>();
  late final controllers = {
    for (final f in widget.fields)
      f.name: TextEditingController(text: f.initial),
  };
  final values = <String, String>{};
  late final locations = <String, Map<String, String>>{
    for (final f in widget.fields)
      if (f.kind == 'location')
        f.name: Map<String, String>.from(f.initialLocation ?? {}),
  };
  bool busy = false;
  String? error;
  @override
  void dispose() {
    for (final c in controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> save() async {
    if (!formKey.currentState!.validate() || busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.onSave({
        for (final f in widget.fields)
          if (f.kind == 'location' &&
              (locations[f.name]?.values.any((v) => v.isNotEmpty) ?? false))
            f.name: {
              for (final entry in locations[f.name]!.entries)
                if (entry.value.isNotEmpty) entry.key: entry.value,
            }
          else if (f.kind != 'location' &&
              (values[f.name] ?? controllers[f.name]!.text).trim().isNotEmpty)
            f.name: f.kind == 'password'
                ? controllers[f.name]!.text
                : (values[f.name] ?? controllers[f.name]!.text).trim(),
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          error =
              widget.errorMessage?.call(e) ??
              switch (e) {
                ApiException(statusCode: 409) =>
                  widget.conflictMessage ??
                      'This entry conflicts with an existing record. Check your details before trying again.',
                ApiException(statusCode: 422) =>
                  'Please check the details and dates, then try again.',
                ApiException(statusCode: 404) =>
                  'A selected record is no longer available. Please select it again.',
                _ =>
                  'We could not confirm the save. Please try again with the same details.',
              };
        });
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> pick(AdminField f) async {
    if (f.lookupPath != null) {
      final picked = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (_) => _RecordPicker(load: widget.load!, field: f),
      );
      if (picked != null && mounted) {
        setState(() {
          values[f.name] = picked['id'].toString();
          controllers[f.name]!.text = recordText(picked[f.lookupLabel]);
        });
      }
      return;
    }
    final existing = DateTime.tryParse(
      values[f.name] ?? controllers[f.name]!.text,
    );
    final initial = f.kind == 'datetime' ? existing?.toLocal() : existing;
    final day = await showAfaqDatePicker(
      context: context,
      initialDate: initial ?? DateTime.now(),
      firstDate: DateTime(f.name == 'dob' ? 1900 : 2000),
      lastDate: f.name == 'dob' ? DateTime.now() : DateTime(2100, 12, 31),
      helpText: f.label,
    );
    if (day == null || !mounted) return;
    DateTime selected = day;
    if (f.kind == 'datetime') {
      final time = await showTimePicker(
        context: context,
        initialTime: initial == null
            ? TimeOfDay.now()
            : TimeOfDay.fromDateTime(initial),
      );
      if (time == null || !mounted) return;
      selected = DateTime(day.year, day.month, day.day, time.hour, time.minute);
    }
    setState(() {
      values[f.name] = f.kind == 'datetime'
          ? selected.toUtc().toIso8601String()
          : selected.toIso8601String().substring(0, 10);
      controllers[f.name]!.text =
          '${MaterialLocalizations.of(context).formatMediumDate(selected)}${f.kind == 'datetime' ? ' ${TimeOfDay.fromDateTime(selected).format(context)}' : ''}';
    });
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: WorkspaceFormDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          primary: true,
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.note != null)
                  WorkspaceFormNotice(message: widget.note!),
                for (final f in widget.fields)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 18),
                    child: f.kind == 'location'
                        ? IgnorePointer(
                            ignoring: busy,
                            child: ExpansionTile(
                              initiallyExpanded:
                                  f.required ||
                                  (f.initialLocation?.isNotEmpty ?? false),
                              maintainState: true,
                              title: Text(
                                '${f.label}${f.required ? '' : ' (optional)'}',
                              ),
                              children: [
                                LocationFields(
                                  title: f.label,
                                  requiredFields: f.required
                                      ? const {
                                          'country',
                                          'region',
                                          'district',
                                          'ward',
                                        }
                                      : const {},
                                  values: locations.putIfAbsent(
                                    f.name,
                                    () => {},
                                  ),
                                  loadSuggestions: widget.load == null
                                      ? null
                                      : (path) => widget.load!(
                                          '/api/organizations$path',
                                        ),
                                ),
                              ],
                            ),
                          )
                        : f.options != null && f.optionsSearchLabel != null
                        ? _SearchableOptions(
                            field: f,
                            enabled: !busy,
                            onChanged: (id) => values[f.name] = id ?? '',
                          )
                        : f.options != null
                        ? DropdownButtonFormField<String>(
                            initialValue: f.initial,
                            isExpanded: true,
                            decoration: InputDecoration(labelText: f.label),
                            items: [
                              for (final option in f.options!.entries)
                                DropdownMenuItem(
                                  value: option.key,
                                  child: Text(option.value),
                                ),
                            ],
                            onChanged: busy
                                ? null
                                : (v) {
                                    if (v != null) {
                                      values[f.name] = v;
                                      controllers[f.name]!.text = v;
                                    }
                                  },
                            validator: (v) => f.required && v == null
                                ? 'Choose ${f.label.toLowerCase()}'
                                : null,
                          )
                        : TextFormField(
                            controller: controllers[f.name],
                            enabled: !busy,
                            obscureText: f.kind == 'password',
                            readOnly:
                                f.lookupPath != null ||
                                f.kind == 'date' ||
                                f.kind == 'datetime',
                            onTap:
                                f.lookupPath != null ||
                                    f.kind == 'date' ||
                                    f.kind == 'datetime'
                                ? () => pick(f)
                                : null,
                            keyboardType: f.kind == 'money'
                                ? const TextInputType.numberWithOptions(
                                    decimal: true,
                                  )
                                : f.kind == 'email'
                                ? TextInputType.emailAddress
                                : TextInputType.text,
                            maxLines: f.kind == 'notes' ? 3 : 1,
                            maxLength: f.maxLength,
                            decoration: InputDecoration(
                              labelText:
                                  '${f.label}${f.required ? '' : ' (optional)'}',
                              suffixIcon: f.lookupPath != null
                                  ? const Icon(Icons.expand_more)
                                  : f.kind.startsWith('date')
                                  ? Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (!f.required &&
                                            controllers[f.name]!
                                                .text
                                                .isNotEmpty)
                                          IconButton(
                                            tooltip:
                                                'Clear ${f.label.toLowerCase()}',
                                            icon: const Icon(
                                              Icons.close,
                                              size: 18,
                                            ),
                                            onPressed: busy
                                                ? null
                                                : () => setState(() {
                                                    values[f.name] = '';
                                                    controllers[f.name]!
                                                        .clear();
                                                  }),
                                          ),
                                        IconButton(
                                          tooltip:
                                              'Choose ${f.label.toLowerCase()}',
                                          icon: const Icon(
                                            Icons.calendar_today_outlined,
                                          ),
                                          onPressed: busy
                                              ? null
                                              : () => pick(f),
                                        ),
                                      ],
                                    )
                                  : null,
                            ),
                            validator: (raw) {
                              final v = (raw ?? '').trim();
                              if (f.required && v.isEmpty) {
                                return 'Enter ${f.label.toLowerCase()}';
                              }
                              if (v.isEmpty) return null;
                              if (f.minLength != null &&
                                  v.length < f.minLength!) {
                                return 'Enter at least ${f.minLength} characters';
                              }
                              if (f.kind == 'integer' &&
                                  (!RegExp(r'^[1-9]\d*$').hasMatch(v) ||
                                      int.tryParse(v) == null)) {
                                return 'Enter a whole number greater than zero';
                              }
                              if (f.kind == 'email' &&
                                  !RegExp(
                                    r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                                  ).hasMatch(v)) {
                                return 'Enter a valid email address';
                              }
                              if (f.kind == 'password' &&
                                  (raw ?? '').length < 8) {
                                return 'Use at least 8 characters';
                              }
                              if (f.kind == 'password' &&
                                  utf8.encode(raw ?? '').length > 72) {
                                return 'Password is too long (maximum 72 UTF-8 bytes).';
                              }
                              if (f.kind == 'money' &&
                                  (!RegExp(
                                        r'^\d{1,10}(\.\d{1,2})?$',
                                      ).hasMatch(v) ||
                                      (num.tryParse(v) ?? 0) <= 0)) {
                                return 'Enter an amount greater than zero';
                              }
                              return null;
                            },
                          ),
                  ),
                if (error != null)
                  WorkspaceFormNotice(message: error!, isError: true),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: busy ? null : save,
          child: busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(widget.saveLabel),
        ),
      ],
    ),
  );
}

class _SearchableOptions extends StatefulWidget {
  const _SearchableOptions({
    required this.field,
    required this.enabled,
    required this.onChanged,
  });
  final AdminField field;
  final bool enabled;
  final ValueChanged<String?> onChanged;

  @override
  State<_SearchableOptions> createState() => _SearchableOptionsState();
}

class _SearchableOptionsState extends State<_SearchableOptions> {
  String query = '';

  @override
  Widget build(BuildContext context) => FormField<String>(
    initialValue: widget.field.initial,
    validator: (id) => widget.field.required && id == null
        ? 'Choose ${widget.field.label.toLowerCase()}'
        : null,
    autovalidateMode: AutovalidateMode.onUserInteraction,
    builder: (field) {
      final options = widget.field.options!;
      void select(String? id) {
        FocusScope.of(context).unfocus();
        field.didChange(id);
        widget.onChanged(id);
        query = '';
      }

      if (field.value != null) {
        return ListTile(
          leading: const Icon(Icons.check_circle_outline, color: forest),
          title: Text(options[field.value] ?? ''),
          subtitle: Text('Selected ${widget.field.label.toLowerCase()}'),
          trailing: TextButton(
            onPressed: widget.enabled ? () => select(null) : null,
            child: const Text('Change'),
          ),
        );
      }
      final matches = options.entries
          .where((entry) => entry.value.toLowerCase().contains(query))
          .toList();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            enabled: widget.enabled,
            decoration: InputDecoration(
              labelText: widget.field.optionsSearchLabel,
              prefixIcon: const Icon(Icons.search),
              errorText: field.errorText,
            ),
            onChanged: (text) =>
                setState(() => query = text.trim().toLowerCase()),
          ),
          if (matches.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text('No matches. Try another name or number.'),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 220),
              child: ListView.builder(
                primary: false,
                shrinkWrap: true,
                itemCount: matches.length,
                itemBuilder: (_, i) => ListTile(
                  title: Text(matches[i].value),
                  onTap: widget.enabled ? () => select(matches[i].key) : null,
                ),
              ),
            ),
        ],
      );
    },
  );
}

class _RecordPicker extends StatefulWidget {
  const _RecordPicker({required this.load, required this.field});
  final PageLoader load;
  final AdminField field;
  @override
  State<_RecordPicker> createState() => _RecordPickerState();
}

class _RecordPickerState extends State<_RecordPicker> {
  final searchController = TextEditingController();
  String search = '';
  int page = 1;
  late Future<dynamic> future = fetch();
  Future<dynamic> fetch() => widget.load(
    '${widget.field.lookupPath}?${Uri(queryParameters: {'page': '$page', 'pageSize': '10', 'search': search}).query}',
  );
  void reload() {
    setState(() {
      future = fetch();
    });
  }

  void applySearch() {
    search = searchController.text.trim();
    page = 1;
    reload();
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Choose ${widget.field.label.toLowerCase()}'),
    content: SizedBox(
      width: 450,
      height: 430,
      child: Column(
        children: [
          TextField(
            controller: searchController,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              labelText: 'Search',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: IconButton(
                tooltip: 'Clear search',
                onPressed: () {
                  searchController.clear();
                  applySearch();
                },
                icon: const Icon(Icons.clear),
              ),
            ),
            onSubmitted: (_) => applySearch(),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: applySearch,
              icon: const Icon(Icons.search),
              label: const Text('Search records'),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: SingleChildScrollView(
              primary: true,
              child: PageResult(
                future: future,
                onRetry: reload,
                builder: (data) {
                  final map = recordMap(data), items = recordList(map['items']);
                  return Column(
                    children: [
                      if (items.isEmpty)
                        const EmptyRecords('No matching records.'),
                      for (final row in items)
                        ListTile(
                          title: Text(
                            recordText(row[widget.field.lookupLabel]),
                          ),
                          subtitle: widget.field.lookupSubtitle == null
                              ? null
                              : Text(
                                  recordText(row[widget.field.lookupSubtitle]),
                                ),
                          onTap: () => Navigator.pop(context, row),
                        ),
                      DirectoryPager(
                        meta: recordMap(map['meta']),
                        onPage: (p) {
                          page = p;
                          reload();
                        },
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
    ],
  );
}

class DirectoryPager extends StatelessWidget {
  const DirectoryPager({super.key, required this.meta, required this.onPage});
  final Map<String, dynamic> meta;
  final ValueChanged<int> onPage;
  @override
  Widget build(BuildContext context) {
    final page = recordNumber(meta['page']).toInt(),
        pages = recordNumber(meta['totalPages']).toInt();
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '${recordText(meta['totalItems'], '0')} records',
              style: const TextStyle(color: muted, fontSize: 12),
            ),
          ),
          IconButton(
            tooltip: 'Previous page',
            onPressed: page > 1 ? () => onPage(page - 1) : null,
            icon: const Icon(Icons.chevron_left),
          ),
          Text(
            '${pages == 0 ? 0 : page} / $pages',
            style: const TextStyle(fontSize: 12),
          ),
          IconButton(
            tooltip: 'Next page',
            onPressed: page < pages ? () => onPage(page + 1) : null,
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
    );
  }
}

String moneyText(dynamic value) {
  final fixed = recordNumber(value).toStringAsFixed(2).split('.');
  final whole = fixed.first.replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+$)'),
    (m) => '${m[1]},',
  );
  return fixed.last == '00' ? whole : '$whole.${fixed.last}';
}

String shortDate(dynamic value) {
  final date = DateTime.tryParse('$value')?.toLocal();
  if (date == null) return '-';
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${date.day} ${months[date.month - 1]} ${date.year}';
}
