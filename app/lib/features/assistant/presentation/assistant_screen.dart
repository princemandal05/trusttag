import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/explanation_panel.dart';
import '../../../core/widgets/glass_surface.dart';
import '../../../data/mock/mock_state.dart';
import '../../../data/models/trusttag_models.dart';

/// Modern grounded AI policy chat with right/left bubbles, sticky input bar,
/// and collapsible "How this was decided" explanation cards.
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
    if (warranties.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(AppSpace.l),
        child: EmptyState(
          icon: Icons.support_agent_outlined,
          title: AppStrings.noWarrantiesForAssistantTitle,
          message: AppStrings.noWarrantiesForAssistantBody,
        ),
      );
    }
    final selected =
        appState.warrantiesById[_selectedWarrantyId] ?? warranties.first;
    final messages = appState.messagesByWarranty[selected.id] ?? const [];
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppSizes.contentMaxWidth),
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpace.l),
              decoration: BoxDecoration(
                color: palette.surface,
                border: Border(
                  bottom: BorderSide(
                    color: palette.border,
                    width: AppSizes.borderWidth,
                  ),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: selected.id,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: AppStrings.selectWarrantyLabel,
                            prefixIcon: Icon(
                              Icons.verified_user_outlined,
                              size: AppSizes.iconDense,
                            ),
                          ),
                          items: [
                            for (final w in warranties)
                              DropdownMenuItem(
                                value: w.id,
                                child: Text(
                                  '${w.brand} ${w.model} (${w.serialDisplay})',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: (value) =>
                              setState(() => _selectedWarrantyId = value),
                        ),
                      ),
                      const SizedBox(width: AppSpace.s),
                      Visibility(
                        visible: messages.isNotEmpty,
                        maintainSize: true,
                        maintainAnimation: true,
                        maintainState: true,
                        child: IconButton(
                          tooltip: AppStrings.clearChatAction,
                          onPressed: messages.isEmpty
                              ? null
                              : () => ref
                                  .read(mockAppProvider.notifier)
                                  .clearChat(selected.id),
                          icon: Icon(
                            Icons.delete_sweep_outlined,
                            color: palette.textSecondary,
                            size: AppSizes.iconDefault,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.s),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final q in _suggestions) ...[
                          ActionChip(
                            label: Text(q),
                            onPressed: () => _sendQuestion(selected, q),
                          ),
                          const SizedBox(width: AppSpace.s),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: messages.isEmpty
                  ? ListView(
                      padding: const EdgeInsets.all(AppSpace.l),
                      children: [
                        const EmptyState(
                          icon: Icons.support_agent_outlined,
                          title: AppStrings.assistantEmptyTitle,
                          message: AppStrings.assistantEmptyBody,
                        ),
                        const SizedBox(height: AppSpace.m),
                        Text(
                          AppStrings.advisoryDisclaimer,
                          style: textTheme.bodySmall,
                        ),
                      ],
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(AppSpace.l),
                      itemCount: messages.length,
                      itemBuilder: (context, index) => Padding(
                        padding: const EdgeInsets.only(bottom: AppSpace.m),
                        child: _ChatBubble(
                          message: messages[index],
                          palette: palette,
                        ),
                      ),
                    ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.l,
                  AppSpace.s,
                  AppSpace.l,
                  AppSpace.m,
                ),
                child: Container(
                  decoration: AppDecorations.neonShell(palette),
                  child: GlassSurface(
                    useSurfaceTint: true,
                    useNeonBorder: true,
                    borderRadius: AppRadius.card,
                    padding: const EdgeInsets.all(AppSpace.s),
                    child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _questionController,
                          onSubmitted: (v) => _sendQuestion(selected, v),
                          decoration: const InputDecoration(
                            filled: false,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            hintText: AppStrings.askPlaceholder,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpace.s),
                      SizedBox(
                        width: AppSizes.buttonMobileHeight,
                        height: AppSizes.buttonMobileHeight,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            padding: EdgeInsets.zero,
                            shape: RoundedRectangleBorder(
                              borderRadius:
                                  BorderRadius.circular(AppRadius.input),
                            ),
                          ),
                          onPressed: () =>
                              _sendQuestion(selected, _questionController.text),
                          child: const Icon(
                            Icons.send_rounded,
                            size: AppSizes.iconDense,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({required this.message, required this.palette});

  final AssistantMessage message;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    if (message.isUser) {
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          constraints: const BoxConstraints(
            maxWidth: AppSizes.dialogMaxWidth,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.l,
            vertical: AppSpace.m,
          ),
          decoration: BoxDecoration(
            color: palette.primary,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(AppRadius.card),
              topRight: Radius.circular(AppRadius.card),
              bottomLeft: Radius.circular(AppRadius.card),
              bottomRight: Radius.circular(AppSpace.xs),
            ),
          ),
          child: Text(
            message.text,
            style: AppTypography.bodySmall(palette.onPrimary),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: AppSpace.xxl,
              height: AppSpace.xxl,
              decoration: BoxDecoration(
                color: palette.primarySoft,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: Icon(
                Icons.support_agent_outlined,
                size: AppSizes.iconDense,
                color: palette.primary,
              ),
            ),
            const SizedBox(width: AppSpace.s),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(AppSpace.m),
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(AppSpace.xs),
                    topRight: Radius.circular(AppRadius.card),
                    bottomLeft: Radius.circular(AppRadius.card),
                    bottomRight: Radius.circular(AppRadius.card),
                  ),
                  border: Border.all(
                    color: palette.border,
                    width: AppSizes.neonBorderWidth,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: palette.neonGlowSoft,
                      blurRadius: 10,
                      spreadRadius: 0,
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (message.refused) ...[
                      Container(
                        margin: const EdgeInsets.only(bottom: AppSpace.xs),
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
                        runSpacing: AppSpace.xs,
                        children: [
                          for (final id in message.clauseIds)
                            InkWell(
                              borderRadius:
                                  BorderRadius.circular(AppRadius.pill),
                              onTap: () {
                                final clause = message.explanation?.clausesUsed
                                    .where((c) => c.id == id)
                                    .firstOrNull;
                                showDialog<void>(
                                  context: context,
                                  builder: (dialogContext) => AlertDialog(
                                    title: Text(
                                      clause == null
                                          ? 'Clause $id'
                                          : '${clause.id} • ${clause.heading}',
                                    ),
                                    content: Text(
                                      clause?.text ?? message.text,
                                    ),
                                    actions: [
                                      OutlinedButton(
                                        onPressed: () =>
                                            Navigator.of(dialogContext).pop(),
                                        child: const Text(AppStrings.close),
                                      ),
                                    ],
                                  ),
                                );
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpace.s,
                                  vertical: AppSpace.xs,
                                ),
                                decoration: BoxDecoration(
                                  color: palette.primarySoft,
                                  borderRadius:
                                      BorderRadius.circular(AppRadius.pill),
                                  border: Border.all(
                                    color: palette.border,
                                    width: AppSizes.borderWidth,
                                  ),
                                ),
                                child: Text(
                                  'Clause $id',
                                  style: AppTypography.chipLabel(palette.primary),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
        if (message.explanation != null) ...[
          const SizedBox(height: AppSpace.s),
          Padding(
            padding: const EdgeInsets.only(left: AppSpace.xxxl - AppSpace.s),
            child: ExplanationPanel(
              explanation: message.explanation!,
              initiallyExpanded: false,
            ),
          ),
        ],
      ],
    );
  }
}
