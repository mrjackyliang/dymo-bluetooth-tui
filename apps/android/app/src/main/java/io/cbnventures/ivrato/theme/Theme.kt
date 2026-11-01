package io.cbnventures.ivrato.theme

import android.os.Build;
import androidx.compose.foundation.isSystemInDarkTheme;
import androidx.compose.material3.MaterialTheme;
import androidx.compose.material3.darkColorScheme;
import androidx.compose.material3.dynamicDarkColorScheme;
import androidx.compose.material3.dynamicLightColorScheme;
import androidx.compose.material3.lightColorScheme;
import androidx.compose.runtime.Composable;
import androidx.compose.ui.platform.LocalContext;

/**
 * Dark colors used when system generated colors are unavailable.
 *
 * @since 1.0.0
 */
private val DarkColorScheme = darkColorScheme(
    primary = IvratoBlueDark,
    secondary = IvratoVioletDark,
    tertiary = IvratoAmberDark,
    background = IvratoBackgroundDark,
    surface = IvratoBackgroundDark,
);

/**
 * Light colors used when system generated colors are unavailable.
 *
 * @since 1.0.0
 */
private val LightColorScheme = lightColorScheme(
    primary = IvratoBlueLight,
    secondary = IvratoVioletLight,
    tertiary = IvratoAmberLight,
    background = IvratoBackgroundLight,
    surface = IvratoBackgroundLight,
);

/**
 * Ivrato's Material 3 theme.
 *
 * Uses Android dynamic color when it is available and falls back to Ivrato's
 * accessible blue palette on older devices.
 *
 * @param darkTheme - Whether the dark color scheme should be used.
 * @param dynamicColor - Whether Android may supply wallpaper-derived colors.
 * @param content - Compose content rendered inside the theme.
 *
 * @since 1.0.0
 */
@Composable
public fun IvratoTheme(
    darkTheme: Boolean = isSystemInDarkTheme(),
    dynamicColor: Boolean = true,
    content: @Composable () -> Unit,
) {
    val colorScheme = when {
        dynamicColor && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S -> {
            val context = LocalContext.current;
            if (darkTheme) dynamicDarkColorScheme(context) else dynamicLightColorScheme(context);
        }

        darkTheme -> DarkColorScheme;
        else -> LightColorScheme;
    };

    MaterialTheme(
        colorScheme = colorScheme,
        typography = IvratoTypography,
        content = content,
    );
}

