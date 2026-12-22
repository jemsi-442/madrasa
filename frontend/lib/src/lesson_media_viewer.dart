import 'design_tokens.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'api_client.dart';
import 'dashboard_components.dart';
import 'foundation_ui.dart';
import 'lesson_media_delivery.dart';
import 'lesson_document_surface.dart';
import 'media_player_samples.dart';
import 'lesson_playback_tools.dart';
import 'teacher_ui.dart';
import 'platform/lesson_media_native.dart'
    if (dart.library.js_interop) 'platform/lesson_media_web.dart'
    as platform;

typedef LessonMediaBuilder =
    Widget Function(
      LessonMediaDelivery delivery,
      VoidCallback onReady,
      VoidCallback onError,
    );

IconData lessonResourceIcon(String kind) => switch (kind) {
  'VIDEO' || 'EMBED' => Icons.play_circle_outline,
  'AUDIO' => Icons.headphones_outlined,
  'IMAGE' => Icons.image_outlined,
  'PDF' => Icons.picture_as_pdf_outlined,
  _ => Icons.description_outlined,
};

/// Authorized inline media, sharing the lesson's scroll area and navigation.
class LessonMediaViewer extends StatefulWidget {
  const LessonMediaViewer({
    super.key,
    required this.assetId,
    required this.load,
    required this.apiBaseUrl,
    this.title = 'Lesson resource',
    this.teacherResource = false,
    this.onClose,
    this.closeLabel = 'Back to lesson text',
    this.position,
    this.total,
    this.onPrevious,
    this.onNext,
    this.onToggleFocus,
    this.focusView = false,
    this.compactVideo = false,
    this.surfaceBuilder,
  }) : previewSample = null,
       assert((position == null) == (total == null)),
       assert(position == null || (position > 0 && position <= (total ?? 0)));

  const LessonMediaViewer.preview({
    super.key,
    required MediaPlayerSample sample,
    this.position,
    this.total,
    this.onPrevious,
    this.onNext,
    this.onToggleFocus,
    this.focusView = false,
    this.surfaceBuilder,
    this.onClose,
  }) : previewSample = sample,
       closeLabel = 'Back to lesson text',
       compactVideo = false,
       teacherResource = false,
       assetId = '',
       apiBaseUrl = '',
       title = 'Player preview',
       load = null,
       assert((position == null) == (total == null)),
       assert(position == null || (position > 0 && position <= (total ?? 0)));
  final String assetId, apiBaseUrl, title, closeLabel;
  final bool teacherResource;
  final PageLoader? load;
  final MediaPlayerSample? previewSample;
  final VoidCallback? onClose;
  final int? position, total;
  final VoidCallback? onPrevious, onNext, onToggleFocus;
  final bool focusView;
  final bool compactVideo;
  final LessonMediaBuilder? surfaceBuilder;
  @override
  State<LessonMediaViewer> createState() => _LessonMediaViewerState();
}

class _LessonMediaViewerState extends State<LessonMediaViewer> {
  LessonMediaDelivery? delivery;
  bool loading = false, ready = false;
  String? error;
  int generation = 0;
  Timer? timeout;
  ModalRoute<dynamic>? owningRoute;
  bool get playback => ['VIDEO', 'AUDIO'].contains(delivery?.kind);
  Color get secondary => playback ? playbackMuted : muted;

  @override
  void initState() {
    super.initState();
    reload();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route == null || identical(route, owningRoute)) return;
    owningRoute = route;
    route.popped.then((_) {
      if (!mounted || !identical(route, owningRoute)) return;
      // Release streams immediately on Back, not after the outgoing route's
      // overlays/transition finish. Also invalidate any pending authorization.
      generation++;
      timeout?.cancel();
      setState(() {
        delivery = null;
        loading = false;
        ready = false;
        error = null;
      });
    });
  }

  @override
  void didUpdateWidget(covariant LessonMediaViewer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.assetId != widget.assetId ||
        oldWidget.teacherResource != widget.teacherResource ||
        oldWidget.apiBaseUrl != widget.apiBaseUrl ||
        oldWidget.previewSample != widget.previewSample) {
      loading = false;
      reload();
    }
  }

  Future<void> reload() async {
    if (loading) return;
    timeout?.cancel();
    final request = ++generation;
    setState(() {
      loading = true;
      delivery = null;
      error = null;
      ready = false;
    });
    try {
      final LessonMediaDelivery parsed;
      if (widget.previewSample case final sample?) {
        parsed = sample.delivery;
      } else {
        final raw = await widget.load!(
          '/api/${widget.teacherResource ? 'courses' : 'learner'}/assets/${Uri.encodeComponent(widget.assetId)}/open',
        );
        parsed = LessonMediaDelivery.parse(
          recordMap(raw),
          apiBaseUrl: widget.apiBaseUrl,
          assetId: widget.assetId,
          teacherResource: widget.teacherResource,
        );
      }
      if (!mounted || request != generation) return;
      setState(() => delivery = parsed);
      timeout = Timer(const Duration(seconds: 15), () {
        if (mounted && request == generation && !ready) {
          setState(
            () => error =
                'This resource is taking longer to load. Check your connection and try Reload player.',
          );
        }
      });
    } catch (e) {
      if (mounted && request == generation) {
        setState(
          () => error = e is ApiException
              ? e.message
              : e is FormatException
              ? e.message.toString()
              : 'The media could not be loaded. Please try again.',
        );
      }
    } finally {
      if (mounted && request == generation) setState(() => loading = false);
    }
  }

  void onReady(int request) {
    if (!mounted || request != generation) return;
    timeout?.cancel();
    setState(() {
      ready = true;
      error = null;
    });
  }

  void onError(int request) {
    if (!mounted || request != generation) return;
    timeout?.cancel();
    setState(() {
      ready = false;
      error = widget.previewSample != null
          ? 'This sample could not be displayed. Try Reload player or choose another sample. Audio and video require a supported browser or mobile device.'
          : 'This resource could not be displayed. Check your connection and reload. If it still fails, ask your teacher to check the file format and media hosting permissions.';
    });
  }

  @override
  void dispose() {
    timeout?.cancel();
    super.dispose();
  }

  Widget compactActions() => Material(
    color: const Color(0xCC0D0E10),
    borderRadius: BorderRadius.circular(12),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Reload player',
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          visualDensity: VisualDensity.standard,
          onPressed: loading ? null : reload,
          color: Colors.white,
          icon: const Icon(Icons.refresh),
        ),
        if (widget.onToggleFocus != null)
          IconButton(
            key: const ValueKey('media-focus-view'),
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            visualDensity: VisualDensity.standard,
            tooltip: widget.focusView ? 'Exit focus view' : 'Focus view',
            onPressed: widget.onToggleFocus,
            color: Colors.white,
            icon: Icon(
              widget.focusView ? Icons.close_fullscreen : Icons.open_in_full,
            ),
          ),
        if (widget.onClose != null)
          IconButton(
            key: const ValueKey('return-to-lesson-text'),
            tooltip: 'Close player',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            visualDensity: VisualDensity.standard,
            onPressed: widget.onClose,
            color: Colors.white,
            icon: const Icon(Icons.close),
          ),
      ],
    ),
  );

  double videoHeight(BuildContext context, double width) {
    final compact =
        width < 652 || MediaQuery.textScalerOf(context).scale(13) > 20;
    // Controls sit below the picture, not inside its 16:9 allocation.
    final largeText = MediaQuery.textScalerOf(context).scale(14) > 21;
    final toolbar = compact
        ? (largeText || width < 292 ? 250.0 : 190.0)
        : 128.0;
    final naturalHeight = width * 9 / 16 + toolbar;
    if (widget.compactVideo && !compact) {
      // Inline course video fills its column without cropping its aspect ratio.
      return width * 9 / 16;
    }
    final availableHeight =
        MediaQuery.sizeOf(context).height *
        (widget.compactVideo && !widget.focusView ? .48 : .72);
    return naturalHeight.clamp(
      toolbar + 160,
      availableHeight < toolbar + 160 ? toolbar + 160 : availableHeight,
    );
  }

  Widget surface(LessonMediaDelivery source) {
    final request = generation;
    final document = ['PDF', 'IMAGE', 'TEXT'].contains(source.kind);
    void onLoaded() => onReady(request);
    void onFailed() => onError(request);
    // Media readers own their selection and scroll state. Do not register their
    // replaced surfaces with the surrounding page's text-selection delegate.
    return SelectionContainer.disabled(
      child: LayoutBuilder(
        builder: (context, box) => SizedBox(
          key: const ValueKey('lesson-media-stage'),
          height: source.kind == 'AUDIO'
              ? 440
              : source.kind == 'PDF'
              ? (MediaQuery.sizeOf(context).height * .82).clamp(420.0, 1100.0)
              : document
              ? (MediaQuery.sizeOf(context).height *
                        (widget.focusView ? .75 : .6))
                    .clamp(300.0, widget.focusView ? 900.0 : 680.0)
              : source.kind == 'VIDEO'
              ? videoHeight(context, box.maxWidth)
              : (box.maxWidth * 9 / 16).clamp(
                  240.0,
                  widget.focusView ? 900.0 : 620.0,
                ),
          child: ColoredBox(
            color: document ? const Color(0xFFF3F4F3) : const Color(0xFF0D0E10),
            child: Padding(
              padding: EdgeInsets.all(
                document && source.kind != 'PDF' ? 12 : 0,
              ),
              child: KeyedSubtree(
                key: ValueKey(generation),
                child: widget.surfaceBuilder != null
                    ? widget.surfaceBuilder!(source, onLoaded, onFailed)
                    : document
                    ? LessonDocumentSurface(
                        delivery: source,
                        onReady: onLoaded,
                        onError: onFailed,
                        onClose: widget.onClose,
                      )
                    : platform.LessonMediaSurface(
                        overlayControls: widget.compactVideo,
                        delivery: source,
                        onReady: onLoaded,
                        onError: onFailed,
                        onToggleFocus: widget.onToggleFocus,
                        focusView: widget.focusView,
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: delivery?.kind == 'VIDEO' && !widget.compactVideo
            ? ((MediaQuery.sizeOf(context).height * .72 - 128).clamp(
                    200.0,
                    540.0,
                  ) *
                  16 /
                  9)
            : double.infinity,
      ),
      child: Material(
        color: playback ? playbackPanel : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: line),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!widget.compactVideo)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          lessonResourceIcon(delivery?.kind ?? ''),
                          color: gold,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            delivery?.title ?? widget.title,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: playback ? Colors.white : ink,
                            ),
                          ),
                        ),
                        if (widget.onToggleFocus != null &&
                            MediaQuery.sizeOf(context).width < 600)
                          IconButton(
                            key: const ValueKey('media-focus-view'),
                            tooltip: widget.focusView
                                ? 'Exit focus view'
                                : 'Focus view',
                            onPressed: widget.onToggleFocus,
                            color: playback ? playbackAccent : ink,
                            constraints: const BoxConstraints(
                              minWidth: 48,
                              minHeight: 48,
                            ),
                            icon: Icon(
                              widget.focusView
                                  ? Icons.close_fullscreen
                                  : Icons.open_in_full,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        TeacherTag(
                          loading
                              ? 'Opening resource'
                              : error != null
                              ? 'Needs attention'
                              : ready
                              ? 'Ready'
                              : 'Loading controls',
                          color: playback
                              ? (error != null
                                    ? playbackAccent
                                    : const Color(0xFF7DDCB4))
                              : (error != null ? gold : forest),
                        ),
                        if (delivery != null)
                          Text(
                            delivery!.kind,
                            style: TextStyle(color: secondary, fontSize: 11),
                          ),
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: playback ? playbackAccent : ink,
                          ),
                          onPressed: loading ? null : reload,
                          icon: const Icon(
                            Icons.refresh,
                            size: AfaqDesign.iconSmall,
                          ),
                          label: Text(
                            playback ? 'Reload player' : 'Reload resource',
                          ),
                        ),
                        if (widget.onToggleFocus != null &&
                            MediaQuery.sizeOf(context).width >= 600)
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              foregroundColor: playback ? playbackAccent : ink,
                            ),
                            key: const ValueKey('media-focus-view'),
                            onPressed: widget.onToggleFocus,
                            icon: Icon(
                              widget.focusView
                                  ? Icons.close_fullscreen
                                  : Icons.open_in_full,
                              size: AfaqDesign.iconSmall,
                            ),
                            label: Text(
                              widget.focusView
                                  ? 'Exit focus view'
                                  : 'Focus view',
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            if (widget.compactVideo && !widget.teacherResource)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                child: Text(
                  error == null ? widget.title : 'Needs attention',
                  style: TextStyle(
                    color: playback ? Colors.white : ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            if (widget.position != null &&
                (!widget.compactVideo || !widget.teacherResource))
              Container(
                key: const ValueKey('media-resource-navigation'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: playback ? const Color(0xFF191A1C) : paper,
                  border: Border(
                    top: BorderSide(color: playback ? Colors.white12 : line),
                    bottom: BorderSide(color: playback ? Colors.white12 : line),
                  ),
                ),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 16,
                  runSpacing: 8,
                  children: [
                    Text(
                      widget.previewSample == null
                          ? 'Resource ${widget.position} of ${widget.total} available'
                          : 'Sample ${widget.position} of ${widget.total}',
                      style: TextStyle(color: secondary, fontSize: 13),
                    ),
                    if ((widget.total ?? 0) > 1)
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        spacing: 12,
                        runSpacing: 8,
                        children: [
                          OutlinedButton.icon(
                            style: playback
                                ? OutlinedButton.styleFrom(
                                    foregroundColor: Colors.white,
                                    disabledForegroundColor: Colors.white30,
                                    side: const BorderSide(
                                      color: Colors.white24,
                                    ),
                                  )
                                : null,
                            key: const ValueKey('previous-resource'),
                            onPressed: widget.onPrevious,
                            icon: const Icon(
                              Icons.chevron_left,
                              size: AfaqDesign.iconSmall,
                            ),
                            label: const Text('Previous'),
                          ),
                          OutlinedButton.icon(
                            style: playback
                                ? OutlinedButton.styleFrom(
                                    foregroundColor: Colors.white,
                                    disabledForegroundColor: Colors.white30,
                                    side: const BorderSide(
                                      color: Colors.white24,
                                    ),
                                  )
                                : null,
                            key: const ValueKey('next-resource'),
                            onPressed: widget.onNext,
                            icon: const Icon(
                              Icons.chevron_right,
                              size: AfaqDesign.iconSmall,
                            ),
                            label: const Text('Next'),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            if (loading)
              const SizedBox(
                height: 200,
                child: Center(child: CircularProgressIndicator()),
              ),
            if (delivery case final source?) ...[
              if (widget.compactVideo)
                Stack(
                  children: [
                    SizedBox(width: double.infinity, child: surface(source)),
                    Positioned(top: 8, right: 8, child: compactActions()),
                  ],
                )
              else
                surface(source),
              if (error != null ||
                  (!widget.compactVideo && (!ready || !playback)))
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
                  child: Text(
                    error != null
                        ? 'Playback needs attention. Reload the player or choose another resource.'
                        : source.kind == 'EMBED'
                        ? 'Use the embedded player controls without leaving your lesson.'
                        : ready
                        ? switch (source.kind) {
                            'PDF' =>
                              'Scroll through the pages or use the page and zoom controls.',
                            'IMAGE' =>
                              'Pinch or scroll to zoom. Drag to move around the image.',
                            'TEXT' => 'Read your lesson resource here.',
                            _ =>
                              'Use the player controls to play, pause and seek.',
                          }
                        : 'Loading media controls...',
                    style: TextStyle(
                      color: secondary,
                      fontSize: 12,
                      height: 1.6,
                    ),
                  ),
                ),
            ],
            if (error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 0),
                child: TeacherNotice(error!, warning: true),
              ),
            if (widget.compactVideo && delivery == null)
              Align(alignment: Alignment.centerRight, child: compactActions()),
            if (!widget.compactVideo)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (widget.onClose != null)
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: playback ? playbackAccent : ink,
                        ),
                        key: const ValueKey('return-to-lesson-text'),
                        onPressed: widget.onClose,
                        icon: const Icon(
                          Icons.menu_book_outlined,
                          size: AfaqDesign.iconSmall,
                        ),
                        label: Text(widget.closeLabel),
                      ),
                    Text(
                      widget.previewSample == null
                          ? 'Opening media does not mark the lesson complete.'
                          : 'Sample only. No school records or learning progress are saved.',
                      style: TextStyle(
                        color: secondary,
                        fontSize: 11,
                        height: 1.5,
                      ),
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
