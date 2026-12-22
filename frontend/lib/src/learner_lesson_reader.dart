import 'design_tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'admin_forms.dart';
import 'api_client.dart';
import 'dashboard_components.dart';
import 'course_section_heading.dart';
import 'foundation_ui.dart';
import 'learning_page.dart';
import 'lesson_media_viewer.dart';
import 'lesson_contents.dart';
import 'learning_library_ui.dart';
import 'section_heading_band.dart';
import 'teacher_ui.dart';

class _ExitMediaFocusIntent extends Intent {
  const _ExitMediaFocusIntent();
}

class LearnerLessonReader extends StatefulWidget {
  const LearnerLessonReader({
    super.key,
    required this.id,
    required this.load,
    required this.submit,
    required this.apiBaseUrl,
    this.surfaceBuilder,
    this.outline = const [],
    this.embedded = false,
    this.onBack,
    this.openVideoOnLoad = false,
    this.backLabel = 'Back to course',
    this.courseInfo = const {},
  });
  final String id, apiBaseUrl, backLabel;
  final PageLoader load;
  final PageSubmitter submit;
  final LessonMediaBuilder? surfaceBuilder;
  final List<Map<String, dynamic>> outline;
  final bool embedded, openVideoOnLoad;
  final VoidCallback? onBack;
  final Map<String, dynamic> courseInfo;
  @override
  State<LearnerLessonReader> createState() => _LearnerLessonReaderState();
}

class _LearnerLessonReaderState extends State<LearnerLessonReader> {
  late String lessonId = widget.id;
  late Future<dynamic> current = requestLesson(lessonId);
  final lessonAnchor = GlobalKey();
  final lessonFocus = FocusNode(debugLabel: 'Current lesson');
  final mediaAnchor = GlobalKey();
  final notesAnchor = GlobalKey();
  final mediaFocus = FocusNode(debugLabel: 'Lesson resource');
  final notesFocus = FocusNode(debugLabel: 'Lesson notes');
  final resourcesAnchor = GlobalKey();
  final resourcesFocus = FocusNode(debugLabel: 'Lesson resources');
  final aboutAnchor = GlobalKey();
  final aboutFocus = FocusNode(debugLabel: 'About course');
  String workspaceTab = 'Lessons';
  final contentsScroll = ScrollController();
  bool saving = false, focusView = false;
  Map<String, dynamic>? savedProgress, selectedAsset;
  String? error;
  String resourceFilter = 'ALL';
  String? autoOpenedLesson;
  double readingSize = 18;
  final progressByLesson = <String, Map<String, dynamic>>{};

  Future<dynamic> requestLesson(String id) {
    final request = Future.sync(() => widget.load('/api/learner/lessons/$id'));
    // Handle fast failures before the next frame attaches PageResult. The
    // original future still delivers the error to the lesson's retry UI.
    request.ignore();
    return request;
  }

  @override
  void dispose() {
    lessonFocus.dispose();
    mediaFocus.dispose();
    notesFocus.dispose();
    resourcesFocus.dispose();
    aboutFocus.dispose();
    contentsScroll.dispose();
    super.dispose();
  }

  Future<void> complete() async {
    if (saving) return;
    setState(() {
      saving = true;
      error = null;
    });
    try {
      final result = await widget.submit(
        '/api/learner/lessons/$lessonId/progress',
        {'progressPercent': 100, 'markCompleted': true},
      );
      if (mounted) {
        setState(() {
          savedProgress = recordMap(result);
          progressByLesson[lessonId] = savedProgress!;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => error = e is ApiException
              ? e.message
              : 'Progress could not be saved. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  bool canOpen(Map<String, dynamic> asset) =>
      ['OPEN', 'PREVIEW'].contains(asset['accessState']) &&
      asset['sourceReady'] == true;

  bool resourceOpen(Map<String, dynamic> asset) =>
      selectedAsset?['id'] == asset['id'];

  bool lessonAvailable(Map<String, dynamic> lesson) =>
      ['OPEN', 'PREVIEW'].contains(lesson['accessState']);

  void changeLesson(Map<String, dynamic> lesson) {
    final id = recordText(lesson['id'], '');
    if (saving || !lessonAvailable(lesson) || id.isEmpty || id == lessonId) {
      return;
    }
    setState(() {
      lessonId = id;
      selectedAsset = null;
      savedProgress = null;
      error = null;
      focusView = false;
      resourceFilter = 'ALL';
      workspaceTab = 'Lessons';
      // The outline is navigation context, not authorization. Load each lesson
      // again so revoked access and updated progress are checked by the server.
      current = requestLesson(lessonId);
    });
    reveal(lessonAnchor, lessonFocus);
  }

  void reveal(GlobalKey anchor, FocusNode focus) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = anchor.currentContext;
      if (!mounted || target == null) return;
      focus.requestFocus();
      Scrollable.ensureVisible(
        target,
        alignment: 0,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 220),
      );
    });
  }

  void play(Map<String, dynamic> asset) {
    if (saving || !canOpen(asset)) return;
    setState(() {
      selectedAsset = asset;
      workspaceTab = 'Lessons';
    });
    reveal(mediaAnchor, mediaFocus);
  }

  void toggleFocus() {
    if (saving) return;
    setState(() => focusView = !focusView);
    reveal(mediaAnchor, mediaFocus);
  }

  void returnToNotes() {
    setState(() {
      focusView = false;
      selectedAsset = null;
      if (widget.embedded) workspaceTab = 'Resources';
    });
    if (widget.embedded) {
      reveal(resourcesAnchor, resourcesFocus);
    } else {
      reveal(notesAnchor, notesFocus);
    }
  }

  Widget resources(List<Map<String, dynamic>> assets) => SurfacePanel(
    padding: const EdgeInsets.all(18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.embedded) ...[
          CourseSectionHeading(
            'Lesson resources',
            icon: Icons.collections_bookmark_outlined,
            action: TeacherTag(
              '${assets.length} ${assets.length == 1 ? 'resource' : 'resources'}',
            ),
          ),
          const SizedBox(height: 12),
        ] else
          SectionHeadingBand(
            'Lesson resources',
            subtitle:
                '${assets.length} ${assets.length == 1 ? 'resource' : 'resources'}',
          ),
        if (assets.isEmpty)
          const EmptyRecords('No resources attached to this lesson.'),
        if (assets.length > 1) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final entry in const {
                'ALL': 'All resources',
                'VIDEO': 'Video',
                'AUDIO': 'Audio',
                'TEXT': 'Text',
                'IMAGE': 'Images',
                'PDF': 'PDF',
                'EMBED': 'Embedded video',
              }.entries)
                if (entry.key == 'ALL' ||
                    assets.any((a) => a['assetType'] == entry.key))
                  ChoiceChip(
                    key: ValueKey('resource-filter-${entry.key}'),
                    selected: resourceFilter == entry.key,
                    avatar: Icon(
                      entry.key == 'ALL'
                          ? Icons.grid_view_outlined
                          : lessonResourceIcon(entry.key),
                      size: 20,
                    ),
                    label: Text(
                      '${entry.value} (${entry.key == 'ALL' ? assets.length : assets.where((a) => a['assetType'] == entry.key).length})',
                    ),
                    onSelected: (_) =>
                        setState(() => resourceFilter = entry.key),
                  ),
            ],
          ),
          const SizedBox(height: 18),
        ],
        LayoutBuilder(
          builder: (context, box) {
            final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
            final columns = box.maxWidth >= 1050 * scale
                ? 3
                : box.maxWidth >= 600 * scale
                ? 2
                : 1;
            final width = (box.maxWidth - (columns - 1) * 16) / columns;
            return Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [
                for (final asset in assets.where(
                  (a) =>
                      resourceFilter == 'ALL' ||
                      a['assetType'] == resourceFilter,
                ))
                  SizedBox(width: width, child: _resourceTile(asset)),
              ],
            );
          },
        ),
      ],
    ),
  );

  String resourceAction(String kind) => switch (kind) {
    'VIDEO' || 'EMBED' => 'Watch video',
    'AUDIO' => 'Listen to audio',
    'PDF' => 'Open PDF',
    'IMAGE' => 'View image',
    'TEXT' => 'Read text',
    _ => 'Open resource',
  };

  Widget _resourceTile(Map<String, dynamic> asset) {
    final kind = recordText(asset['assetType']);
    final allowed = canOpen(asset);
    final active = resourceOpen(asset);
    final accent = allowed ? resourceAccent(kind) : muted;
    final label = !['OPEN', 'PREVIEW'].contains(asset['accessState'])
        ? 'Access required'
        : !allowed
        ? 'Not connected'
        : active
        ? 'Viewing now'
        : resourceAction(kind);
    return Semantics(
      key: ValueKey('resource-${asset['id']}'),
      selected: active,
      child: FilledButton.tonal(
        key: ValueKey('open-resource-${asset['id']}'),
        onPressed: saving || !allowed ? null : () => play(asset),
        style: FilledButton.styleFrom(
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.all(14),
          backgroundColor: accent.withValues(alpha: active ? .13 : .05),
          disabledBackgroundColor: paper,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: active ? accent : line),
          ),
        ),
        child: Row(
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: accent.withValues(alpha: .1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Padding(
                padding: const EdgeInsets.all(9),
                child: Icon(lessonResourceIcon(kind), color: accent),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    recordText(asset['title'], 'Lesson resource'),
                    style: const TextStyle(
                      color: ink,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(label, style: TextStyle(color: accent)),
                ],
              ),
            ),
            Icon(
              !allowed
                  ? Icons.lock_outline
                  : active
                  ? Icons.visibility_outlined
                  : Icons.arrow_forward,
              color: accent,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  Color resourceAccent(String kind) => switch (kind) {
    'PDF' => const Color(0xFFB73435),
    'AUDIO' => const Color(0xFF996C14),
    'IMAGE' => const Color(0xFF207C66),
    'VIDEO' || 'EMBED' => ink,
    _ => blue,
  };

  Widget reading(Map<String, dynamic> lesson) => Focus(
    key: notesAnchor,
    focusNode: notesFocus,
    child: SurfacePanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.embedded) ...[
            const CourseSectionHeading(
              'Lesson notes',
              icon: Icons.notes_rounded,
            ),
            const SizedBox(height: 10),
          ],
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 16,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (!widget.embedded)
                const Text(
                  'Lesson notes',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: ink,
                  ),
                ),
              Container(
                key: const ValueKey('lesson-reading-controls'),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: blue.withValues(alpha: .05),
                  border: Border.all(color: line),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 4,
                  children: [
                    const Icon(
                      Icons.text_fields,
                      size: AfaqDesign.iconSmall,
                      color: muted,
                    ),
                    Text(
                      '${readingSize.toInt()}px',
                      style: const TextStyle(color: muted, fontSize: 12),
                    ),
                    IconButton(
                      tooltip: 'Smaller lesson text',
                      onPressed: readingSize <= 14
                          ? null
                          : () => setState(() => readingSize -= 2),
                      icon: const Icon(
                        Icons.remove,
                        size: AfaqDesign.iconSmall,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Larger lesson text',
                      onPressed: readingSize >= 24
                          ? null
                          : () => setState(() => readingSize += 2),
                      icon: const Icon(Icons.add, size: AfaqDesign.iconSmall),
                    ),
                    TextButton(
                      onPressed: () => setState(() => readingSize = 18),
                      child: const Text('Reset text size'),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: 36),
          Align(
            alignment: Alignment.topLeft,
            child: ConstrainedBox(
              key: const ValueKey('lesson-reading-column'),
              constraints: const BoxConstraints(maxWidth: 760),
              child: SelectableText(
                lesson['contentText'] == null ||
                        recordText(lesson['contentText']).trim().isEmpty
                    ? 'This lesson has no reading text. Explore its resources to continue learning.'
                    : recordText(lesson['contentText']),
                style: TextStyle(
                  fontSize: readingSize,
                  height: 1.8,
                  color: ink,
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget completion(Map<String, dynamic> progress) {
    final completed =
        progress['completedAt'] != null ||
        recordNumber(progress['progressPercent']) >= 100;
    if (!widget.embedded && completed) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: forest.withValues(alpha: .08),
          border: Border.all(color: forest.withValues(alpha: .18)),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            const Icon(Icons.check_circle_outline, size: 36, color: forest),
            const SizedBox(width: 16),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Lesson completed',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: forest,
                    ),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'This lesson is marked complete.',
                    style: TextStyle(color: muted, height: 1.5),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }
    final status = TeacherTag(
      completed ? 'Completed' : '${progress['progressPercent'] ?? 0}% recorded',
      color: completed ? forest : muted,
    );
    final action = FilledButton.icon(
      key: const ValueKey('lesson-completion-action'),
      onPressed: saving || completed ? null : complete,
      style: widget.embedded
          ? FilledButton.styleFrom(
              backgroundColor: gold,
              foregroundColor: Colors.white,
              minimumSize: const Size(0, 48),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            )
          : null,
      icon: saving
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.check),
      label: Text(
        saving
            ? 'Saving...'
            : completed
            ? 'Lesson completed'
            : 'Mark complete',
      ),
    );
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.embedded)
          LayoutBuilder(
            builder: (context, box) {
              if (box.maxWidth < 480 ||
                  MediaQuery.textScalerOf(context).scale(14) > 21) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(alignment: Alignment.centerLeft, child: status),
                    const SizedBox(height: 12),
                    action,
                  ],
                );
              }
              return Row(children: [status, const Spacer(), action]);
            },
          )
        else
          Wrap(
            spacing: 16,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [status, action],
          ),
        if (!widget.embedded) const SizedBox(height: 12),
        if (!widget.embedded)
          const Text(
            'Mark complete when you finish this lesson. Opening a resource does not save completion.',
            style: TextStyle(color: muted, fontSize: 12, height: 1.6),
          ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: TeacherNotice(error!, warning: true),
          ),
      ],
    );
    return widget.embedded ? content : SurfacePanel(child: content);
  }

  Widget workspaceTabs() => Container(
    margin: const EdgeInsets.only(top: 16, bottom: 16),
    decoration: const BoxDecoration(
      border: Border(bottom: BorderSide(color: line)),
    ),
    child: Wrap(
      spacing: 16,
      children: [
        for (final item in const {
          'Lessons': Icons.play_circle_outline,
          'About': Icons.info_outline,
          'Resources': Icons.layers_outlined,
        }.entries)
          Container(
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: workspaceTab == item.key ? gold : Colors.transparent,
                  width: 3,
                ),
              ),
            ),
            child: TextButton.icon(
              key: ValueKey('course-tab-${item.key}'),
              style: TextButton.styleFrom(
                foregroundColor: workspaceTab == item.key ? gold : ink,
                minimumSize: const Size(0, 48),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                textStyle: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              onPressed: () {
                setState(() => workspaceTab = item.key);
                switch (item.key) {
                  case 'Lessons':
                    reveal(mediaAnchor, mediaFocus);
                  case 'About':
                    reveal(aboutAnchor, aboutFocus);
                  case 'Resources':
                    reveal(resourcesAnchor, resourcesFocus);
                }
              },
              icon: Icon(item.value, size: 24),
              label: Text(item.key),
            ),
          ),
      ],
    ),
  );

  Widget lessonHeading(Map<String, dynamic> lesson, int index) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      CourseSectionHeading(
        '${index < 0 ? '' : 'Lesson ${index + 1}: '}${recordText(lesson['title'])}',
        key: const ValueKey('workspace-lesson-title'),
        icon: Icons.auto_stories_outlined,
      ),
      if (recordText(lesson['summary'], '').trim().isNotEmpty) ...[
        const SizedBox(height: 8),
        Text(
          recordText(lesson['summary']),
          style: const TextStyle(color: muted, fontSize: 16, height: 1.5),
        ),
      ],
      const SizedBox(height: 14),
    ],
  );

  Widget adjacentLesson(Map<String, dynamic>? lesson, {required bool next}) {
    final available = lesson != null && lessonAvailable(lesson);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          lesson == null
              ? next
                    ? 'End of published lessons'
                    : 'You are at the first lesson'
              : recordText(lesson['title']),
          style: const TextStyle(color: ink, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        Text(
          lesson == null
              ? next
                    ? 'Review the curriculum for anything you still need to finish.'
                    : 'Work through the course at your own pace.'
              : '${recordText(lesson['moduleTitle'])}${available ? '' : ' / Access required'}',
          style: const TextStyle(color: muted, fontSize: 13, height: 1.5),
        ),
        const SizedBox(height: 12),
        if (next && lesson != null)
          FilledButton.icon(
            key: const ValueKey('next-lesson'),
            onPressed: !saving && available ? () => changeLesson(lesson) : null,
            icon: Icon(available ? Icons.arrow_forward : Icons.lock_outline),
            label: const Text('Next lesson'),
          )
        else if (!next)
          OutlinedButton.icon(
            key: const ValueKey('previous-lesson'),
            onPressed: !saving && available ? () => changeLesson(lesson) : null,
            icon: Icon(
              lesson != null && !available
                  ? Icons.lock_outline
                  : Icons.arrow_back,
            ),
            label: const Text('Previous lesson'),
          ),
      ],
    );
  }

  Widget contents(Map<String, dynamic> progress, {required bool compact}) {
    final content = Scrollbar(
      key: const ValueKey('course-contents-scrollbar'),
      controller: contentsScroll,
      thumbVisibility: true,
      interactive: true,
      child: SingleChildScrollView(
        key: const ValueKey('course-contents-scroll'),
        controller: contentsScroll,
        primary: false,
        padding: const EdgeInsets.only(right: 8),
        child: LessonContents(
          lessons: widget.outline,
          currentId: lessonId,
          progress: {...progressByLesson, lessonId: progress},
          onSelect: saving ? null : changeLesson,
        ),
      ),
    );
    return SurfacePanel(
      padding: EdgeInsets.zero,
      child: compact
          ? ExpansionTile(
              shape: const Border(),
              collapsedShape: const Border(),
              key: ValueKey('mobile-contents-$lessonId'),
              leading: widget.embedded
                  ? null
                  : const Icon(Icons.format_list_bulleted, color: gold),
              title: widget.embedded
                  ? const CourseSectionHeading(
                      'Course contents',
                      icon: Icons.format_list_bulleted,
                    )
                  : const Text(
                      'Course contents',
                      style: TextStyle(color: ink, fontWeight: FontWeight.w700),
                    ),
              subtitle: Text('${widget.outline.length} lessons'),
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: (MediaQuery.sizeOf(context).height * .4).clamp(
                      180,
                      360,
                    ),
                  ),
                  child: content,
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
                  child: widget.embedded
                      ? const CourseSectionHeading(
                          'Course contents',
                          icon: Icons.format_list_bulleted,
                        )
                      : const Text(
                          'Course contents',
                          style: TextStyle(
                            color: ink,
                            fontWeight: FontWeight.w700,
                            fontSize: 18,
                          ),
                        ),
                ),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: (MediaQuery.sizeOf(context).height * .55).clamp(
                      280,
                      600,
                    ),
                  ),
                  child: content,
                ),
              ],
            ),
    );
  }

  Widget courseProgress(Map<String, dynamic> progress) {
    final completed = widget.outline.where((item) {
      final id = recordText(item['id']);
      final state = id == lessonId
          ? progress
          : progressByLesson[id] ?? recordMap(item['progress']);
      return recordNumber(state['progressPercent']) >= 100;
    }).length;
    final total = widget.outline.length;
    final fraction = total == 0 ? 0.0 : completed / total;
    return SurfacePanel(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Course progress',
                  style: TextStyle(color: ink, fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                '${(fraction * 100).round()}%',
                style: const TextStyle(
                  color: ink,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          LinearProgressIndicator(
            value: fraction,
            minHeight: 8,
            color: gold,
            backgroundColor: line,
            borderRadius: BorderRadius.circular(6),
          ),
          const SizedBox(height: 10),
          Text(
            '$completed / $total lessons completed',
            style: const TextStyle(color: muted),
          ),
        ],
      ),
    );
  }

  Widget courseNavigation(int index) {
    final previous = index > 0 ? widget.outline[index - 1] : null;
    final next = index + 1 < widget.outline.length
        ? widget.outline[index + 1]
        : null;
    final locked = [
      previous,
      next,
    ].any((lesson) => lesson != null && !lessonAvailable(lesson));
    return SurfacePanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.embedded) ...[
            const CourseSectionHeading(
              'Continue your course',
              icon: Icons.route_outlined,
            ),
            const SizedBox(height: 8),
            const Text(
              'Moving between lessons does not mark them complete.',
              style: TextStyle(color: muted),
            ),
            const SizedBox(height: 16),
          ] else
            const PanelHeading(
              'Continue your course',
              subtitle: 'Moving between lessons does not mark them complete.',
            ),
          LayoutBuilder(
            builder: (context, box) {
              final before = adjacentLesson(previous, next: false);
              final after = adjacentLesson(next, next: true);
              if (box.maxWidth < 620) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [before, const Divider(height: 32), after],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: before),
                  const SizedBox(width: 32),
                  Expanded(child: after),
                ],
              );
            },
          ),
          if (locked) ...[
            const SizedBox(height: 18),
            const TeacherNotice(
              'A neighbouring lesson requires access. Return to the curriculum to see available previews or contact the school.',
              warning: true,
            ),
          ],
          const SizedBox(height: 18),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const ValueKey('course-outline'),
              onPressed: saving ? null : goBack,
              icon: const Icon(Icons.view_list_outlined),
              label: const Text('Return to curriculum'),
            ),
          ),
        ],
      ),
    );
  }

  void goBack() {
    if (widget.onBack != null) {
      widget.onBack!();
    } else {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !saving && !focusView,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop && focusView && !saving) toggleFocus();
    },
    child: Shortcuts(
      shortcuts: {
        if (focusView)
          const SingleActivator(LogicalKeyboardKey.escape):
              const _ExitMediaFocusIntent(),
      },
      child: Actions(
        actions: {
          _ExitMediaFocusIntent: CallbackAction<_ExitMediaFocusIntent>(
            onInvoke: (_) {
              if (focusView) toggleFocus();
              return null;
            },
          ),
        },
        child: LearningPage(
          embedded: widget.embedded,
          title: 'Lesson reader',
          backLabel: focusView
              ? 'Back to lesson'
              : widget.embedded
              ? 'My courses'
              : widget.backLabel,
          onBack: saving
              ? null
              : focusView
              ? toggleFocus
              : goBack,
          child: Focus(
            key: lessonAnchor,
            focusNode: lessonFocus,
            child: PageResult(
              key: ValueKey(lessonId),
              future: current,
              onRetry: () => setState(() {
                current = requestLesson(lessonId);
                error = null;
              }),
              builder: (raw) {
                final lesson = recordMap(recordMap(raw)['lesson']);
                final lessonIndex = widget.outline.indexWhere(
                  (item) => recordText(item['id']) == lessonId,
                );
                final assets = recordList(lesson['assets']);
                final available = assets.where(canOpen).toList();
                final playback = available
                    .where(
                      (asset) =>
                          ['VIDEO', 'EMBED'].contains(asset['assetType']),
                    )
                    .firstOrNull;
                final firstResource = playback ?? available.firstOrNull;
                // Load the authorised video surface, without autoplay or progress writes.
                if (widget.openVideoOnLoad && autoOpenedLesson != lessonId) {
                  autoOpenedLesson = lessonId;
                  selectedAsset = playback;
                }
                final selectedIndex = available.indexWhere(
                  (asset) => asset['id'] == selectedAsset?['id'],
                );
                final progress = savedProgress ?? recordMap(lesson['progress']);
                final stage = Focus(
                  key: mediaAnchor,
                  focusNode: mediaFocus,
                  child: selectedAsset == null
                      ? firstResource == null
                            ? const SizedBox.shrink()
                            : Align(
                                alignment: Alignment.centerLeft,
                                child: OutlinedButton.icon(
                                  key: ValueKey(
                                    playback != null
                                        ? 'load-lesson-player'
                                        : 'open-primary-resource',
                                  ),
                                  onPressed: saving
                                      ? null
                                      : () => play(firstResource),
                                  style: OutlinedButton.styleFrom(
                                    backgroundColor: ink,
                                    foregroundColor: Colors.white,
                                    minimumSize: const Size(0, 56),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 20,
                                      vertical: 16,
                                    ),
                                    textStyle: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  icon: Icon(
                                    lessonResourceIcon(
                                      recordText(firstResource['assetType']),
                                    ),
                                    size: 28,
                                  ),
                                  label: Text(
                                    '${resourceAction(recordText(firstResource['assetType']))}: ${recordText(firstResource['title'], 'Lesson resource')}',
                                  ),
                                ),
                              )
                      : LessonMediaViewer(
                          compactVideo: [
                            'VIDEO',
                            'EMBED',
                          ].contains(selectedAsset!['assetType']),
                          key: ValueKey(selectedAsset!['id']),
                          assetId: recordText(selectedAsset!['id']),
                          title: recordText(
                            selectedAsset!['title'],
                            'Lesson resource',
                          ),
                          load: widget.load,
                          apiBaseUrl: widget.apiBaseUrl,
                          surfaceBuilder: widget.surfaceBuilder,
                          onClose: returnToNotes,
                          closeLabel: widget.embedded
                              ? 'Back to resources'
                              : 'Back to lesson text',
                          focusView: focusView,
                          onToggleFocus: saving ? null : toggleFocus,
                          position: selectedIndex < 0
                              ? null
                              : selectedIndex + 1,
                          total: selectedIndex < 0 ? null : available.length,
                          onPrevious: saving || selectedIndex <= 0
                              ? null
                              : () => play(available[selectedIndex - 1]),
                          onNext:
                              saving ||
                                  selectedIndex < 0 ||
                                  selectedIndex >= available.length - 1
                              ? null
                              : () => play(available[selectedIndex + 1]),
                        ),
                );
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    LayoutBuilder(
                      builder: (context, box) {
                        final compactHeader = box.maxWidth < 600;
                        final title = Text(
                          key: const ValueKey('workspace-course-title'),
                          recordText(recordMap(lesson['course'])['title']),
                          style: TextStyle(
                            color: widget.embedded ? ink : blue,
                            fontSize: widget.embedded
                                ? (compactHeader ? 24 : 30)
                                : 16,
                            fontWeight: FontWeight.w700,
                          ),
                        );
                        final subject = recordText(
                          recordMap(widget.courseInfo['subject'])['name'],
                          '',
                        );
                        final name = widget.embedded
                            ? Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    key: const ValueKey(
                                      'workspace-course-icon',
                                    ),
                                    width: compactHeader ? 48 : 64,
                                    height: compactHeader ? 48 : 64,
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        colors: [gold, Color(0xFF916315)],
                                      ),
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    child: Icon(
                                      subjectStyle(subject).$1,
                                      color: Colors.white,
                                      size: compactHeader ? 28 : 34,
                                    ),
                                  ),
                                  SizedBox(width: compactHeader ? 12 : 18),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        title,
                                        if (recordText(
                                          widget.courseInfo['summary'],
                                          '',
                                        ).isNotEmpty) ...[
                                          const SizedBox(height: 8),
                                          Text(
                                            recordText(
                                              widget.courseInfo['summary'],
                                            ),
                                            style: const TextStyle(
                                              color: muted,
                                              fontSize: 16,
                                              height: 1.5,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ],
                              )
                            : title;
                        if (focusView || widget.outline.isEmpty) return name;
                        if (box.maxWidth < 760) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              name,
                              const SizedBox(height: 12),
                              courseProgress(progress),
                            ],
                          );
                        }
                        return Row(
                          children: [
                            Expanded(child: name),
                            const SizedBox(width: 24),
                            SizedBox(
                              width: 350,
                              child: courseProgress(progress),
                            ),
                          ],
                        );
                      },
                    ),
                    if (widget.embedded && !focusView) workspaceTabs(),
                    if (!widget.embedded && lessonIndex >= 0) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          TeacherTag(
                            'Lesson ${lessonIndex + 1} of ${widget.outline.length}',
                            color: gold,
                          ),
                          Text(
                            key: const ValueKey('current-module'),
                            recordText(
                              widget.outline[lessonIndex]['moduleTitle'],
                            ),
                            style: const TextStyle(color: muted, fontSize: 13),
                          ),
                        ],
                      ),
                    ],
                    if (!widget.embedded) const SizedBox(height: 8),
                    if (!widget.embedded)
                      Text(
                        recordText(lesson['title']),
                        style: TextStyle(
                          fontSize: MediaQuery.sizeOf(context).width < 600
                              ? 28
                              : 36,
                          fontWeight: FontWeight.w700,
                          color: ink,
                          height: 1.2,
                        ),
                      ),
                    if (!widget.embedded && lesson['summary'] != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(
                          recordText(lesson['summary']),
                          style: const TextStyle(
                            color: muted,
                            fontSize: 18,
                            height: 1.6,
                          ),
                        ),
                      ),
                    if (!widget.embedded) const SizedBox(height: 24),
                    if (focusView) stage,
                    if (!focusView)
                      LayoutBuilder(
                        builder: (context, box) {
                          if (!widget.embedded) {
                            final notes = Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (firstResource != null) ...[
                                  stage,
                                  const SizedBox(height: 20),
                                ],
                                reading(lesson),
                              ],
                            );
                            final sidebar = Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Focus(
                                  key: resourcesAnchor,
                                  focusNode: resourcesFocus,
                                  child: resources(assets),
                                ),
                                const SizedBox(height: 16),
                                completion(progress),
                                const SizedBox(height: 16),
                                const Text(
                                  'Opening a resource does not mark a lesson complete.',
                                  style: TextStyle(color: muted, height: 1.5),
                                ),
                                const SizedBox(height: 20),
                                OutlinedButton.icon(
                                  onPressed: saving ? null : goBack,
                                  icon: const Icon(Icons.arrow_back),
                                  label: Text(widget.backLabel),
                                ),
                                if (widget.outline.isNotEmpty) ...[
                                  const SizedBox(height: 20),
                                  contents(
                                    progress,
                                    compact: box.maxWidth < 1000,
                                  ),
                                ],
                              ],
                            );
                            if (box.maxWidth >= 1000 &&
                                MediaQuery.textScalerOf(context).scale(18) <=
                                    27) {
                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(flex: 2, child: notes),
                                  const SizedBox(width: 24),
                                  Expanded(child: sidebar),
                                ],
                              );
                            }
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                notes,
                                const SizedBox(height: 24),
                                sidebar,
                              ],
                            );
                          }
                          final lessonWorkspace = Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              lessonHeading(lesson, lessonIndex),
                              stage,
                              const SizedBox(height: 16),
                              Focus(
                                key: resourcesAnchor,
                                focusNode: resourcesFocus,
                                child: resources(assets),
                              ),
                              const SizedBox(height: 16),
                              completion(progress),
                            ],
                          );
                          if (widget.outline.isEmpty) return lessonWorkspace;
                          if (box.maxWidth >= 980) {
                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: lessonWorkspace),
                                const SizedBox(width: 24),
                                SizedBox(
                                  width: 350,
                                  child: contents(progress, compact: false),
                                ),
                              ],
                            );
                          }
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              lessonWorkspace,
                              const SizedBox(height: 18),
                              contents(progress, compact: true),
                            ],
                          );
                        },
                      ),
                    if (!focusView && widget.embedded) ...[
                      if (widget.embedded) ...[
                        const SizedBox(height: 24),
                        reading(lesson),
                        const SizedBox(height: 24),
                        Focus(
                          key: aboutAnchor,
                          focusNode: aboutFocus,
                          child: SurfacePanel(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const CourseSectionHeading(
                                  'About this course',
                                  icon: Icons.info_outline,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  recordText(
                                    widget.courseInfo['description'],
                                    recordText(
                                      widget.courseInfo['summary'],
                                      'No course description provided.',
                                    ),
                                  ),
                                  style: const TextStyle(
                                    color: muted,
                                    fontSize: 16,
                                    height: 1.6,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                    if (!focusView && lessonIndex >= 0) ...[
                      const SizedBox(height: 20),
                      courseNavigation(lessonIndex),
                    ],
                  ],
                );
              },
            ),
          ),
        ),
      ),
    ),
  );
}
