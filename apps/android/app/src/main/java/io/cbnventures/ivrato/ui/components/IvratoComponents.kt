package io.cbnventures.ivrato.ui.components

import androidx.compose.foundation.layout.Arrangement;
import androidx.compose.foundation.layout.Column;
import androidx.compose.foundation.layout.RowScope;
import androidx.compose.foundation.layout.fillMaxWidth;
import androidx.compose.foundation.layout.padding;
import androidx.compose.material3.ElevatedCard;
import androidx.compose.material3.Icon;
import androidx.compose.material3.MaterialTheme;
import androidx.compose.material3.Text;
import androidx.compose.runtime.Composable;
import androidx.compose.ui.Modifier;
import androidx.compose.ui.graphics.vector.ImageVector;
import androidx.compose.ui.semantics.heading;
import androidx.compose.ui.semantics.semantics;
import androidx.compose.ui.text.font.FontWeight;
import androidx.compose.ui.unit.dp;

/**
 * Standard heading used at the top of an Ivrato destination.
 *
 * @param title - Destination title.
 * @param description - One-line destination explanation.
 * @param modifier - Compose modifier.
 *
 * @since 1.0.0
 */
@Composable
public fun IvratoScreenHeader(
    title: String,
    description: String,
    modifier: Modifier = Modifier,
) {
    Column(
        modifier = modifier.fillMaxWidth(),
        verticalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        Text(
            modifier = Modifier.semantics { heading(); },
            text = title,
            style = MaterialTheme.typography.headlineLarge,
        );
        Text(
            text = description,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            style = MaterialTheme.typography.bodyLarge,
        );
    }
}

/**
 * Uppercase section label for related controls or content.
 *
 * @param text - Section name.
 * @param modifier - Compose modifier.
 *
 * @since 1.0.0
 */
@Composable
public fun IvratoSectionLabel(text: String, modifier: Modifier = Modifier) {
    Text(
        modifier = modifier,
        text = text.uppercase(),
        color = MaterialTheme.colorScheme.onSurfaceVariant,
        fontWeight = FontWeight.Bold,
        letterSpacing = MaterialTheme.typography.labelSmall.letterSpacing,
        style = MaterialTheme.typography.labelSmall,
    );
}

/**
 * Prominent empty-state card shared by the first-run destinations.
 *
 * @param icon - Material icon representing the missing content.
 * @param title - Empty-state title.
 * @param description - Explanation of how content appears.
 * @param modifier - Compose modifier.
 * @param action - Optional action content.
 *
 * @since 1.0.0
 */
@Composable
public fun IvratoEmptyStateCard(
    icon: ImageVector,
    title: String,
    description: String,
    modifier: Modifier = Modifier,
    action: @Composable RowScope.() -> Unit = {},
) {
    ElevatedCard(modifier = modifier.fillMaxWidth()) {
        Column(
            modifier = Modifier.padding(horizontal = 24.dp, vertical = 28.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            Icon(
                imageVector = icon,
                contentDescription = null,
                tint = MaterialTheme.colorScheme.primary,
            );
            Text(
                text = title,
                style = MaterialTheme.typography.titleLarge,
            );
            Text(
                text = description,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                style = MaterialTheme.typography.bodyMedium,
            );
            androidx.compose.foundation.layout.Row(
                horizontalArrangement = Arrangement.spacedBy(10.dp),
                content = action,
            );
        }
    }
}

