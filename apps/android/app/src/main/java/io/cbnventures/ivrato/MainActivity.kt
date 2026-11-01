package io.cbnventures.ivrato

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.ui.Modifier
import io.cbnventures.ivrato.theme.IvratoTheme

/**
 * Ivrato's Android activity.
 *
 * Hosts the edge-to-edge Compose application shell.
 *
 * @since 1.0.0
 */
public class MainActivity : ComponentActivity() {
    /**
     * Creates the Android window and installs Ivrato's Compose hierarchy.
     *
     * @param savedInstanceState - Previously saved activity state.
     *
     * @since 1.0.0
     */
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState);

        enableEdgeToEdge();
        setContent {
            IvratoTheme {
                Surface(
                    modifier = Modifier.fillMaxSize(),
                    color = MaterialTheme.colorScheme.background,
                ) {
                    val ivratoApplication = application as IvratoApplication;

                    MainNavigation(repository = ivratoApplication.repository);
                }
            }
        };
    }
}
