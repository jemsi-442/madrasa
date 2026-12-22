import 'package:flutter/material.dart';
import 'api_client.dart';

enum LessonRemovalResult { removed, hidden }

Future<LessonRemovalResult?> confirmLessonRemoval(
  BuildContext context, {
  required String action,
  required String name,
  required String explanation,
  required Future<dynamic> Function() remove,
  Future<dynamic> Function()? hide,
}) async {
  var busy = false;
  var protected = false;
  String? error;
  return showDialog<LessonRemovalResult>(
    context: context,
    barrierDismissible: false,
    builder: (context) => StatefulBuilder(
      builder: (context, change) => PopScope(
        canPop: !busy,
        child: AlertDialog(
          title: Text(protected ? 'Keep learner history' : '$action?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              Text(
                protected
                    ? 'Learners have recorded activity in this lesson, so it cannot be deleted. '
                          '${hide == null ? 'It is not published to learners.' : 'You can hide it instead. The lesson returns to draft; its files and learner records are kept.'}'
                    : explanation,
              ),
              if (error != null) ...[
                const SizedBox(height: 12),
                Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
          scrollable: true,
          actions: [
            TextButton(
              onPressed: busy ? null : () => Navigator.pop(context),
              child: Text(protected ? 'Close' : 'Cancel'),
            ),
            if (!protected || hide != null)
              FilledButton(
                style: protected
                    ? null
                    : FilledButton.styleFrom(
                        backgroundColor: Theme.of(context).colorScheme.error,
                      ),
                onPressed: busy
                    ? null
                    : () async {
                        if (busy) return;
                        change(() {
                          busy = true;
                          error = null;
                        });
                        try {
                          if (protected) {
                            await hide!();
                          } else {
                            await remove();
                          }
                          if (context.mounted) {
                            Navigator.pop(
                              context,
                              protected
                                  ? LessonRemovalResult.hidden
                                  : LessonRemovalResult.removed,
                            );
                          }
                        } catch (e) {
                          if (!context.mounted) return;
                          change(() {
                            busy = false;
                            if (!protected &&
                                e is ApiException &&
                                e.statusCode == 409 &&
                                e.code == 'LESSON_HAS_ACTIVITY') {
                              protected = true;
                              error = null;
                              return;
                            }
                            error =
                                e is ApiException &&
                                    e.statusCode >= 400 &&
                                    e.statusCode < 500
                                ? e.message
                                : protected
                                ? 'Could not confirm the visibility change. Refresh before trying again.'
                                : 'Could not confirm removal. Refresh before trying again.';
                          });
                        }
                      },
                child: Text(
                  protected
                      ? (busy ? 'Hiding...' : 'Hide from learners')
                      : (busy ? 'Removing...' : action),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
