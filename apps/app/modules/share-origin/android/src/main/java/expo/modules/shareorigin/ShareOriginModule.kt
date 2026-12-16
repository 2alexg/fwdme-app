package expo.modules.shareorigin

import expo.modules.kotlin.modules.Module
import expo.modules.kotlin.modules.ModuleDefinition

class ShareOriginModule : Module() {
  override fun definition() = ModuleDefinition {
    Name("ShareOrigin")

    // True when the share the app holds came from a share the user just made,
    // false when Android handed back the share that originally opened the task.
    Function("isFreshShare") { ShareOrigin.fresh }
  }
}
