import 'package:material_ui/material_ui.dart';

/// Reusable container card displaying one platform interop mechanism,
/// its data source label, live native output, optional inputs, and action button.
class InteropCard extends StatelessWidget {
  const InteropCard({
    super.key,
    required this.stepNumber,
    required this.title,
    required this.subtitle,
    required this.sourceLabel,
    required this.modeBadge,
    required this.accentColor,
    required this.dataText,
    required this.actionLabel,
    required this.actionIcon,
    required this.onAction,
    this.secondaryDataText,
    this.isError = false,
    this.isLoading = false,
    this.inputArea,
  });

  final int stepNumber;
  final String title;
  final String subtitle;
  final String sourceLabel;
  final String modeBadge;
  final Color accentColor;
  final String dataText;
  final String? secondaryDataText;
  final bool isError;
  final bool isLoading;
  final Widget? inputArea;
  final String actionLabel;
  final IconData actionIcon;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final Color dataBgColor = isError
        ? colorScheme.errorContainer.withValues(alpha: 0.45)
        : accentColor.withValues(alpha: 0.08);
    final Color dataBorderColor = isError
        ? colorScheme.error.withValues(alpha: 0.5)
        : accentColor.withValues(alpha: 0.28);

    return Card(
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 15,
                  backgroundColor: accentColor.withValues(alpha: 0.16),
                  foregroundColor: accentColor,
                  child: Text(
                    '$stepNumber',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: accentColor,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    modeBadge,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: accentColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: dataBgColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: dataBorderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        isError ? Icons.error_outline : Icons.sensors,
                        size: 15,
                        color: isError ? colorScheme.error : accentColor,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          sourceLabel,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: isError ? colorScheme.error : accentColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    dataText,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: isError
                          ? colorScheme.onErrorContainer
                          : colorScheme.onSurface,
                    ),
                  ),
                  if (secondaryDataText != null &&
                      secondaryDataText!.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      secondaryDataText!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (inputArea != null) ...[
              const SizedBox(height: 12),
              inputArea!,
            ],
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: isLoading ? null : onAction,
                style: FilledButton.styleFrom(
                  backgroundColor: accentColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: isLoading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Icon(actionIcon, size: 18),
                label: Text(actionLabel),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
