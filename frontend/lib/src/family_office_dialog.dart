import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'foundation_ui.dart';
import 'admin_forms.dart' show PageSubmitter, submissionId;

const officeRequestPath = '/api/parent-portal/office-requests';

const familyOfficePhones = ['+255 715 735 335', '+255 683 186 987'];

Future<bool> dialFamilyOffice(String phone) async {
  try {
    return await launchUrl(Uri(scheme: 'tel', path: phone.replaceAll(' ', '')));
  } catch (_) {
    return false;
  }
}

enum FamilyOfficeReason {
  link(
    'Request child link',
    'Contact your school office to link a child to your account.',
    'Staff must verify your relationship with the child before linking the child to your account.',
    Icons.person_add_alt_outlined,
  ),
  childCorrection(
    'Request a correction',
    'Tell the school office which detail on your child\'s profile needs correcting.',
    'Staff must verify your relationship with the child and check the correction before updating the school record.',
    Icons.badge_outlined,
  ),
  guardianUpdate(
    'Request profile update',
    'Contact the school office to correct your name, email or phone number.',
    'Staff must verify your identity before changing your guardian profile.',
    Icons.manage_accounts_outlined,
  ),
  attendance(
    'Attendance correction',
    'Tell the school office the attendance date and which entry you want checked.',
    'School staff review the register before making a correction. An unmarked date is not an absence.',
    Icons.calendar_month_outlined,
  ),
  reports(
    'Report enquiry',
    'Tell the school office which reporting period you need or which part of a report you want reviewed.',
    'Only the school can release a report or review a correction. Unpublished reports are not available here.',
    Icons.description_outlined,
  ),
  familyNumber(
    'Family sign-in number',
    'Ask the school office for help finding or obtaining your family sign-in number.',
    'Staff will need to identify your family account. Never share your password.',
    Icons.key_outlined,
  );

  const FamilyOfficeReason(
    this.title,
    this.instruction,
    this.verification,
    this.icon,
  );
  final String title, instruction, verification;
  final IconData icon;
}

Future<void> showFamilyOfficeDialog(
  BuildContext context,
  FamilyOfficeReason reason, {
  PageSubmitter? submit,
  String? studentId,
}) => showDialog<void>(
  context: context,
  barrierDismissible: submit == null,
  builder: (_) =>
      FamilyOfficeDialog(reason: reason, submit: submit, studentId: studentId),
);

class FamilyOfficeDialog extends StatefulWidget {
  const FamilyOfficeDialog({
    super.key,
    required this.reason,
    this.submit,
    this.studentId,
  });
  final FamilyOfficeReason reason;
  final PageSubmitter? submit;
  final String? studentId;

  @override
  State<FamilyOfficeDialog> createState() => _FamilyOfficeDialogState();
}

class _FamilyOfficeDialogState extends State<FamilyOfficeDialog> {
  String? feedback;
  String body = '', lastBody = '', clientId = '', error = '';
  String? receipt;
  bool sending = false;

  Future<void> send() async {
    final message = body.trim();
    if (sending || receipt != null || message.length < 5) return;
    if (message != lastBody) {
      lastBody = message;
      clientId = submissionId();
    }
    setState(() {
      sending = true;
      error = '';
    });
    try {
      final result = await widget.submit!(officeRequestPath, {
        'clientId': clientId,
        'reason': widget.reason.name,
        'body': message,
        if (widget.studentId != null) 'studentId': widget.studentId,
      });
      if (result is! Map || result['id'] == null) {
        throw StateError('No receipt');
      }
      if (mounted) setState(() => receipt = result['id'].toString());
    } catch (_) {
      if (mounted) {
        setState(
          () => error =
              'Delivery not confirmed. Retry the same message or check My office requests in Support.',
        );
      }
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  Future<void> copy(String number) async {
    String message;
    try {
      await Clipboard.setData(ClipboardData(text: number));
      message = 'Copied $number.';
    } catch (_) {
      message = 'Select the number to copy it manually.';
    }
    if (mounted) setState(() => feedback = message);
  }

  Widget phoneCard(int index) {
    final phone = familyOfficePhones[index];
    final number = Row(
      children: [
        const Icon(Icons.phone_outlined, color: blue),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(index == 0 ? 'School office' : 'Alternative number'),
              SelectableText(
                phone,
                style: const TextStyle(
                  color: ink,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ],
    );
    final actions = Wrap(
      spacing: 8,
      runSpacing: 6,
      children: [
        FilledButton.icon(
          onPressed: () async {
            final opened = await dialFamilyOffice(phone);
            if (!opened && mounted) {
              setState(
                () => feedback =
                    'Dial $phone from your phone, or use Copy number.',
              );
            }
          },
          icon: const Icon(Icons.phone_outlined),
          label: const Text('Call'),
        ),
        OutlinedButton.icon(
          onPressed: () => copy(phone),
          icon: const Icon(Icons.copy_outlined),
          label: const Text('Copy number'),
        ),
      ],
    );
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xfff6f8fc),
        border: Border.all(color: const Color(0xffd1def0)),
        borderRadius: BorderRadius.circular(12),
      ),
      child:
          MediaQuery.sizeOf(context).width.clamp(0, 780) <
              620 * MediaQuery.textScalerOf(context).scale(1)
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [number, const SizedBox(height: 10), actions],
            )
          : Row(
              children: [
                Expanded(child: number),
                actions,
              ],
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reason = widget.reason;
    return PopScope(
      canPop: !sending,
      child: AlertDialog(
        scrollable: true,
        constraints: const BoxConstraints(maxWidth: 780),
        insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 18),
        titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
        contentPadding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
        title: Container(
          decoration: BoxDecoration(
            color: const Color(0xffe4efff),
            borderRadius: BorderRadius.circular(8),
            border: const Border(left: BorderSide(color: gold, width: 6)),
          ),
          padding: const EdgeInsets.only(left: 12),
          child: Row(
            children: [
              Icon(reason.icon, color: ink),
              const SizedBox(width: 10),
              Expanded(child: Text(reason.title)),
              IconButton(
                tooltip: 'Close dialog',
                onPressed: sending ? null : () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
        ),
        content: SizedBox(
          width: 720,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Contact the school office',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: ink,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(reason.instruction),
              const SizedBox(height: 16),
              if (widget.submit != null) ...[
                if (receipt == null) ...[
                  TextField(
                    enabled: !sending,
                    minLines: 2,
                    maxLines: 5,
                    maxLength: 1200,
                    decoration: const InputDecoration(
                      labelText: 'Request details',
                      hintText: 'What would you like the office to check?',
                    ),
                    onChanged: (v) => setState(() => body = v),
                  ),
                  const Text('Do not include passwords or identity documents.'),
                  if (error.isNotEmpty)
                    Text(
                      error,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    onPressed: sending || body.trim().length < 5 ? null : send,
                    icon: const Icon(Icons.send_outlined),
                    label: Text(
                      sending ? 'Sending...' : 'Send to school office',
                    ),
                  ),
                ] else
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      'Request #$receipt received. Track it in Support under My office requests.',
                      style: const TextStyle(
                        color: forest,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ExpansionTile(
                  title: const Text('Prefer to call?'),
                  children: [
                    for (var i = 0; i < familyOfficePhones.length; i++)
                      phoneCard(i),
                  ],
                ),
              ] else
                for (var i = 0; i < familyOfficePhones.length; i++)
                  phoneCard(i),
              if (feedback != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Semantics(liveRegion: true, child: Text(feedback!)),
                ),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xffe7f5ec),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.verified_user_outlined, color: forest),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Verification required',
                            style: TextStyle(
                              color: ink,
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                            ),
                          ),
                          Text(reason.verification),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const Row(
                children: [
                  Icon(Icons.info_outline, color: muted),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Opening this window does not send a request or change any records.',
                    ),
                  ),
                ],
              ),
              const Divider(height: 22),
            ],
          ),
        ),
        actions: [
          OutlinedButton(
            onPressed: sending ? null : () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}
