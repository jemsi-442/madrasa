import 'package:flutter/material.dart';
import 'api_client.dart';
import 'dashboard_components.dart' show PageLoader;
import 'design_tokens.dart';
import 'workspace_form_dialog.dart';

class QuranReaderButton extends StatelessWidget {
  const QuranReaderButton({
    super.key,
    required this.label,
    required this.subtitle,
    required this.onPressed,
  });

  final String label, subtitle;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: onPressed,
    style: FilledButton.styleFrom(
      backgroundColor: AfaqDesign.ink,
      foregroundColor: Colors.white,
      minimumSize: const Size(0, 56),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    child: Row(
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: onPressed == null
                ? Colors.transparent
                : const Color(0xffffedc4),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Icon(
              Icons.menu_book_rounded,
              color: onPressed == null ? null : AfaqDesign.actionGold,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 14,
                  color: onPressed == null ? null : const Color(0xffd2e3f0),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        const Icon(Icons.arrow_forward, size: 19),
      ],
    ),
  );
}

Future<void> showQuranReader(
  BuildContext context,
  PageLoader load, {
  int? initialChapterId,
  int? ayahFrom,
  int? ayahTo,
  String contentPath = '/api/teacher-workspace/quran/content',
}) => showDialog<void>(
  context: context,
  builder: (context) => WorkspaceFormDialog(
    title: const Text("Qur'an Reader"),
    eyebrow: 'AFAQ / READING SPACE',
    icon: Icons.menu_book_outlined,
    content: SizedBox(
      width: 900,
      height: MediaQuery.sizeOf(context).height * .6,
      child: QuranReader(
        load: load,
        initialChapterId: initialChapterId,
        ayahFrom: ayahFrom,
        ayahTo: ayahTo,
        contentPath: contentPath,
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Close reader'),
      ),
    ],
  ),
);

/// Read-only provider content. Deliberately has no student or submission context.
class QuranReader extends StatefulWidget {
  const QuranReader({
    super.key,
    required this.load,
    this.initialChapterId,
    this.ayahFrom,
    this.ayahTo,
    this.contentPath = '/api/teacher-workspace/quran/content',
  });
  final PageLoader load;
  final String contentPath;
  final int? initialChapterId, ayahFrom, ayahTo;

  @override
  State<QuranReader> createState() => _QuranReaderState();
}

class _QuranReaderState extends State<QuranReader> {
  final scroll = ScrollController();
  final ayahAnchor = GlobalKey();
  static const pageSize = 10;
  int? jumpTarget;
  List<Map> chapters = [], verses = [];
  int? chapterId, nextPage;
  int page = 1, totalPages = 1, generation = 0;
  bool loading = true, limited = false;
  String? error;
  bool accessFailure = false;
  String? passageNotice;

  int pageForAyah(int number) => (number - 1) ~/ pageSize + 1;
  int get passagePage => pageForAyah(widget.ayahFrom ?? 1);
  Map? get currentChapter =>
      chapters.where((row) => row['id'] == chapterId).firstOrNull;

  void revealTarget(int request) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || generation != request) return;
      final anchor = ayahAnchor.currentContext;
      if (anchor != null) Scrollable.ensureVisible(anchor);
    });
  }

  Future<void> goToAyah() async {
    final chapter = currentChapter;
    final count = chapter?['verses_count'];
    if (count is! int || count < 1 || loading || accessFailure) return;
    final number = await showDialog<int>(
      context: context,
      builder: (_) =>
          _AyahPicker(name: '${chapter!['name_simple']}', count: count),
    );
    if (!mounted || number == null || chapterId != chapter!['id']) return;
    if (page == pageForAyah(number) &&
        verses.any((v) => v['verse_number'] == number)) {
      setState(() => jumpTarget = number);
      revealTarget(generation);
    } else {
      await loadVerses(pageForAyah(number), target: number);
    }
  }

  bool selectedVerse(Map verse) {
    final number = verse['verse_number'];
    return chapterId == widget.initialChapterId &&
        widget.ayahFrom != null &&
        number is int &&
        number >= widget.ayahFrom! &&
        number <= (widget.ayahTo ?? widget.ayahFrom!);
  }

  @override
  void initState() {
    super.initState();
    loadChapters();
  }

  @override
  void dispose() {
    generation++;
    scroll.dispose();
    super.dispose();
  }

  String failure(Object exception) {
    if (exception is ApiException) {
      if (exception.code == 'QURAN_CONNECTION_UNAVAILABLE') {
        return 'The school server could not reach Quran Foundation. Choose Try again to reopen this page.';
      }
      if (exception.code == 'QURAN_NOT_CONFIGURED') {
        return 'Quran reading has not been enabled by your school. Please contact the school office.';
      }
      if (exception.statusCode == 401) {
        return 'Your session has expired. Sign in again.';
      }
      if (exception.statusCode == 403) {
        return 'Quran content is not available for this account.';
      }
    }
    return 'Quran content is unavailable. The provider may not be configured or reachable. No replacement text is shown.';
  }

  void failed(Object exception, int request) {
    if (!mounted || request != generation) return;
    setState(() {
      loading = false;
      verses = [];
      error = failure(exception);
      accessFailure =
          exception is ApiException &&
          [401, 403].contains(exception.statusCode);
    });
  }

  Future<void> loadChapters() async {
    final request = ++generation;
    setState(() {
      loading = true;
      error = null;
      accessFailure = false;
      verses = [];
    });
    try {
      final data = await widget.load('${widget.contentPath}/chapters') as Map;
      final rows = (data['chapters'] as List).cast<Map>();
      final isLimited = data['limitedContent'] == true;
      final available = rows
          .where((row) => !isLimited || (row['id'] as int) <= 2)
          .toList();
      if (available.isEmpty) {
        throw const FormatException('No available chapters');
      }
      if (!mounted || request != generation) return;
      final requested = widget.initialChapterId;
      final chosen = requested == null
          ? available.first
          : available.where((row) => row['id'] == requested).firstOrNull;
      final start = widget.ayahFrom;
      final end = widget.ayahTo ?? start;
      final count = chosen?['verses_count'];
      final invalidPassage =
          start != null &&
          (start < 1 || end! < start || count is! int || end > count);
      setState(() {
        chapters = available;
        limited = isLimited;
        chapterId = chosen?['id'] as int?;
        passageNotice = chosen == null
            ? 'The tracker surah is unavailable in this environment. Choose another surah to read without changing your tracker.'
            : invalidPassage
            ? 'The tracker passage is outside the available surah. Check the selected ayahs in the tracker.'
            : null;
        if (invalidPassage) chapterId = null;
        loading = false;
      });
      if (chapterId != null) {
        await loadVerses(requested == null ? 1 : passagePage);
      }
    } catch (exception) {
      failed(exception, request);
    }
  }

  Future<void> loadVerses(int targetPage, {int? target}) async {
    final request = ++generation;
    setState(() {
      page = targetPage;
      jumpTarget = target;
      loading = true;
      error = null;
      accessFailure = false;
      verses = [];
      nextPage = null;
      passageNotice = null;
    });
    if (scroll.hasClients) scroll.jumpTo(0);
    try {
      final data =
          await widget.load(
                '${widget.contentPath}/chapters/$chapterId/verses?page=$targetPage&per_page=$pageSize',
              )
              as Map;
      final rows = (data['verses'] as List).cast<Map>();
      final pagination = data['pagination'] as Map;
      final returnedTotal = pagination['total_pages'];
      final returnedNext = pagination['next_page'];
      if (data['chapterId'] != chapterId ||
          pagination['current_page'] != targetPage ||
          returnedTotal is! int ||
          returnedTotal < targetPage ||
          returnedNext !=
              (targetPage < returnedTotal ? targetPage + 1 : null) ||
          rows.isEmpty ||
          (target != null && !rows.any((v) => v['verse_number'] == target)) ||
          rows.any(
            (row) =>
                row['text_uthmani'] is! String ||
                (row['text_uthmani'] as String).isEmpty,
          )) {
        throw const FormatException('Invalid reader response');
      }
      if (!mounted || request != generation) return;
      setState(() {
        verses = rows;
        nextPage = returnedNext as int?;
        totalPages = returnedTotal;
        loading = false;
      });
      if (target != null) revealTarget(request);
    } catch (exception) {
      failed(exception, request);
    }
  }

  Future<void> searchSurah() async {
    final selected = await showDialog<int>(
      context: context,
      builder: (_) => _SurahSearch(chapters: chapters, currentId: chapterId),
    );
    if (!mounted || selected == null || selected == chapterId) return;
    chapterId = selected;
    await loadVerses(1);
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    controller: scroll,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (loading) ...[
          const LinearProgressIndicator(color: AfaqDesign.green),
          const SizedBox(height: 8),
          const Text('Loading Quran content...'),
          const SizedBox(height: 12),
        ],
        const Text(
          'Content source: Quran Foundation',
          style: TextStyle(color: _readerForest, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        const Text(
          'Reading does not record student achievement or save a learning session.',
        ),
        if (limited) ...[
          const SizedBox(height: 12),
          const WorkspaceFormNotice(
            message:
                'Test environment: only Al-Fatihah and Al-Baqarah are available. This is not the full Quran.',
          ),
        ],
        if (chapters.isNotEmpty) ...[
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: loading || accessFailure ? null : searchSurah,
            style: OutlinedButton.styleFrom(
              alignment: AlignmentDirectional.centerStart,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              foregroundColor: _readerForest,
              backgroundColor: const Color(0xffedf6f1),
              side: const BorderSide(color: Color(0xffb9d8c9)),
            ),
            child: Row(
              children: [
                const Icon(Icons.menu_book_outlined, color: _readerForest),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Choose surah'),
                      Text(
                        chapterId == null
                            ? 'Choose by name or number'
                            : '$chapterId. ${currentChapter?['name_simple']}',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: AfaqDesign.ink,
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.search),
              ],
            ),
          ),
          if (currentChapter?['verses_count'] case int count when count > 0)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: loading || accessFailure ? null : goToAyah,
                style: TextButton.styleFrom(
                  foregroundColor: AfaqDesign.actionGold,
                ),
                icon: const Icon(Icons.format_list_numbered),
                label: const Text('Go to ayah'),
              ),
            ),
        ],
        const SizedBox(height: 20),
        if (widget.initialChapterId != null && widget.ayahFrom != null) ...[
          Text(
            'Tracker passage: ${widget.initialChapterId}:${widget.ayahFrom}'
            ' - ${widget.initialChapterId}:${widget.ayahTo ?? widget.ayahFrom}',
          ),
          const SizedBox(height: 12),
        ],
        if (!loading && passageNotice != null) ...[
          WorkspaceFormNotice(message: passageNotice!),
        ] else if (!loading && error != null) ...[
          WorkspaceFormNotice(message: error!),
          if (!accessFailure)
            Wrap(
              spacing: 12,
              children: [
                TextButton(
                  onPressed: () => chapterId == null
                      ? loadChapters()
                      : loadVerses(page, target: jumpTarget),
                  child: const Text('Try again'),
                ),
                if (chapters.isNotEmpty && page > 1)
                  TextButton(
                    onPressed: () => loadVerses(page - 1),
                    child: const Text('Previous page'),
                  ),
              ],
            ),
        ] else if (!loading) ...[
          for (final verse in verses)
            _ReaderAyah(
              key: jumpTarget != null && verse['verse_number'] == jumpTarget
                  ? ayahAnchor
                  : null,
              reference: 'Ayah ${verse['verse_key']}',
              text: verse['text_uthmani'] as String,
              readingHere:
                  jumpTarget != null && verse['verse_number'] == jumpTarget,
              tracked: selectedVerse(verse),
            ),
          Text('Page $page of $totalPages'),
          Wrap(
            spacing: 12,
            children: [
              TextButton(
                onPressed: page > 1 ? () => loadVerses(page - 1) : null,
                child: const Text('Previous'),
              ),
              TextButton(
                onPressed: nextPage != null
                    ? () => loadVerses(nextPage!)
                    : null,
                child: const Text('Next'),
              ),
            ],
          ),
        ],
      ],
    ),
  );
}

const _readerForest = Color(0xff205a46);

class _ReaderAyah extends StatelessWidget {
  const _ReaderAyah({
    super.key,
    required this.reference,
    required this.text,
    required this.readingHere,
    required this.tracked,
  });
  final String reference, text;
  final bool readingHere, tracked;

  @override
  Widget build(BuildContext context) {
    final accent = readingHere
        ? AfaqDesign.gold
        : tracked
        ? AfaqDesign.green
        : AfaqDesign.actionGold;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            readingHere
                ? const Color(0xfffff1d0)
                : tracked
                ? const Color(0xffe4f3ea)
                : AfaqDesign.paper,
            Colors.white,
          ],
        ),
        border: Border.all(
          color: readingHere || tracked ? accent : const Color(0xffe4ddcd),
        ),
        borderRadius: BorderRadius.circular(AfaqDesign.panelRadius),
        boxShadow: AfaqDesign.cardShadows(accent),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _ReadingLabel(
                reference,
                Icons.menu_book_outlined,
                AfaqDesign.ink,
                const Color(0xffe7edf3),
              ),
              if (readingHere)
                const _ReadingLabel(
                  'Reading here',
                  Icons.bookmark_outline,
                  Color(0xff775411),
                  Color(0xffffe5a7),
                ),
              if (tracked)
                const _ReadingLabel(
                  'Selected in tracker',
                  Icons.check_circle_outline,
                  _readerForest,
                  Color(0xffcfebda),
                ),
            ],
          ),
          const SizedBox(height: 12),
          SelectableText(
            text,
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.right,
            style: const TextStyle(
              color: AfaqDesign.ink,
              fontSize: 30,
              height: 2,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReadingLabel extends StatelessWidget {
  const _ReadingLabel(this.label, this.icon, this.ink, this.fill);
  final String label;
  final IconData icon;
  final Color ink, fill;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: fill,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: ink),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                color: ink,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _AyahPicker extends StatefulWidget {
  const _AyahPicker({required this.name, required this.count});
  final String name;
  final int count;

  @override
  State<_AyahPicker> createState() => _AyahPickerState();
}

class _AyahPickerState extends State<_AyahPicker> {
  final form = GlobalKey<FormState>();

  @override
  Widget build(BuildContext context) {
    final count = widget.count;
    void submit() {
      if (form.currentState!.validate()) form.currentState!.save();
    }

    return AlertDialog(
      scrollable: true,
      title: const Text('Go to ayah'),
      content: Form(
        key: form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(widget.name, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            TextFormField(
              autofocus: true,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.go,
              decoration: InputDecoration(
                labelText: 'Ayah number',
                helperText: 'Choose from 1 to $count',
              ),
              validator: (text) {
                final number = int.tryParse(text?.trim() ?? '', radix: 10);
                return number != null && number >= 1 && number <= count
                    ? null
                    : 'Enter a number from 1 to $count.';
              },
              onSaved: (text) =>
                  Navigator.pop(context, int.parse(text!.trim())),
              onFieldSubmitted: (_) => submit(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: submit, child: const Text('Go to ayah')),
      ],
    );
  }
}

class _SurahSearch extends StatefulWidget {
  const _SurahSearch({required this.chapters, required this.currentId});
  final List<Map> chapters;
  final int? currentId;

  @override
  State<_SurahSearch> createState() => _SurahSearchState();
}

class _SurahSearchState extends State<_SurahSearch> {
  String query = '';
  String searchKey(String text) =>
      text.toLowerCase().replaceAll(RegExp(r"[\s'\u2019-]+"), '');

  @override
  Widget build(BuildContext context) {
    final term = query.trim().toLowerCase();
    final number = int.tryParse(term);
    final matches = widget.chapters
        .where(
          (chapter) =>
              term.isEmpty ||
              (number != null
                  ? chapter['id'] == number
                  : [
                      chapter['name_simple'],
                      chapter['name_arabic'],
                    ].whereType<String>().any(
                      (name) => searchKey(name).contains(searchKey(term)),
                    )),
        )
        .toList();
    return WorkspaceFormDialog(
      title: const Text('Find a surah'),
      icon: Icons.search,
      content: SizedBox(
        width: 560,
        height: MediaQuery.sizeOf(context).height * .45,
        child: Column(
          children: [
            TextField(
              autofocus: MediaQuery.sizeOf(context).width >= 600,
              decoration: const InputDecoration(
                labelText: 'Surah name or number',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (value) => setState(() => query = value),
            ),
            const SizedBox(height: 12),
            Text(
              '${matches.length} ${matches.length == 1 ? 'surah' : 'surahs'} found',
            ),
            const SizedBox(height: 8),
            Expanded(
              child: matches.isEmpty
                  ? const Center(
                      child: Text(
                        'No matching surahs. Try another name or number.',
                      ),
                    )
                  : ListView.builder(
                      itemCount: matches.length,
                      itemBuilder: (context, index) {
                        final chapter = matches[index];
                        final current = chapter['id'] == widget.currentId;
                        return ListTile(
                          selected: current,
                          selectedTileColor: const Color(0xfffff5df),
                          selectedColor: AfaqDesign.ink,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          leading: Text('${chapter['id']}'),
                          title: Text('${chapter['name_simple']}'),
                          subtitle: current
                              ? const Text('Currently reading')
                              : null,
                          trailing: Icon(
                            current
                                ? Icons.check_circle_outline
                                : Icons.chevron_right,
                          ),
                          onTap: () =>
                              Navigator.pop(context, chapter['id'] as int),
                        );
                      },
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
}
