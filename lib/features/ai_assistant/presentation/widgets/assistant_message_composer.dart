import 'package:flutter/material.dart';

class AssistantMessageComposer extends StatelessWidget {
  const AssistantMessageComposer({
    super.key,
    required this.controller,
    required this.onSend,
    required this.isSending,
  });

  final TextEditingController controller;
  final ValueChanged<String> onSend;
  final bool isSending;

  void _submit() {
    final text = controller.text.trim();
    if (text.isEmpty || isSending) return;
    onSend(text);
    controller.clear();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: const BoxDecoration(color: Colors.transparent),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(14, 7, 14, 7),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Theme(
                        data: Theme.of(context).copyWith(
                          hoverColor: scheme.primary.withValues(alpha: .05),
                          focusColor: scheme.primary.withValues(alpha: .08),
                        ),
                        child: TextSelectionTheme(
                          data: Theme.of(context).textSelectionTheme.copyWith(
                            cursorColor: scheme.primary,
                            selectionColor: scheme.primary.withValues(
                              alpha: .24,
                            ),
                            selectionHandleColor: scheme.primary,
                          ),
                          child: TextField(
                            controller: controller,
                            minLines: 1,
                            maxLines: 4,
                            cursorColor: scheme.primary,
                            textDirection: TextDirection.rtl,
                            textInputAction: TextInputAction.send,
                            onSubmitted: (_) => _submit(),
                            decoration: InputDecoration(
                              hintText: 'اكتب سؤالك هنا…',
                              hintTextDirection: TextDirection.rtl,
                              hintStyle: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(
                                    color: scheme.onSurfaceVariant.withValues(
                                      alpha: .62,
                                    ),
                                    fontWeight: FontWeight.w400,
                                  ),
                              isDense: true,
                              filled: true,
                              fillColor: Colors.transparent,
                              contentPadding:
                                  const EdgeInsetsDirectional.fromSTEB(
                                    14,
                                    8,
                                    14,
                                    8,
                                  ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(28),
                                borderSide: BorderSide.none,
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(28),
                                borderSide: BorderSide.none,
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(28),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(0, 4, 5, 4),
                      child: SizedBox.square(
                        dimension: 34,
                        child: IconButton.filled(
                          tooltip: 'إرسال الرسالة',
                          onPressed: isSending ? null : _submit,
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints.tightFor(
                            width: 34,
                            height: 34,
                          ),
                          style: IconButton.styleFrom(
                            backgroundColor: scheme.primary,
                            foregroundColor: scheme.onPrimary,
                            disabledBackgroundColor:
                                scheme.surfaceContainerHighest,
                            disabledForegroundColor: scheme.onSurfaceVariant,
                          ),
                          icon: isSending
                              ? SizedBox.square(
                                  dimension: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: scheme.onPrimary,
                                  ),
                                )
                              : const Icon(
                                  Icons.arrow_upward_rounded,
                                  size: 20,
                                ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
