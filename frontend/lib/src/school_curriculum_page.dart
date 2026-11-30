import 'package:flutter/material.dart';
import 'live_data.dart';
import 'admin_forms.dart';
import 'api_client.dart';
import 'dashboard_components.dart';
import 'design_tokens.dart';
import 'workspace_form_dialog.dart';
import 'curriculum_delivery_history_dialog.dart';
import 'teacher_curriculum_library.dart';
import 'curriculum_detail_components.dart';

class SchoolCurriculumPage extends StatefulWidget {
  const SchoolCurriculumPage({
    super.key,
    required this.load,
    required this.submit,
    required this.isAdmin,
    this.refreshToken = 0,
    this.embedded = false,
    this.initialClassId,
    this.onOpenAssessments,
    this.onClassChanged,
  });
  final PageLoader load;
  final PageSubmitter submit;
  final bool isAdmin;
  final int refreshToken;
  final bool embedded;
  final String? initialClassId;
  final ValueChanged<String>? onOpenAssessments;
  final ValueChanged<String>? onClassChanged;
  @override
  State<SchoolCurriculumPage> createState() => _SchoolCurriculumPageState();
}

class _SchoolCurriculumPageState extends State<SchoolCurriculumPage> {
  late Future<dynamic> future = widget.load('/api/school-curriculum');
  bool saving = false;
  final deliveryEvents = <String, String>{};
  final recordedDeliveries = <String>{};
  String? selectedAssignment;
  bool openLessons = false;
  late String? classId = widget.initialClassId;
  final pageScroll = ScrollController();

  @override
  void dispose() {
    pageScroll.dispose();
    super.dispose();
  }

  void openAssignment(Map item, bool lessons) {
    setState(() {
      selectedAssignment = '${item['id']}';
      openLessons = lessons;
    });
    scrollToTop();
  }

  void scrollToTop() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final position = widget.embedded
          ? Scrollable.maybeOf(context)?.position
          : pageScroll.hasClients
          ? pageScroll.position
          : null;
      position?.animateTo(
        0,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> recordTeaching(Map assignment, Map lesson) async {
    if (widget.isAdmin) return;
    var confirmed = false;
    final adoptions = (assignment['adoptions'] as List).cast<Map>();
    String? selected = adoptions.length == 1
        ? '${adoptions.single['id']}'
        : null;
    var sending = false;
    String? failure;
    Map? historyAdoption;
    final assessmentClassId = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, update) {
          final key = '${assignment['id']}/$selected/${lesson['id']}';
          final recorded = recordedDeliveries.contains(key);
          return PopScope(
            canPop: !sending,
            child: WorkspaceFormDialog(
              title: const Text('Record lesson taught'),
              content: SizedBox(
                width: 480,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      CurriculumDetailPanel(
                        title: '${lesson['title']}',
                        accent: AfaqDesign.actionGold,
                        child: CurriculumDetailField(
                          label: 'Curriculum',
                          value:
                              '${assignment['version']['subject']} / Version ${assignment['version']['version']}',
                        ),
                      ),
                      const SizedBox(height: 24),
                      DropdownButtonFormField<String>(
                        initialValue: selected,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Class taught',
                        ),
                        items: [
                          for (final adoption in adoptions)
                            DropdownMenuItem(
                              value: '${adoption['id']}',
                              child: Text(
                                '${adoption['class']['name']} (${adoption['class']['academicYear']})',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: sending
                            ? null
                            : (value) => update(() {
                                selected = value;
                                failure = null;
                              }),
                      ),
                      const SizedBox(height: 16),
                      const WorkspaceFormNotice(
                        message:
                            'Confirm only after teaching this lesson. This records teaching now, not student attendance, assessment or achievement. An internet connection is required.',
                      ),
                      if (recorded)
                        WorkspaceFormNotice(
                          message:
                              'Teaching recorded successfully for ${adoptions.firstWhere((item) => '${item['id']}' == selected)['class']['name']}: ${lesson['title']}.',
                        ),
                      if (failure != null)
                        WorkspaceFormNotice(message: failure!, isError: true),
                    ],
                  ),
                ),
              ),
              actions: [
                if (recorded)
                  OutlinedButton.icon(
                    onPressed: sending
                        ? null
                        : () {
                            historyAdoption = adoptions.firstWhere(
                              (item) => '${item['id']}' == selected,
                            );
                            Navigator.pop(dialogContext);
                          },
                    icon: const Icon(Icons.history),
                    label: const Text('View teaching history'),
                  ),
                if (recorded && widget.onOpenAssessments != null)
                  OutlinedButton.icon(
                    onPressed: sending
                        ? null
                        : () {
                            final adoption = adoptions.firstWhere(
                              (item) => '${item['id']}' == selected,
                            );
                            Navigator.pop(
                              dialogContext,
                              '${adoption['class']['id']}',
                            );
                          },
                    icon: const Icon(Icons.fact_check_outlined),
                    label: const Text('Open class assessments'),
                  ),
                TextButton(
                  onPressed: sending
                      ? null
                      : () => Navigator.pop(dialogContext),
                  child: const Text('Close'),
                ),
                FilledButton(
                  onPressed: sending || selected == null || recorded
                      ? null
                      : () async {
                          final eventId = deliveryEvents.putIfAbsent(
                            key,
                            submissionId,
                          );
                          update(() {
                            sending = true;
                            failure = null;
                          });
                          try {
                            await widget
                                .submit('/api/school-curriculum/deliveries', {
                                  'classCurriculumId': selected,
                                  'assignmentId': assignment['id'],
                                  'lessonId': lesson['id'],
                                  'clientEventId': eventId,
                                });
                            if (!mounted || !context.mounted) return;
                            recordedDeliveries.add(key);
                            confirmed = true;
                            update(() => sending = false);
                          } catch (error) {
                            if (!mounted || !context.mounted) return;
                            update(() {
                              sending = false;
                              failure =
                                  error is ApiException &&
                                      error.statusCode == 401
                                  ? 'Your session has expired. Sign in again before recording teaching. This attempt has not been confirmed.'
                                  : error is ApiException &&
                                        [
                                          403,
                                          404,
                                          422,
                                        ].contains(error.statusCode)
                                  ? 'Could not record teaching. Check your class access and the adopted lesson before trying again.'
                                  : error is ApiException &&
                                        error.statusCode == 409
                                  ? 'The curriculum changed or another update is in progress. Retry here; if it persists, close and refresh the curriculum.'
                                  : 'Confirmation was not received. Retry here with the same event; do not refresh or leave this page until confirmed.';
                            });
                          }
                        },
                  child: Text(
                    sending
                        ? 'Recording...'
                        : recorded
                        ? 'Recorded'
                        : 'Confirm taught',
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
    if (!mounted) return;
    if (confirmed) reload();
    if (historyAdoption != null) {
      final adoption = historyAdoption!;
      await showDialog<void>(
        context: context,
        builder: (_) => CurriculumDeliveryHistoryDialog(
          load: widget.load,
          adoptionId: '${adoption['id']}',
          className: '${adoption['class']['name']}',
        ),
      );
      return;
    }
    if (assessmentClassId != null) {
      widget.onOpenAssessments?.call(assessmentClassId);
    }
  }

  String historyDate(dynamic value) {
    final date = DateTime.tryParse('$value')?.toLocal();
    if (date == null) return '';
    return '${date.day}/${date.month}/${date.year}';
  }

  String historySummary(Map<String, dynamic> history) {
    final previous =
        (history['previousAssignment'] as Map?)?['version'] as Map? ?? {};
    final framework = [
      previous['subject'],
      previous['level'],
      previous['version'] == null ? null : 'v${previous['version']}',
    ].where((value) => value != null && '$value'.trim().isNotEmpty).join(' / ');
    final adoptedAt = historyDate(history['previousAdoptedAt']);
    final replacedAt = historyDate(history['replacedAt']);
    var period = '';
    if (adoptedAt.isEmpty) {
      if (replacedAt.isNotEmpty) period = ' · replaced $replacedAt';
    } else {
      period = ' · in use from $adoptedAt';
      if (replacedAt.isNotEmpty) period += ' to $replacedAt';
    }
    final label = framework.isEmpty ? 'curriculum version' : framework;
    return 'Previous: $label$period';
  }

  bool canAdopt(Map<String, dynamic> item, Map<String, dynamic> data) {
    if ((data['classes'] as List).isEmpty) return false;
    final mappedSubjectId = item['subjectId']?.toString();
    return (data['subjects'] as List).any(
      (subject) =>
          subject['isActive'] == true &&
          (mappedSubjectId == null || '${subject['id']}' == mappedSubjectId),
    );
  }

  String adoptionUnavailableMessage(
    Map<String, dynamic> item,
    Map<String, dynamic> data,
  ) {
    if ((data['classes'] as List).isEmpty) {
      return 'Create a class before adopting curriculum.';
    }
    final mappedSubjectId = item['subjectId']?.toString();
    if (mappedSubjectId != null) {
      return 'The school subject linked to this curriculum is inactive. Reactivate it before adopting this version in another class.';
    }
    return 'Create an active school subject before adopting curriculum.';
  }

  void reload() {
    final next = widget.load('/api/school-curriculum');
    setState(() {
      future = next;
    });
  }

  @override
  void didUpdateWidget(covariant SchoolCurriculumPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialClassId != widget.initialClassId &&
        classId != widget.initialClassId) {
      classId = widget.initialClassId;
      selectedAssignment = null;
      openLessons = false;
    }
    if (oldWidget.refreshToken != widget.refreshToken) reload();
  }

  Future<void> adopt(
    Map<String, dynamic> assignment,
    Map<String, dynamic> data,
  ) async {
    String? classId, subjectId = assignment['subjectId']?.toString();
    final form = GlobalKey<FormState>();
    final choice = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => WorkspaceFormDialog(
        title: const Text('Adopt curriculum in a class'),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Form(
              key: form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CurriculumDetailPanel(
                    title: '${assignment['version']['subject']}',
                    accent: AfaqDesign.green,
                    icon: Icons.school_outlined,
                    child: CurriculumDetailField(
                      label: 'Published curriculum',
                      value:
                          '${assignment['version']['level']} / Version ${assignment['version']['version']}',
                    ),
                  ),
                  const SizedBox(height: 20),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Class'),
                    items: [
                      for (final row in data['classes'])
                        DropdownMenuItem(
                          value: '${row['id']}',
                          child: Text(
                            '${row['name']} (${row['level']}, ${row['academicYear']})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (v) => classId = v,
                    validator: (v) => v == null ? 'Choose a class' : null,
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: subjectId,
                    decoration: const InputDecoration(
                      labelText: 'Existing school subject',
                    ),
                    items: [
                      for (final row in data['subjects'])
                        DropdownMenuItem(
                          value: '${row['id']}',
                          enabled: row['isActive'] == true,
                          child: Text(
                            '${row['name']}${row['isActive'] == true ? '' : ' (inactive)'}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: assignment['subjectId'] == null
                        ? (v) => subjectId = v
                        : null,
                    validator: (v) =>
                        v == null ||
                            !(data['subjects'] as List).any(
                              (row) =>
                                  '${row['id']}' == v &&
                                  row['isActive'] == true,
                            )
                        ? 'Choose an active school subject'
                        : null,
                  ),
                  const SizedBox(height: 20),
                  const WorkspaceFormNotice(
                    message:
                        'Choose the school subject for this assignment the first time. Later classes must use the same subject. Replacing an active class version preserves its history and does not change learner records.',
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) {
                Navigator.pop(context, {
                  'assignmentId': assignment['id'],
                  'classId': classId,
                  'subjectId': subjectId,
                });
              }
            },
            child: const Text('Confirm adoption'),
          ),
        ],
      ),
    );
    if (choice == null || !mounted) return;
    setState(() => saving = true);
    try {
      await widget.submit('/api/school-curriculum/adoptions', choice);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Class curriculum updated. Previous adoption history is preserved.',
          ),
        ),
      );
      reload();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e is ApiException && e.statusCode == 409
                ? 'The class curriculum changed. Refresh and try again.'
                : e is ApiException && e.statusCode == 422
                ? 'This curriculum is linked to another school subject. Refresh and check the selected subject.'
                : 'Could not adopt curriculum. Check your access and try again.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => LiveDataBuilder(
    future: future,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) {
        final error = snapshot.error;
        final accessFailure =
            error is ApiException && [401, 403].contains(error.statusCode);
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  accessFailure
                      ? error.statusCode == 401
                            ? 'Your session has expired. Sign in again to view curriculum.'
                            : 'Curriculum is not available for this account. Contact your madrasa administrator.'
                      : 'Could not load curriculum.',
                ),
                if (!accessFailure)
                  TextButton(onPressed: reload, child: const Text('Try again')),
              ],
            ),
          ),
        );
      }
      final data = Map<String, dynamic>.from(snapshot.data as Map);
      final assignments = (data['assignments'] as List)
          .map((raw) {
            final item = Map<String, dynamic>.from(raw as Map);
            if (!widget.isAdmin && classId != null) {
              item['adoptions'] = (item['adoptions'] as List)
                  .where((adoption) => '${adoption['class']['id']}' == classId)
                  .toList();
            }
            return item;
          })
          .where(
            (item) =>
                widget.isAdmin ||
                classId == null ||
                (item['adoptions'] as List).isNotEmpty,
          )
          .toList();
      final showDetails =
          !widget.isAdmin &&
          assignments.any((item) => '${item['id']}' == selectedAssignment);
      return ListView(
        // The workspace owns scrolling; a standalone page owns its viewport.
        shrinkWrap: widget.embedded,
        // Embedded content is already fully laid out by the workspace. Avoid
        // selection keep-alive reparenting when a dropdown covers this route.
        addAutomaticKeepAlives: !widget.embedded,
        primary: false,
        controller: widget.embedded ? null : pageScroll,
        physics: widget.embedded ? const NeverScrollableScrollPhysics() : null,
        padding: widget.embedded ? EdgeInsets.zero : const EdgeInsets.all(24),
        children: [
          if (!widget.isAdmin) ...[
            Container(
              padding: const EdgeInsets.all(20),
              decoration: AfaqDesign.panelDecoration().copyWith(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFFEAF3FF), Color(0xFFFDF9EF)],
                ),
                border: Border.all(color: const Color(0xFFCDDCF0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFD7E8FF),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.groups_outlined,
                          color: AfaqDesign.blue,
                          size: 30,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Choose your teaching class',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  DropdownButtonFormField<String>(
                    key: ValueKey('curriculum-class-$classId'),
                    initialValue: classId ?? '',
                    isExpanded: true,
                    menuMaxHeight: 320,
                    borderRadius: BorderRadius.circular(16),
                    decoration: const InputDecoration(
                      labelText: 'Teaching class',
                      filled: true,
                      fillColor: Colors.white,
                      prefixIcon: Icon(Icons.groups_outlined),
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: '',
                        child: Text('All assigned classes'),
                      ),
                      for (final item in (data['classes'] as List))
                        DropdownMenuItem(
                          value: '${item['id']}',
                          child: Text(
                            '${item['name']}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      if (classId != null &&
                          !(data['classes'] as List).any(
                            (item) => '${item['id']}' == classId,
                          ))
                        DropdownMenuItem(
                          value: classId,
                          child: const Text('Selected class unavailable'),
                        ),
                    ],
                    onChanged: (value) {
                      final next = value == null || value.isEmpty
                          ? null
                          : value;
                      if (classId == next) return;
                      final keepDetails = (data['assignments'] as List).any(
                        (item) =>
                            '${item['id']}' == selectedAssignment &&
                            (next == null ||
                                (item['adoptions'] as List).any(
                                  (adoption) =>
                                      '${adoption['class']['id']}' == next,
                                )),
                      );
                      setState(() {
                        classId = next;
                        if (!keepDetails) {
                          selectedAssignment = null;
                          openLessons = false;
                        }
                      });
                      widget.onClassChanged?.call(classId ?? '');
                      scrollToTop();
                    },
                  ),
                  const SizedBox(height: 14),
                  Text(
                    '${assignments.length} curriculum ${assignments.length == 1 ? 'framework' : 'frameworks'} available'
                    '${classId == null ? ' across your assigned classes' : ' for this class'}',
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.4,
                      color: AfaqDesign.muted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
          ],
          if (!widget.isAdmin)
            Offstage(
              offstage: showDetails,
              child: TeacherCurriculumLibrary(
                key: ValueKey('curriculum-library-${classId ?? 'all'}'),
                assignments: assignments.cast<Map>(),
                onOpen: openAssignment,
              ),
            ),
          if (showDetails)
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: TextButton.icon(
                  onPressed: () {
                    setState(() => selectedAssignment = null);
                    scrollToTop();
                  },
                  icon: const Icon(Icons.arrow_back),
                  label: const Text('My assigned curriculum'),
                ),
              ),
            ),
          if (widget.isAdmin) ...[
            const Text(
              'Curriculum',
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              widget.isAdmin
                  ? 'Published frameworks available to your madrasa. Choose where they will be used.'
                  : 'Published frameworks adopted by your assigned classes.',
            ),
            const SizedBox(height: 16),
            const WorkspaceFormNotice(
              message:
                  'Availability, class adoption and learner achievement are separate. Reading a plan does not mark a lesson as taught or an objective as achieved.',
            ),
            const SizedBox(height: 20),
          ],
          if (assignments.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: AfaqDesign.panelDecoration(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.menu_book_outlined, size: 32),
                  const SizedBox(height: 16),
                  Text(
                    widget.isAdmin
                        ? 'Waiting for a published framework'
                        : (data['classes'] as List).isEmpty
                        ? 'A class assignment is needed'
                        : classId != null
                        ? 'No curriculum adopted for this class'
                        : 'Your classes are waiting for curriculum',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    widget.isAdmin
                        ? 'No published curriculum has been assigned to your madrasa yet.'
                        : classId != null
                        ? 'This class has no adopted curriculum yet. Your other assigned classes may have lesson plans available.'
                        : 'No curriculum has been adopted for your assigned classes yet. Contact your madrasa administrator.',
                  ),
                  const Divider(height: 32),
                  Text(
                    widget.isAdmin
                        ? 'Next: ask the Superadmin to publish and assign a framework to this madrasa. Then use it in a class and assign that class to a teacher.'
                        : (data['classes'] as List).isEmpty
                        ? 'Next: your madrasa admin assigns you a class and adopts its curriculum. Its topics and lesson plans will appear here.'
                        : 'Next: your madrasa admin selects an assigned framework and uses it in your class. Its topics and lesson plans will appear here.',
                  ),
                  if (!widget.isAdmin && classId != null) ...[
                    const SizedBox(height: 20),
                    OutlinedButton.icon(
                      onPressed: () {
                        setState(() {
                          classId = null;
                          selectedAssignment = null;
                          openLessons = false;
                        });
                        widget.onClassChanged?.call('');
                        scrollToTop();
                      },
                      icon: const Icon(Icons.groups_outlined),
                      label: const Text('View all assigned classes'),
                    ),
                  ],
                ],
              ),
            ),
          for (final item in assignments.where(
            (item) =>
                widget.isAdmin ||
                (showDetails && '${item['id']}' == selectedAssignment),
          )) ...[
            SchoolCurriculumDetail(
              key: ValueKey('curriculum-detail-${item['id']}-$classId'),
              assignment: item,
              isAdmin: widget.isAdmin,
              openLessons: openLessons,
              historyDate: historyDate,
              historySummary: historySummary,
              onRecord: (lesson) => recordTeaching(item, lesson),
              onHistory: (adoption) => showDialog<void>(
                context: context,
                builder: (_) => CurriculumDeliveryHistoryDialog(
                  load: widget.load,
                  adoptionId: '${adoption['id']}',
                  className: '${adoption['class']['name']}',
                ),
              ),
              onAdopt: saving || !canAdopt(item, data)
                  ? null
                  : () => adopt(Map<String, dynamic>.from(item), data),
              adoptionMessage: widget.isAdmin && !canAdopt(item, data)
                  ? adoptionUnavailableMessage(
                      Map<String, dynamic>.from(item),
                      data,
                    )
                  : null,
            ),
            const SizedBox(height: 16),
          ],
        ],
      );
    },
  );
}
