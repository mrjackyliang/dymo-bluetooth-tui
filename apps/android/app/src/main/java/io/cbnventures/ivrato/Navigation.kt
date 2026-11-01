package io.cbnventures.ivrato

import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.navigation3.runtime.entryProvider
import androidx.navigation3.runtime.rememberNavBackStack
import androidx.navigation3.ui.NavDisplay
import io.cbnventures.ivrato.data.IvratoRepository;
import io.cbnventures.ivrato.ui.shell.IvratoShell

/**
 * Main Navigation.
 *
 * Hosts Ivrato's adaptive product shell inside the Navigation 3 foundation.
 *
 * @since 1.0.0
 */
@Composable
public fun MainNavigation(repository: IvratoRepository) {
    val backStack = rememberNavBackStack(Main)

    NavDisplay(
        backStack = backStack,
        onBack = { backStack.removeLastOrNull() },
        entryProvider =
            entryProvider {
                entry<Main> {
                    IvratoShell(
                        modifier = Modifier.safeDrawingPadding(),
                        repository = repository,
                    );
                }
            },
    );
}
