import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/explanation_panel.dart';
import '../../../data/mock/mock_state.dart';
import '../../../data/models/trusttag_models.dart';

/// Grounded policy Q&A assistant displaying clause citations and explanations.
class AssistantScreen extends ConsumerStatefulWidget {
  const AssistantScreen({super.key});

  @override
  ConsumerState<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends ConsumerState<AssistantScreen> {
  final _questionController = TextEditingController();
  String? _selectedWarrantyId;

  static const List<String> _suggestions = [
    'Is water damage covered?',
    'What about a power surge?',
    'Is resale price guaranteed?',
  ];

  @override
  void dispose() {
    _questionController.dispose();
    super.dispose();
  }

  void _sendQuestion(WarrantyRecord warranty, String raw) {
    final text = raw.trim();
    if (text.isEmpty) return;
    ref.read(mockAppProvider.notifier).askAssistant(
          warranty: warranty,
          question: text,
        );
    _questionController.clear();
  }

  @override
  Widget build(BuildContext context) {
    final appState = ref.watch(mockAppProvider);
    final warranties = appState.warranties;
    final selected = warranties.firstWhere(
      (w) => w.id == _selectedWarrantyId,
      orElse: () => warranties.first,
    );
    final messages = appState.messagesByWarranty[selected.id] ?? const [];
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final isDesktop =
        MediaQuery.sizeOf(context).width >= AppSizes.compactBreakpoint;
    final padding = isDesktop ? AppSpace.xxl : AppSpace.l;

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppSizes.contentMaxWidth),
        child: ListView(
          padding: EdgeInsets.all(padding),
          children: [
            Text(AppStrings.assistantTitle, style: textTheme.titleLarge),
            const SizedBox(height: AppSpace.xs),
            Text(AppStrings.assistantSubtitle, style: textTheme.bodyMedium),
            const SizedBox(height: AppSpace.l),
            DropdownButtonFormField<String>(
              initialValue: selected.id,
              decoration: const InputDecoration(
                labelText: AppStrings.selectWarrantyLabel,
              ),
              items: [
                for (final w in warranties)
                  DropdownMenuItem(
                    value: w.id,
                    child: Text('${w.brand} ${w.model} (${w.serialDisplay})'),
                  ),
              ],
              onChanged: (value) => setState(() => _selectedWarrantyId = value),
            ),
            const SizedBox(height: AppSpace.m),
            Text(AppStrings.suggestedQuestionsLabel, style: textTheme.bodySmall),
            const SizedBox(height: AppSpace.xs),
            Wrap(
              spacing: AppSpace.s,
              runSpacing: AppSpace.s,
              children: [
                for (final q in _suggestions)
                  ActionChip(
                    label: Text(q),
                    onPressed: () => _sendQuestion(selected, q),
                  ),
              ],
            ),
            const SizedBox(height: AppSpace.l),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _questionController,
                    onSubmitted: (v) => _sendQuestion(selected, v),
                    decoration: const InputDecoration(
                      hintText: AppStrings.askPlaceholder,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpace.s),
                SizedBox(
                  height: AppSizes.inputHeight,
                  child: FilledButton(
                    onPressed: () =>
                        _sendQuestion(selected, _questionController.text),
                    child: const Text(AppStrings.askAction),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.l),
            if (messages.isEmpty)
              const EmptyState(
                icon: Icons.support_agent_outlined,
                title: AppStrings.assistantEmptyTitle,
                message: AppStrings.assistantEmptyBody,
              )
            else
              for (final msg in messages.reversed) ...[
                _MessageCard(message: msg, palette: palette),
                const SizedBox(height: AppSpace.m),
              ],
          ],
        ),
      ),
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({required this.message, required this.palette});

  final AssistantMessage message;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpace.m),
          decoration: BoxDecoration(
            color: message.isUser ? palette.primarySoft : palette.surface,
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(
              color: palette.border,
              width: AppSizes.borderWidth,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    message.isUser ? 'You' : AppStrings.assistantTitle,
                    style: textTheme.labelLarge,
                  ),
                  const SizedBox(width: AppSpace.s),
                  if (message.refused)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpace.s,
                        vertical: AppSpace.xs,
                      ),
                      decoration: BoxDecoration(
                        color: palette.warningSoft,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: Text(
                        AppStrings.refusedBadge,
                        style: AppTypography.chipLabel(palette.warning),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpace.xs),
              Text(
                message.text,
                style: textTheme.bodyMedium?.copyWith(
                  color: palette.textPrimary,
                ),
              ),
              if (message.clauseIds.isNotEmpty) ...[
                const SizedBox(height: AppSpace.s),
                Wrap(
                  spacing: AppSpace.xs,
                  children: [
                    for (final id in message.clauseIds)
                      Text(
                        'Clause $id',
                        style: AppTypography.mono(palette.primary),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
        if (message.explanation != null) ...[
          const SizedBox(height: AppSpace.s),
          ExplanationPanel(explanation: message.explanation!),
        ],
      ],
    );
  }
}
