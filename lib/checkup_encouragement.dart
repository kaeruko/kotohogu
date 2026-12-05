import 'package:flutter/material.dart';

import 'resident_collection.dart';
import 'resident_conversation_dialog.dart';

const checkupOptions = <String, String>{
  '大腸カメラ': '030_pig_nurse_002',
  '胃カメラ': '030_pig_nurse_003',
  '子宮頸がん検診': '030_pig_nurse_005',
  '子宮体がん検査': '030_pig_nurse_006',
  'マンモグラフィ': '030_pig_nurse_007',
  'その他の検査': '030_pig_nurse_011',
};
const checkupClosingIds = <String, String>{
  '030_pig_nurse_002': '030_pig_nurse_013',
  '030_pig_nurse_003': '030_pig_nurse_014',
  '030_pig_nurse_005': '030_pig_nurse_015',
  '030_pig_nurse_006': '030_pig_nurse_016',
  '030_pig_nurse_007': '030_pig_nurse_017',
  '030_pig_nurse_011': '030_pig_nurse_018',
};

/// A private, ephemeral conversation: neither the selection nor any medical
/// result is written to progress, history, analytics or remote content.
class CheckupEncouragementDialog extends StatefulWidget {
  const CheckupEncouragementDialog({super.key, required this.textFor});

  final String Function(String id) textFor;

  @override
  State<CheckupEncouragementDialog> createState() =>
      _CheckupEncouragementDialogState();
}

class _CheckupEncouragementDialogState
    extends State<CheckupEncouragementDialog> {
  String? _selectedId;
  static const _nurse = TownResident.c030_pig_nurse;

  @override
  Widget build(BuildContext context) {
    final selectedId = _selectedId;
    if (selectedId != null) {
      return PagedConversationDialog(
        conversationId: 'checkup-encouragement',
        turns: [
          ConversationTurn(
            label: _nurse.label,
            avatar: const TownResidentAvatar(resident: _nurse, size: 48),
            text: widget.textFor(selectedId),
          ),
          ConversationTurn(
            label: _nurse.label,
            avatar: const TownResidentAvatar(resident: _nurse, size: 48),
            text: widget.textFor(checkupClosingIds[selectedId]!),
          ),
        ],
      );
    }
    return AlertDialog(
      title: const Row(
        children: [
          TownResidentAvatar(resident: _nurse, size: 48),
          SizedBox(width: 12),
          Expanded(child: Text('しんじんさん')),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('最近、何か検査を受けたの？'),
            const SizedBox(height: 8),
            for (final option in checkupOptions.entries)
              OutlinedButton(
                key: ValueKey('checkup-${option.value}'),
                onPressed: () => setState(() => _selectedId = option.value),
                child: Text(option.key),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('また今度ね'),
        ),
      ],
    );
  }
}
