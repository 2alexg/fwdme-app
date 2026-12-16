package expo.modules.shareorigin

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.os.Bundle
import expo.modules.core.interfaces.Package
import expo.modules.core.interfaces.ReactActivityLifecycleListener

// Tells a share the user just made apart from Android handing back the share
// that opened the task, which it does when the task comes back:
// - from Recents: the activity is recreated with the original intent, flagged
//   FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY;
// - from the launcher after the process died: the activity is recreated with the
//   original intent, then gets the launcher's intent through onNewIntent.
// A new share either starts the activity without that flag or arrives through
// onNewIntent, and it is always the last intent the activity got.
internal object ShareOrigin {
  @Volatile
  var fresh = false
}

private fun carriesShare(intent: Intent): Boolean =
  // Checks the extras rather than the action: expo-sharing rewrites the action to VIEW.
  intent.type != null && (intent.hasExtra(Intent.EXTRA_TEXT) || intent.hasExtra(Intent.EXTRA_STREAM))

class ShareOriginReactActivityLifecycleListener : ReactActivityLifecycleListener {
  override fun onCreate(activity: Activity?, savedInstanceState: Bundle?) {
    val intent = activity?.intent
    ShareOrigin.fresh = intent != null && carriesShare(intent) &&
      (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) == 0
  }

  override fun onNewIntent(intent: Intent?): Boolean {
    ShareOrigin.fresh = intent != null && carriesShare(intent)
    return false
  }
}

class ShareOriginPackage : Package {
  override fun createReactActivityLifecycleListeners(activityContext: Context): List<ReactActivityLifecycleListener> =
    listOf(ShareOriginReactActivityLifecycleListener())
}
