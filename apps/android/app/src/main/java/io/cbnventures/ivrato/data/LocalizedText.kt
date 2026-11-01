package io.cbnventures.ivrato.data

import androidx.annotation.StringRes;

/**
 * Localized Text.
 *
 * Carries a string resource and its format arguments out of non-composable code
 * so Compose resolves the message in the reader's current language.
 *
 * @property resource - Resource.
 * @property arguments - Arguments.
 *
 * @since 1.0.0
 */
public data class LocalizedText(
    @param:StringRes public val resource: Int,
    public val arguments: List<Any> = emptyList(),
);
