# Problem
> decided to release with those bad package verisons and update them later since compiling now works, issue seems to be android only  
Two packages trigger Flutter’s future built-in-Kotlin warning:

file_picker 10.3.10
package_info_plus 9.0.1
Why they are problematic:

Both still apply the legacy Kotlin Gradle Plugin.
Future Flutter versions may refuse to build them.
They are not currently causing the cross-drive failure after moving PUB_CACHE to ..
Upgrade situation:

package_info_plus 10.2.1 supports built-in Kotlin.
file_picker 12.2.0 removes explicit KGP usage.
They cannot be upgraded independently because their dependency constraints conflict.
file_picker 12.x also has breaking API changes, including replacing FilePickerResult with List<PlatformFile>.
Current decision:

Plan a separate migration to file_picker 12.x and package_info_plus 10.x after release, with production code and test doubles updated together.